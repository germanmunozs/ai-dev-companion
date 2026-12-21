import Foundation
import Testing

@testable import NEOCore

/// spec 004 contracts/state-map.md (the priority map), data-model.md (*EngineInputs*, *NEOStatus*)
/// and SC-001, plus spec 001's mapping and SC-004. `now` is always passed in; nothing sleeps.
struct StateEngineTests {
  /// A fixed instant; every other instant is relative to it.
  private static let now = ContinuousClock.now

  private func status(
    _ observation: ObservationResult,
    approvedAt: ContinuousClock.Instant? = nil,
    agentRun: AgentRunStatus = .none,
    now: ContinuousClock.Instant = StateEngineTests.now
  ) -> NEOStatus {
    StateEngine.status(
      for: EngineInputs(
        observation: observation, approvedAt: approvedAt, agentRun: agentRun, now: now))
  }

  private func reported(
    _ id: String, _ state: WorkflowState,
    next: ReadResult<NextStepReport>? = nil,
    environment: ReadResult<EnvironmentReport>? = nil
  ) -> ObservationResult {
    .queried(
      featureID: id,
      FeatureReads(
        state: .report(WorkflowStateReport(featureID: id, outcome: .stateReported(state))),
        next: next, environment: environment))
  }

  private func next(_ id: String, _ outcome: NextStepReport.Outcome) -> ReadResult<NextStepReport> {
    .report(NextStepReport(featureID: id, outcome: outcome))
  }

  private static let gitFails = EnvironmentReport(
    ready: false,
    checks: [
      .init(id: "git-tool", name: "Git", failed: true),
      .init(id: "claude-integration", name: "Claude Spec Kit Integration", failed: false),
    ])
  private static let codexOnly = EnvironmentReport(
    ready: false,
    checks: [
      .init(id: "git-tool", name: "Git", failed: false),
      .init(id: "claude-integration", name: "Claude Spec Kit Integration", failed: false),
      .init(id: "codex-integration", name: "Codex Spec Kit Integration", failed: true),
    ])

  // MARK: Spec 001 behavior that still holds

  @Test("implemented → waiting for review")
  func implemented() {
    #expect(
      status(reported("f", .implemented))
        == NEOStatus(state: .awaitingReview, featureID: "f", workflowState: "implemented"))
  }

  @Test(
    "every other state with nothing else read → idle, with the state verbatim",
    arguments: [
      WorkflowState.draft, .specified, .planned, .tasked, .approved, .abandoned,
    ])
  func idle(state: WorkflowState) {
    #expect(
      status(reported("f", state))
        == NEOStatus(state: .idle, featureID: "f", workflowState: state.token))
  }

  @Test("every unknown reason is reached from its observation step")
  func unknownReasons() {
    let cases: [(ObservationResult, UnknownReason, String?)] = [
      (.nothingChosen, .nothingChosen, nil),
      (.projectFolderMissing, .projectFolderMissing, nil),
      (.aiDevNotFound, .aiDevNotFound, nil),
      (.versionTooOld(found: "v0.3.0"), .aiDevTooOld(found: "v0.3.0"), nil),
      (.versionUnreadable, .aiDevVersionUnreadable, nil),
      (
        .manualAIDevUnusable(path: "/Users/me/my tools/ai-dev\n"),
        .manualAIDevUnusable(path: "/Users/me/my tools/ai-dev\n"), nil
      ),
      (
        .queried(
          featureID: "f",
          FeatureReads(
            state: .report(WorkflowStateReport(featureID: "f", outcome: .featureUnknown)))),
        .featureUnknown(id: "f"), "f"
      ),
      (
        .queried(
          featureID: "f",
          FeatureReads(
            state: .report(WorkflowStateReport(featureID: "f", outcome: .stateInvalid)))),
        .stateInvalid(id: "f"), "f"
      ),
      (
        .queried(featureID: "f", FeatureReads(state: .failed(exitCode: 2))),
        .aiDevFailed(exitCode: 2), "f"
      ),
      (
        .queried(featureID: "f", FeatureReads(state: .launchFailed)), .aiDevFailed(exitCode: -1),
        "f"
      ),
      (.queried(featureID: "f", FeatureReads(state: .unreadableOutput)), .unreadableOutput, "f"),
      (.queried(featureID: "f", FeatureReads(state: .timedOut)), .timedOut, "f"),
    ]
    for (observation, reason, featureID) in cases {
      #expect(
        status(observation) == NEOStatus(state: .unknown, featureID: featureID, reason: reason),
        "\(observation)")
    }
  }

  // MARK: §1 Desconocida, first and above all eight

  @Test(
    "a failed next step → nextStepUnreadable, whatever the failure",
    arguments: [ReadFailure.exit2, .unreadable, .timedOut, .launchFailed])
  func nextFailed(failure: ReadFailure) {
    #expect(
      status(reported("f", .planned, next: .failed(failure), environment: .report(Self.gitFails)))
        == NEOStatus(state: .unknown, featureID: "f", reason: .nextStepUnreadable))
  }

  @Test(
    "a failed environment → environmentUnreadable, whatever the failure",
    arguments: [ReadFailure.exit2, .unreadable, .timedOut, .launchFailed])
  func environmentFailed(failure: ReadFailure) {
    #expect(
      status(
        reported(
          "f", .planned, next: next("f", .stepRecommended(state: .planned, activity: "tasks")),
          environment: .failed(failure)))
        == NEOStatus(state: .unknown, featureID: "f", reason: .environmentUnreadable))
  }

  @Test("both failed → the next step's reason")
  func bothFailed() {
    #expect(
      status(reported("f", .draft, next: .failed(.timedOut), environment: .failed(.exit2))).reason
        == .nextStepUnreadable)
  }

  @Test("Desconocida wins over every state of the map, Preocupada included")
  func unknownWinsOverAll() {
    let failedAgent = AgentRunStatus.ended(outcome: .failed, at: Self.now)
    let unreadable = status(
      reported("f", .implemented, next: .failed(.unreadable)), approvedAt: Self.now,
      agentRun: failedAgent)
    #expect(unreadable.state == .unknown)
    #expect(unreadable.reason == .nextStepUnreadable)
    let stateFailed = status(
      .queried(featureID: "f", FeatureReads(state: .timedOut)), approvedAt: Self.now,
      agentRun: failedAgent)
    #expect(stateFailed.state == .unknown)
    #expect(stateFailed.reason == .timedOut)
  }

  // MARK: §2 The map, row by row

  @Test(
    "Sugerente in draft, specified, planned and tasked, with the activity verbatim",
    arguments: [
      (WorkflowState.draft, "specify"), (.specified, "plan"), (.planned, "tasks"),
      (.tasked, "implement \u{1F680}"),
    ])
  func suggesting(state: WorkflowState, activity: String) {
    #expect(
      status(
        reported("f", state, next: next("f", .stepRecommended(state: state, activity: activity))))
        == NEOStatus(
          state: .suggesting, featureID: "f", workflowState: state.token,
          detail: .suggesting(activity: activity)))
  }

  @Test("implemented with step_recommended review stays waiting for review")
  func implementedNotSuggesting() {
    #expect(
      status(
        reported(
          "f", .implemented,
          next: next("f", .stepRecommended(state: .implemented, activity: "review"))))
        == NEOStatus(state: .awaitingReview, featureID: "f", workflowState: "implemented"))
  }

  @Test(
    "reads that disagree, or a next step that is not step_recommended, never suggest (research E6)",
    arguments: [
      NextStepReport.Outcome.stepRecommended(state: .specified, activity: "plan"),
      .workflowTerminal(state: .approved),
      .artifactsInconsistent(state: .planned, missing: ["plan.md"]),
      .featureUnknown,
      .stateInvalid,
    ])
  func noSuggestion(outcome: NextStepReport.Outcome) {
    #expect(
      status(reported("f", .planned, next: next("f", outcome)))
        == NEOStatus(state: .idle, featureID: "f", workflowState: "planned"))
  }

  @Test("Indispuesta names the first counting check; codex-integration alone never counts")
  func unwell() {
    #expect(
      status(reported("f", .approved, environment: .report(Self.gitFails)))
        == NEOStatus(
          state: .unwell, featureID: "f", workflowState: "approved",
          detail: .unwell(checkName: "Git"))
    )
    #expect(
      status(reported("f", .approved, environment: .report(Self.codexOnly)))
        == NEOStatus(state: .idle, featureID: "f", workflowState: "approved"))
  }

  @Test("Celebración lasts 10 s from the approval; changesAt is its end")
  func celebrating() {
    let approvedAt = Self.now - .seconds(3)
    #expect(
      status(reported("f", .approved), approvedAt: approvedAt)
        == NEOStatus(
          state: .celebrating, featureID: "f", workflowState: "approved",
          changesAt: approvedAt + .seconds(10)))
    let justBefore = status(
      reported("f", .approved), approvedAt: Self.now - .seconds(10) + .milliseconds(1))
    #expect(justBefore.state == .celebrating)
    let ended = status(reported("f", .approved), approvedAt: Self.now - .seconds(10))
    #expect(ended == NEOStatus(state: .idle, featureID: "f", workflowState: "approved"))
  }

  // MARK: FR-008: agent states (engine only, spec 004 US5)

  @Test("a running agent is Trabajando: below Sugerente, above Indispuesta")
  func working() {
    #expect(
      status(reported("f", .draft), agentRun: .running)
        == NEOStatus(state: .working, featureID: "f", workflowState: "draft"))
    let suggesting = status(
      reported(
        "f", .planned, next: next("f", .stepRecommended(state: .planned, activity: "tasks"))),
      agentRun: .running)
    #expect(suggesting.state == .suggesting)
    let unwell = status(
      reported("f", .approved, environment: .report(Self.gitFails)), agentRun: .running)
    #expect(unwell.state == .working)
    #expect(unwell.detail == nil)
  }

  @Test(
    "agent_failed and execution_failed are Preocupada, above every other state of the map",
    arguments: [AgentRunOutcome.failed, .executionFailed])
  func worried(outcome: AgentRunOutcome) {
    // Long after the end: Preocupada is not a moment.
    let run = AgentRunStatus.ended(outcome: outcome, at: Self.now - .seconds(3600))
    #expect(
      status(reported("f", .draft), agentRun: run)
        == NEOStatus(state: .worried, featureID: "f", workflowState: "draft"))
    let everything = status(
      reported(
        "f", .implemented,
        next: next("f", .stepRecommended(state: .implemented, activity: "review")),
        environment: .report(Self.gitFails)),
      approvedAt: Self.now, agentRun: run)
    #expect(everything.state == .worried)
  }

  @Test("agent_succeeded is Satisfecha for 10 s, with changesAt, and never Celebración")
  func satisfied() {
    let end = Self.now + .seconds(7)
    let run = AgentRunStatus.ended(outcome: .succeeded, at: Self.now - .seconds(3))
    #expect(
      status(reported("f", .approved), agentRun: run)
        == NEOStatus(state: .satisfied, featureID: "f", workflowState: "approved", changesAt: end))
    let justBefore = status(
      reported("f", .approved),
      agentRun: .ended(outcome: .succeeded, at: Self.now - .seconds(10) + .milliseconds(1)))
    #expect(justBefore.state == .satisfied)
    let ended = status(
      reported("f", .approved), agentRun: .ended(outcome: .succeeded, at: Self.now - .seconds(10)))
    #expect(ended == NEOStatus(state: .idle, featureID: "f", workflowState: "approved"))
    // Finishing is not approving (CLAUDE.md §3 rule 4): no approval, no Celebración, ever.
    for offset in [0, 3, 9, 10, 60] {
      let later = status(
        reported("f", .approved),
        agentRun: .ended(outcome: .succeeded, at: Self.now - .seconds(offset)))
      #expect(later.state != .celebrating)
    }
  }

  // MARK: SC-001: every pairwise conflict is resolved by priority

  /// One trigger of the map, applied to a scenario; nil when it cannot hold together with the others.
  private enum Trigger: CaseIterable, CustomStringConvertible {
    case worried, awaitingReview, suggesting, working, unwell, satisfied, celebrating

    var state: NEOState {
      switch self {
      case .worried: .worried
      case .awaitingReview: .awaitingReview
      case .suggesting: .suggesting
      case .working: .working
      case .unwell: .unwell
      case .satisfied: .satisfied
      case .celebrating: .celebrating
      }
    }

    var description: String { "\(state)" }
  }

  private struct Scenario {
    var workflowState: WorkflowState?
    var next: ReadResult<NextStepReport>?
    var environment: ReadResult<EnvironmentReport>?
    var agentRun: AgentRunStatus?
    var approvedAt: ContinuousClock.Instant?

    static let momentStart = StateEngineTests.now - .seconds(4)

    mutating func apply(_ trigger: Trigger) -> Bool {
      switch trigger {
      case .worried:
        guard agentRun == nil else { return false }
        agentRun = .ended(outcome: .executionFailed, at: Self.momentStart)
      case .awaitingReview:
        guard workflowState == nil else { return false }
        workflowState = .implemented
      case .suggesting:
        guard workflowState == nil else { return false }
        workflowState = .tasked
        next = .report(
          NextStepReport(
            featureID: "f", outcome: .stepRecommended(state: .tasked, activity: "implement")))
      case .working:
        guard agentRun == nil else { return false }
        agentRun = .running
      case .unwell:
        environment = .report(StateEngineTests.gitFails)
      case .satisfied:
        guard agentRun == nil else { return false }
        agentRun = .ended(outcome: .succeeded, at: Self.momentStart)
      case .celebrating:
        approvedAt = Self.momentStart
      }
      return true
    }
  }

  @Test("every pair of triggers that can hold together resolves to the higher priority")
  func pairwise() {
    let order = NEOState.allCases
    var checked = 0
    for first in Trigger.allCases {
      for second in Trigger.allCases where first != second {
        var scenario = Scenario()
        guard scenario.apply(first), scenario.apply(second) else { continue }
        let state = scenario.workflowState ?? .approved
        let result = status(
          reported("f", state, next: scenario.next, environment: scenario.environment),
          approvedAt: scenario.approvedAt, agentRun: scenario.agentRun ?? .none)
        let winner = [first, second].min {
          order.firstIndex(of: $0.state)! < order.firstIndex(of: $1.state)!
        }!
        #expect(result.state == winner.state, "\(first) + \(second)")
        #expect(result.featureID == "f")
        #expect(result.workflowState == state.token)
        let detail: StateDetail? =
          switch winner {
          case .suggesting: .suggesting(activity: "implement")
          case .unwell: .unwell(checkName: "Git")
          default: nil
          }
        #expect(result.detail == detail, "\(first) + \(second)")
        let momentActive = [first, second].contains { $0 == .satisfied || $0 == .celebrating }
        #expect(
          result.changesAt == (momentActive ? Scenario.momentStart + .seconds(10) : nil),
          "\(first) + \(second)")
        checked += 1
      }
    }
    // 7 triggers, ordered pairs, minus the incompatible ones (two agent runs; implemented and tasked).
    #expect(checked == 34)
  }

  @Test("all compatible triggers at once: Preocupada, with the celebration still pending")
  func everything() {
    let start = Self.now - .seconds(2)
    let result = status(
      reported(
        "f", .implemented,
        next: next("f", .stepRecommended(state: .implemented, activity: "review")),
        environment: .report(Self.gitFails)),
      approvedAt: start, agentRun: .ended(outcome: .failed, at: start))
    #expect(
      result
        == NEOStatus(
          state: .worried, featureID: "f", workflowState: "implemented",
          changesAt: start + .seconds(10)))
  }

  @Test("the earliest active moment sets changesAt")
  func earliestMoment() {
    let approvedAt = Self.now - .seconds(1)
    let succeededAt = Self.now - .seconds(5)
    let result = status(
      reported("f", .approved), approvedAt: approvedAt,
      agentRun: .ended(outcome: .succeeded, at: succeededAt))
    #expect(result.state == .satisfied)
    #expect(result.changesAt == succeededAt + .seconds(10))
  }

  @Test("an ended moment does not set changesAt")
  func endedMoment() {
    let result = status(
      reported("f", .approved, environment: .report(Self.gitFails)),
      approvedAt: Self.now - .seconds(30))
    #expect(result.state == .unwell)
    #expect(result.changesAt == nil)
  }

  @Test("the same inputs give the same output")
  func deterministic() {
    let observation = reported(
      "f", .planned, next: next("f", .stepRecommended(state: .planned, activity: "tasks")),
      environment: .report(Self.gitFails))
    let inputs = EngineInputs(
      observation: observation, approvedAt: Self.now, agentRun: .running, now: Self.now)
    #expect(StateEngine.status(for: inputs) == StateEngine.status(for: inputs))
  }

  // MARK: End to end from the fixture files

  @Test(
    "SC-004: the nine real cases end to end from the fixture files",
    arguments: Fixtures.sc004CaseNames)
  func endToEnd(name: String) throws {
    let fixture = try Fixtures.workflowState(name)
    let result = QueryResult.interpret(
      exitCode: fixture.exitCode, standardOutput: fixture.standardOutput, requestedID: name)
    let actual = status(.queried(featureID: name, FeatureReads(state: result)))
    let expected: NEOStatus =
      switch name {
      case "implemented":
        NEOStatus(state: .awaitingReview, featureID: name, workflowState: "implemented")
      case "feature-unknown":
        NEOStatus(state: .unknown, featureID: name, reason: .featureUnknown(id: name))
      case "state-invalid":
        NEOStatus(state: .unknown, featureID: name, reason: .stateInvalid(id: name))
      default:
        NEOStatus(state: .idle, featureID: name, workflowState: name)
      }
    #expect(actual == expected)
  }

  @Test(
    "the real state, next step and doctor reports together (v0.7.0)",
    arguments: Fixtures.stateCaseNames)
  func endToEndWithReads(name: String) throws {
    let stateFixture = try Fixtures.load(
      Fixtures.realV070.appending(path: "workflow-state/\(name)"))
    let nextFixture = try Fixtures.workflowNext(name)
    let state = QueryResult.interpret(
      exitCode: stateFixture.exitCode, standardOutput: stateFixture.standardOutput,
      requestedID: name)
    let nextRead = NextStepReport.interpret(
      exitCode: nextFixture.exitCode, standardOutput: nextFixture.standardOutput, requestedID: name)
    func reads(_ doctor: String) throws -> ObservationResult {
      let fixture = try Fixtures.doctor(doctor)
      let environment = EnvironmentReport.interpret(
        exitCode: fixture.exitCode, standardOutput: fixture.standardOutput)
      return .queried(
        featureID: name, FeatureReads(state: state, next: nextRead, environment: environment))
    }
    let healthy = status(try reads("codex-integration-only"))
    let broken = status(try reads("not-a-repository"))
    let activity = [
      "draft": "specify", "specified": "plan", "planned": "tasks", "tasked": "implement",
    ]
    if let activity = activity[name] {
      let expected = NEOStatus(
        state: .suggesting, featureID: name, workflowState: name,
        detail: .suggesting(activity: activity))
      #expect(healthy == expected)
      // Sugerente outranks Indispuesta.
      #expect(broken == expected)
    } else if name == "implemented" {
      #expect(healthy.state == .awaitingReview)
      #expect(broken.state == .awaitingReview)
    } else {
      #expect(healthy == NEOStatus(state: .idle, featureID: name, workflowState: name))
      #expect(
        broken
          == NEOStatus(
            state: .unwell, featureID: name, workflowState: name,
            detail: .unwell(checkName: "Current Git Repository")))
    }
  }

  @Test("an observation target is chosen only with a non-empty path and feature id")
  func target() {
    #expect(ObservationTarget(projectPath: nil, featureID: "f").chosen == nil)
    #expect(ObservationTarget(projectPath: "", featureID: "f").chosen == nil)
    #expect(ObservationTarget(projectPath: "/p", featureID: nil).chosen == nil)
    #expect(ObservationTarget(projectPath: "/p", featureID: "").chosen == nil)
    let chosen = ObservationTarget(projectPath: "/p q", featureID: " f\n").chosen
    #expect(chosen?.projectPath == "/p q")
    // Passed to ai-dev unchanged.
    #expect(chosen?.featureID == " f\n")
  }
}

import Foundation
import Testing

@testable import NEOCore

/// spec 006 contracts/state-map.md: one test per rule, *Naming*, moments, and an exhaustive comparison
/// with a second implementation (SC-001). `now` is always passed in; nothing sleeps.
struct StateEngineTests {
  /// A fixed instant; every other instant is relative to it.
  private static let now = ContinuousClock.now

  private func status(
    _ observation: ObservationResult, chosen: String? = nil, approval: RecordedApproval? = nil,
    agentRun: AgentRunStatus = .none, now: ContinuousClock.Instant = StateEngineTests.now
  ) -> NEOStatus {
    StateEngine.status(
      for: EngineInputs(
        observation: observation, chosenFeature: chosen, approval: approval, agentRun: agentRun,
        now: now))
  }

  private func status(
    _ features: [ProjectFeature], environment: EnvironmentReport = Sample.healthy,
    chosen: String? = nil, approval: RecordedApproval? = nil, agentRun: AgentRunStatus = .none
  ) -> NEOStatus {
    status(
      .project(Sample.project(features, environment: environment)), chosen: chosen,
      approval: approval, agentRun: agentRun)
  }

  private func approval(_ feature: String, secondsAgo: Int) -> RecordedApproval {
    RecordedApproval(feature: feature, at: Self.now - .seconds(secondsAgo))
  }

  private static let failedRun = AgentRunStatus.ended(outcome: .failed, at: now)

  // MARK: Rule 1

  @Test("an observation that is not a project gives its reason, above everything else")
  func notAProject() {
    let cases: [(ObservationResult, UnknownReason)] = [
      (.nothingChosen, .nothingChosen),
      (.projectFolderMissing, .projectFolderMissing),
      (.aiDevNotFound, .aiDevNotFound),
      (.versionTooOld(found: "v0.3.0"), .aiDevTooOld(found: "v0.3.0")),
      (.versionUnreadable, .aiDevVersionUnreadable),
      (.manualAIDevUnusable(path: "/my tools/a\n"), .manualAIDevUnusable(path: "/my tools/a\n")),
      (.projectUnreadable(detail: "why\n"), .projectUnreadable(detail: "why\n")),
      (.projectUnreadable(detail: nil), .projectUnreadable(detail: nil)),
      (.projectFailed(.exit2), .aiDevFailed(exitCode: 2)),
      (.projectFailed(.launchFailed), .aiDevFailed(exitCode: -1)),
      (.projectFailed(.unreadable), .unreadableOutput),
      (.projectFailed(.timedOut), .timedOut),
    ]
    for (observation, reason) in cases {
      #expect(status(observation) == NEOStatus(state: .unknown, reason: reason))
      #expect(
        status(observation, chosen: "f", agentRun: Self.failedRun)
          == NEOStatus(state: .unknown, reason: reason))
    }
  }

  // MARK: Rule 2

  @Test(
    "a failed agent run is Preocupada about the chosen feature, above a review",
    arguments: [AgentRunOutcome.failed, .executionFailed])
  func worried(outcome: AgentRunOutcome) {
    // Long after the end: Preocupada is not a moment.
    let run = AgentRunStatus.ended(outcome: outcome, at: Self.now - .seconds(3600))
    #expect(
      status(
        [Sample.feature("a", .implemented), Sample.feature("f", .draft)], chosen: "f", agentRun: run
      )
        == NEOStatus(state: .worried, featureID: "f", workflowState: "draft"))
  }

  // MARK: Rule 3 and Naming

  @Test("one implemented feature waits for review, whatever feature is chosen")
  func awaitingReview() {
    let features = [Sample.feature("a", .implemented), Sample.feature("f", .planned)]
    let expected = NEOStatus(state: .awaitingReview, featureID: "a", workflowState: "implemented")
    for chosen in [nil, "a", "f", "missing"] {
      #expect(status(features, environment: Sample.gitFails, chosen: chosen) == expected)
    }
  }

  @Test("several name the chosen one if it waits, otherwise the first in ai-dev's order")
  func severalAwaitingReview() {
    let features = [
      Sample.feature("a", .draft), Sample.feature("b", .implemented),
      Sample.feature("c", .implemented), Sample.feature("d", .implemented),
    ]
    for (chosen, named) in [(nil, "b"), ("a", "b"), ("b", "b"), ("d", "d")] as [(String?, String)] {
      #expect(
        status(features, chosen: chosen)
          == NEOStatus(
            state: .awaitingReview, featureID: named, workflowState: "implemented", others: 2))
    }
  }

  // MARK: Rule 4

  @Test("an unreadable feature is Desconocida, below a review and above a suggestion")
  func unreadable() {
    let features = [
      Sample.feature("a", .planned), Sample.feature("b", .stateInvalid),
      Sample.feature("c", .featureUnknown),
    ]
    #expect(
      status(features, chosen: "a")
        == NEOStatus(state: .unknown, featureID: "b", reason: .stateInvalid(id: "b"), others: 1))
    #expect(
      status(features, chosen: "c")
        == NEOStatus(state: .unknown, featureID: "c", reason: .featureUnknown(id: "c"), others: 1))
    #expect(
      status(features + [Sample.feature("d", .implemented)], chosen: "c").state == .awaitingReview)
  }

  @Test("a chosen feature missing from the project is named and counts as one more")
  func chosenMissing() {
    #expect(
      status([Sample.feature("a", .planned)], chosen: "gone")
        == NEOStatus(state: .unknown, featureID: "gone", reason: .featureUnknown(id: "gone")))
    #expect(
      status([Sample.feature("a", .stateInvalid)], chosen: "gone").others == 1)
    #expect(status([], chosen: "gone").reason == .featureUnknown(id: "gone"))
  }

  // MARK: Rule 5

  @Test(
    "the chosen feature's next step is suggested, with the activity verbatim",
    arguments: [WorkflowState.draft, .specified, .planned, .tasked])
  func suggesting(state: WorkflowState) {
    var feature = Sample.feature("f", state)
    feature.next.outcome = .stepRecommended(state: state, activity: "do\nit \u{1F680}")
    #expect(
      status([Sample.feature("a", .draft), feature], environment: Sample.gitFails, chosen: "f")
        == NEOStatus(
          state: .suggesting, featureID: "f", workflowState: state.token,
          detail: .suggesting(activity: "do\nit \u{1F680}")))
  }

  @Test("a feature that is not chosen never suggests")
  func onlyChosenSuggests() {
    #expect(status([Sample.feature("a", .draft)]) == NEOStatus(state: .idle))
    #expect(
      status([Sample.feature("a", .draft), Sample.feature("f", .approved)], chosen: "f")
        == NEOStatus(state: .idle, featureID: "f", workflowState: "approved"))
  }

  @Test(
    "a next step for another state, or that is not step_recommended, never suggests",
    arguments: [
      NextStepReport.Outcome.stepRecommended(state: .specified, activity: "plan"),
      .workflowTerminal(state: .approved),
      .artifactsInconsistent(state: .planned, missing: ["plan.md"]), .featureUnknown, .stateInvalid,
    ])
  func noSuggestion(outcome: NextStepReport.Outcome) {
    var feature = Sample.feature("f", .planned)
    feature.next.outcome = outcome
    #expect(
      status([feature], chosen: "f")
        == NEOStatus(state: .idle, featureID: "f", workflowState: "planned"))
  }

  // MARK: Rules 6 to 10

  @Test("a running agent is Trabajando: below Sugerente, above Indispuesta")
  func working() {
    #expect(
      status(
        [Sample.feature("f", .approved)], environment: Sample.gitFails, chosen: "f",
        agentRun: .running)
        == NEOStatus(state: .working, featureID: "f", workflowState: "approved"))
    #expect(
      status([Sample.feature("f", .draft)], chosen: "f", agentRun: .running).state == .suggesting)
  }

  @Test("a check that counts is Indispuesta about the project; codex alone never counts")
  func unwell() {
    let features = [Sample.feature("f", .approved)]
    for chosen in [nil, "f"] {
      #expect(
        status(features, environment: Sample.gitFails, chosen: chosen)
          == NEOStatus(state: .unwell, detail: .unwell(checkName: "Git")))
      #expect(status(features, environment: Sample.codexFails, chosen: chosen).state == .idle)
    }
    #expect(status([], environment: Sample.gitFails).state == .unwell)
  }

  @Test("agent_succeeded is Satisfecha for 10 s, and never Celebración")
  func satisfied() {
    let features = [Sample.feature("f", .approved)]
    for seconds in [0, 3, 9, 10, 60] {
      let end = Self.now + .seconds(10 - seconds)
      let result = status(
        features, chosen: "f",
        agentRun: .ended(outcome: .succeeded, at: Self.now - .seconds(seconds)))
      #expect(
        result
          == NEOStatus(
            state: seconds < 10 ? .satisfied : .idle, featureID: "f", workflowState: "approved",
            changesAt: seconds < 10 ? end : nil))
    }
  }

  @Test("an approval of any feature is Celebración about it for 10 s")
  func celebrating() {
    let features = [Sample.feature("a", .approved), Sample.feature("f", .approved)]
    #expect(
      status(features, chosen: "f", approval: approval("a", secondsAgo: 3))
        == NEOStatus(
          state: .celebrating, featureID: "a", workflowState: "approved",
          changesAt: Self.now + .seconds(7)))
    #expect(
      status(features, chosen: "f", approval: approval("a", secondsAgo: 10))
        == NEOStatus(state: .idle, featureID: "f", workflowState: "approved"))
  }

  @Test("an approval whose feature left the project neither celebrates nor sets a moment")
  func approvedFeatureGone() {
    #expect(
      status([Sample.feature("f", .approved)], approval: approval("gone", secondsAgo: 1))
        == NEOStatus(state: .idle))
  }

  @Test("nothing to say: idle about the chosen feature, or about nothing")
  func idle() {
    for state in [WorkflowState.approved, .abandoned] {
      #expect(
        status([Sample.feature("f", state)], chosen: "f")
          == NEOStatus(state: .idle, featureID: "f", workflowState: state.token))
    }
    #expect(status([]) == NEOStatus(state: .idle))
  }

  // MARK: Moments

  @Test("changesAt is the earliest end of an active moment, even when a higher state hides it")
  func earliestMoment() {
    let features = [Sample.feature("f", .implemented)]
    let run = AgentRunStatus.ended(outcome: .succeeded, at: Self.now - .seconds(5))
    let result = status(features, approval: approval("f", secondsAgo: 1), agentRun: run)
    #expect(result.state == .awaitingReview)
    #expect(result.changesAt == Self.now + .seconds(5))
    #expect(
      status(features, approval: approval("f", secondsAgo: 1)).changesAt == Self.now + .seconds(9))
    #expect(status(features, approval: approval("f", secondsAgo: 30)).changesAt == nil)
  }

  // MARK: SC-001: a second implementation

  /// The table of contracts/state-map.md written as a list of candidates, each computed on its own;
  /// the first that applies wins. It shares no code with `StateEngine`.
  private func reference(
    _ features: [ProjectFeature], failing: Bool, chosen: String?, approved: (String, Int)?,
    run: AgentRunStatus
  ) -> NEOStatus {
    let mine = features.first { $0.id == chosen }
    func token(_ feature: ProjectFeature?) -> String? {
      if let feature, case .stateReported(let state) = feature.state { return state.rawValue }
      return nil
    }
    func about(_ state: NEOState, _ feature: ProjectFeature?) -> NEOStatus {
      NEOStatus(
        state: state, featureID: feature?.id ?? (feature == nil ? chosen : nil),
        workflowState: token(feature))
    }
    let approvedFeature = approved.flatMap { pair in features.first { $0.id == pair.0 } }
    let celebrates = approvedFeature != nil && approved!.1 < 10
    var succeededAgo: Int?
    if case .ended(.succeeded, let at) = run {
      succeededAgo = Int((Self.now - at).components.seconds)
    }
    let satisfied = succeededAgo.map { $0 < 10 } ?? false

    var candidates: [NEOStatus?] = []
    // 2
    if case .ended(let outcome, _) = run, [.failed, .executionFailed].contains(outcome) {
      candidates.append(about(.worried, mine))
    }
    // 3
    let waiting = features.filter { token($0) == "implemented" }
    candidates.append(
      (waiting.first { $0.id == chosen } ?? waiting.first).map {
        NEOStatus(
          state: .awaitingReview, featureID: $0.id, workflowState: "implemented",
          others: waiting.count - 1)
      })
    // 4
    var broken = features.filter { token($0) == nil }.map { ($0.id, $0.state == .stateInvalid) }
    if let chosen, mine == nil { broken.append((chosen, false)) }
    candidates.append(
      (broken.first { $0.0 == chosen } ?? broken.first).map { id, invalid in
        NEOStatus(
          state: .unknown, featureID: id,
          reason: invalid ? .stateInvalid(id: id) : .featureUnknown(id: id),
          others: broken.count - 1)
      })
    // 5
    if let mine, let state = token(mine),
      ["draft", "specified", "planned", "tasked"].contains(state)
    {
      var suggestion = about(.suggesting, mine)
      suggestion.detail = .suggesting(activity: "do \(state)")
      candidates.append(suggestion)
    }
    // 6 to 10
    if run == .running { candidates.append(about(.working, mine)) }
    if failing { candidates.append(NEOStatus(state: .unwell, detail: .unwell(checkName: "Git"))) }
    if satisfied { candidates.append(about(.satisfied, mine)) }
    if celebrates { candidates.append(about(.celebrating, approvedFeature)) }
    candidates.append(about(.idle, mine))

    var result = candidates.compactMap { $0 }[0]
    let ends = [satisfied ? 10 - succeededAgo! : nil, celebrates ? 10 - approved!.1 : nil]
    result.changesAt = ends.compactMap { $0 }.min().map { Self.now + .seconds($0) }
    return result
  }

  @Test("every combination of up to three features agrees with a second implementation (SC-001)")
  func exhaustive() {
    let states: [FeatureState] =
      WorkflowState.allCases.map { .stateReported($0) } + [.featureUnknown, .stateInvalid]
    let ids = ["a", "b", "c"]
    var projects: [[ProjectFeature]] = [[]]
    var latest: [[ProjectFeature]] = [[]]
    for id in ids {
      latest = latest.flatMap { project in states.map { project + [Sample.feature(id, $0)] } }
      projects += latest
    }
    #expect(projects.count == 1 + 9 + 81 + 729)
    let runs: [AgentRunStatus] = [
      .none, .running, .ended(outcome: .failed, at: Self.now),
      .ended(outcome: .executionFailed, at: Self.now),
      .ended(outcome: .succeeded, at: Self.now - .seconds(4)),
      .ended(outcome: .succeeded, at: Self.now - .seconds(10)),
    ]
    let approvals: [(String, Int)?] = [nil, ("a", 2), ("c", 6), ("a", 10), ("gone", 2)]
    var checked = 0
    var seen: Set<String> = []
    for features in projects {
      for failing in [false, true] {
        let observation = ObservationResult.project(
          Sample.project(features, environment: failing ? Sample.gitFails : Sample.healthy))
        for chosen in [nil, "a", "b", "gone"] {
          for approved in approvals {
            for run in runs {
              let actual = status(
                observation, chosen: chosen,
                approval: approved.map { approval($0.0, secondsAgo: $0.1) }, agentRun: run)
              let expected = reference(
                features, failing: failing, chosen: chosen, approved: approved, run: run)
              checked += 1
              seen.insert("\(actual.state)")
              guard actual == expected else {
                Issue.record(
                  "\(features.map(\.state)) failing \(failing) chosen \(chosen ?? "-") approved \(String(describing: approved)) run \(run): \(actual), expected \(expected)"
                )
                return
              }
            }
          }
        }
      }
    }
    #expect(checked == 820 * 2 * 4 * 5 * 6)
    #expect(seen.count == NEOState.allCases.count)
  }

  // MARK: End to end from the fixture files

  @Test("the real project: a review, and its unreadable feature once nothing waits")
  func realProject() throws {
    let fixture = try Fixtures.realWatchV070("project-snapshot")
    let observation = ObservationResult.interpretOnce(
      exitCode: fixture.exitCode, standardOutput: fixture.standardOutput)
    #expect(
      status(observation, chosen: "planned")
        == NEOStatus(state: .awaitingReview, featureID: "implemented", workflowState: "implemented")
    )
    guard case .project(let project) = observation else { return }
    let rest = project.features.filter { $0.id != "implemented" }
    #expect(status(rest, chosen: "planned").reason == .stateInvalid(id: "state-invalid"))
    #expect(
      status(rest.filter { !$0.isUnreadable }, chosen: "planned").detail
        == .suggesting(activity: "tasks"))
  }

  @Test("project-several: two features wait; the first in ai-dev's order is named")
  func severalFixture() throws {
    let fixture = try Fixtures.syntheticWatch("project-several")
    let observation = ObservationResult.interpretOnce(
      exitCode: fixture.exitCode, standardOutput: fixture.standardOutput)
    #expect(status(observation).featureID == "007-implemented")
    #expect(status(observation).others == 1)
    #expect(status(observation, chosen: "008-implemented").featureID == "008-implemented")
  }

  @Test("a project or a feature is chosen only when its value is not empty, and is kept as stored")
  func target() {
    #expect(ObservationTarget(projectPath: nil, featureID: "f").chosenProject == nil)
    #expect(ObservationTarget(projectPath: "", featureID: "f").chosenProject == nil)
    #expect(ObservationTarget(projectPath: "/p", featureID: "").chosenFeature == nil)
    let target = ObservationTarget(projectPath: "/p q", featureID: " f\n")
    #expect(target.chosenProject == "/p q")
    #expect(target.chosenFeature == " f\n")
  }
}

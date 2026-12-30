import Foundation
import NEOCore
import Testing

@testable import NEO

/// `DecisionViewModel` on fakes: nothing is ever run.
@MainActor
struct DecisionRig {
  let service = FakeObservationService(
    target: ObservationTarget(projectPath: "/p", featureID: "a"))
  let decisions = FakeDecisionService()
  let preferences: FakeApproverPreferences
  let gitGate = TestGate()
  let model: DecisionViewModel

  init(
    saved: [String: String] = [:], git: String? = "git@example.invalid",
    state: WorkflowState = .planned, mode: UpdateMode = .live, bundle: Bundle = TestBundles.english
  ) {
    preferences = FakeApproverPreferences(saved)
    let gate = gitGate
    model = DecisionViewModel(
      service: service, decisions: decisions, preferences: preferences,
      approvers: ApproverSource(preferences: preferences) { _ in
        await gate.pass()
        return git
      }, text: StatusText(bundle: bundle))
    service.snapshot.mode = mode
    service.snapshot.inUse = Self.inUse
    publish(state)
  }

  static let inUse = AIDevInUse(
    path: "/opt/ai-dev", version: "0.7.0", source: .automatic, usable: true)

  func publish(_ state: WorkflowState) {
    service.publish(project: PanelSample.project([("a", state), ("b", .draft)]))
  }

  func decision(_ verb: GateRequest.Verb = .approve, _ state: WorkflowState = .planned) -> Decision
  {
    Decision(verb: verb, projectPath: "/p", featureID: "a", state: state)
  }

  /// Opens and waits for the approver.
  @discardableResult
  func open(_ verb: GateRequest.Verb = .approve, _ state: WorkflowState = .planned) async -> Bool {
    let opened = model.open(decision(verb, state), onClose: {})
    return await eventually { model.approver != "" || !model.isReadingApprover } && opened
  }

  static func applied(_ target: WorkflowState = .tasked) -> GateRun {
    GateRun(
      result: .report(
        GateReport(
          featureID: "a", outcome: .transitionApplied, decision: .approval, approver: "x",
          fromState: .planned, suppliedTarget: target.token, target: target, reason: nil,
          missingArtifacts: [])))
  }

  static func abandoned(from state: WorkflowState) -> GateRun {
    GateRun(
      result: .report(
        GateReport(
          featureID: "a", outcome: .transitionApplied, decision: .abandonment, approver: "x",
          fromState: state, suppliedTarget: "abandoned", target: .abandoned, reason: "no budget",
          missingArtifacts: [])))
  }

  static func refused(_ outcome: GateReport.Outcome, missing: [String] = [], warnings: String = "")
    -> GateRun
  {
    GateRun(
      result: .report(
        GateReport(
          featureID: "a", outcome: outcome, decision: .approval, approver: "x",
          fromState: .planned, suppliedTarget: "tasked", target: .tasked, reason: nil,
          missingArtifacts: missing)), warnings: warnings)
  }
}

/// Spec 008 US1, data-model.md *DecisionViewModel*.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct DecisionViewModelTests {
  @Test("opening, typing and leaving run nothing and save nothing (FR-004, FR-007)")
  func nothingRuns() async {
    let rig = DecisionRig()
    #expect(rig.model.phase == .closed)
    var closes = 0
    #expect(rig.model.open(rig.decision(), onClose: { closes += 1 }))
    #expect(rig.model.phase == .editing)
    #expect(await eventually { rig.model.canConfirm })
    rig.model.typeApprover("ana")
    rig.model.typeReason("ready")
    rig.model.close()
    #expect(rig.model.phase == .closed)
    rig.model.close()
    #expect(closes == 1)
    #expect(rig.decisions.runs.isEmpty && rig.decisions.readings == 0)
    #expect(rig.preferences.saved.isEmpty)
    // The next one starts clean.
    await rig.open()
    #expect(rig.model.approver == "git@example.invalid")
    #expect(rig.model.reason == "")
  }

  @Test("Confirm runs the command shown, once, also when pressed twice (FR-005, FR-010, FR-011)")
  func confirms() async throws {
    let rig = DecisionRig()
    rig.decisions.runGate.close()
    await rig.open()
    rig.model.typeReason(" ready\n")
    let shown = try #require(rig.model.command)
    #expect(
      shown.display
        == "/opt/ai-dev workflow approve --format json --approver git@example.invalid "
        + "--reason ready -- a tasked")
    rig.model.confirm()
    rig.model.confirm()
    #expect(rig.model.phase == .running)
    #expect(await eventually { !rig.decisions.runs.isEmpty })
    #expect(rig.decisions.runs == [.init(command: shown, project: "/p")])
    // It cannot be closed, nor another one opened, and what is shown stays what was run.
    rig.model.close()
    #expect(!rig.model.open(rig.decision(), onClose: {}))
    rig.model.typeReason("other")
    rig.service.snapshot.inUse?.path = "/other/ai-dev"
    #expect(rig.model.phase == .running)
    #expect(rig.model.command == shown)
    rig.decisions.result = DecisionRig.applied()
    rig.decisions.runGate.open()
    #expect(await eventually { rig.model.phase == .finished(DecisionRig.applied()) })
    rig.model.confirm()
    #expect(rig.decisions.runs.count == 1)
    rig.model.close()
    #expect(rig.model.phase == .closed)
  }

  @Test("the state changes before the click is handled: Confirm does nothing")
  func lateChange() async {
    let rig = DecisionRig()
    await rig.open()
    #expect(rig.model.canConfirm)
    rig.publish(.tasked)
    rig.model.confirm()
    #expect(rig.model.phase == .editing)
    #expect(rig.decisions.runs.isEmpty)
  }

  @Test("the approver can arrive late, and never replaces what the user typed")
  func lateApprover() async {
    let rig = DecisionRig()
    rig.gitGate.close()
    #expect(rig.model.open(rig.decision(), onClose: {}))
    #expect(rig.model.isReadingApprover)
    #expect(!rig.model.canConfirm)
    rig.model.typeApprover("ana")
    #expect(rig.model.canConfirm)
    rig.gitGate.open()
    #expect(await eventually { !rig.model.isReadingApprover })
    #expect(rig.model.approver == "ana")
  }

  @Test("an answer for a dialog that was closed does not reach the next one")
  func answerAfterClosing() async {
    let rig = DecisionRig(saved: [:])
    rig.gitGate.close()
    #expect(rig.model.open(rig.decision(), onClose: {}))
    rig.model.close()
    rig.preferences.setApprover("ana", forProject: "/p")
    await rig.open()
    #expect(rig.model.approver == "ana")
    rig.gitGate.open()
    try? await Task.sleep(for: .milliseconds(30))
    #expect(rig.model.approver == "ana")
    #expect(rig.model.originText == "Saved for this project")
  }

  @Test("without an approver there is no command, and the dialog says why")
  func noApprover() async {
    let rig = DecisionRig(git: nil)
    await rig.open()
    #expect(!rig.model.canConfirm)
    #expect(rig.model.command == nil)
    #expect(rig.model.startsAtApprover)
    #expect(rig.model.originText == "Type who approves")
    #expect(rig.model.commandText == "Type the approver to see the command.")
    #expect(rig.model.blockedText == "Type the approver.")
    rig.model.typeApprover("ana")
    #expect(rig.model.canConfirm)
    #expect(rig.model.blockedText == nil)
  }

  @Test("a changed approver is saved only on Confirm; git's own value is not saved (FR-021)")
  func savesApprover() async {
    let same = DecisionRig()
    await same.open()
    #expect(same.model.originText == "From git")
    same.model.confirm()
    #expect(same.preferences.saved.isEmpty)

    let changed = DecisionRig()
    await changed.open()
    changed.model.typeApprover(" ana ")
    #expect(changed.model.originText == "Confirm saves it for this project")
    #expect(changed.preferences.saved.isEmpty)
    changed.model.confirm()
    #expect(changed.preferences.saved == ["/p": "ana"])
  }

  @Test("choosing another feature or project closes it while editing, and not later")
  func otherTarget() async {
    for target in [
      ObservationTarget(projectPath: "/p", featureID: "b"),
      ObservationTarget(projectPath: "/q", featureID: "a"),
    ] {
      let rig = DecisionRig()
      await rig.open()
      rig.service.snapshot.target = target
      #expect(!rig.model.canConfirm)
      #expect(await eventually { rig.model.phase == .closed })

      let running = DecisionRig()
      running.decisions.runGate.close()
      await running.open()
      running.model.confirm()
      running.service.snapshot.target = target
      try? await Task.sleep(for: .milliseconds(30))
      #expect(running.model.phase == .running)
      running.decisions.runGate.open()
      #expect(await eventually { running.model.verdict != nil })
      try? await Task.sleep(for: .milliseconds(30))
      #expect(running.model.verdict == .unknown)
    }
  }

  @Test("after the result, one reading; the state is shown when it ends, and then kept current")
  func readsAfter() async {
    let rig = DecisionRig()
    rig.decisions.readGate.close()
    rig.decisions.result = DecisionRig.applied()
    await rig.open()
    rig.model.confirm()
    #expect(await eventually { rig.model.verdict != nil })
    #expect(rig.model.stateNow == "State now: Reading…")
    #expect(await eventually { rig.decisions.readings == 1 })
    rig.publish(.planned)
    #expect(rig.model.stateNow == "State now: Reading…")
    rig.decisions.readGate.open()
    #expect(await eventually { rig.model.stateNow == "State now: Planned (planned)" })
    rig.publish(.tasked)
    #expect(rig.model.stateNow == "State now: Tasked (tasked)")
    rig.service.publish(project: nil)
    #expect(rig.model.stateNow == "NEO cannot read this feature now.")
    #expect(rig.decisions.readings == 1)
  }

  @Test("opening without live updates asks for a reading at once; with them it does not")
  func readsOnOpening() {
    let polling = DecisionRig(mode: .off)
    _ = polling.model.open(polling.decision(), onClose: {})
    #expect(polling.service.calls == ["requestRefresh"])
    let retrying = DecisionRig(mode: .restarting(attempt: 1))
    _ = retrying.model.open(retrying.decision(), onClose: {})
    #expect(retrying.service.calls == ["requestRefresh"])
    let live = DecisionRig()
    _ = live.model.open(live.decision(), onClose: {})
    #expect(live.service.calls.isEmpty)
  }

  // MARK: The service

  private func service(_ result: GateRun) -> (DecisionService, StatusRefresher) {
    let refresher = StatusRefresher(
      preferences: FakePreferences(projectPath: "/p", featureID: "a"),
      observe: { _ in .project(PanelSample.project([("a", .approved)])) })
    return (DecisionService(refresher: refresher, run: { _, _ in result }), refresher)
  }

  @Test("only an approval that reached approved is celebrated, and only once applied (FR-016)")
  func celebrates() async throws {
    let command = try #require(
      GateCommand(
        verb: .approve, executable: "/x", featureID: "a", state: .implemented, approver: "ana",
        reason: ""))
    for (result, celebrates) in [
      (DecisionRig.applied(.approved), true), (DecisionRig.applied(.tasked), false),
      (DecisionRig.refused(.stateConflict), false), (GateRun(result: .outcomeUnknown), false),
    ] {
      let (service, refresher) = service(result)
      #expect(await service.run(command, project: "/p") == result)
      await service.readAgain()
      #expect((refresher.snapshot.status.state == .celebrating) == celebrates)
      #expect(refresher.snapshot.publishCount == 1)
      refresher.stop()
    }
  }

  // MARK: Abandon (US2)

  @Test("Abandon waits for a written reason, which NEO never proposes, and says it is final")
  func abandonNeedsReason() async throws {
    for (bundle, title, final, needed, missing) in [
      (
        TestBundles.english, "Abandon this feature?", "This cannot be undone.", "Type the reason.",
        "Type a reason to see the command."
      ),
      (
        TestBundles.spanish, "¿Abandonar esta feature?", "Esto no se puede deshacer.",
        "Escribe el motivo.", "Escribe un motivo para ver el comando."
      ),
    ] {
      let rig = DecisionRig(bundle: bundle)
      await rig.open(.abandon)
      #expect(rig.model.title == title)
      #expect(
        rig.model.facts.last?.text.hasSuffix(
          "(planned) → \(StatusText(bundle: bundle).name(.abandoned))") == true)
      #expect(rig.model.notice.hasSuffix(final))
      for reason in ["", "  ", "\n\u{2028}"] {
        rig.model.typeReason(reason)
        #expect(!rig.model.canConfirm)
        #expect(rig.model.command == nil)
        #expect(rig.model.commandText == missing)
        #expect(rig.model.blockedText == needed)
        rig.model.confirm()
        #expect(rig.model.phase == .editing)
      }
      rig.model.typeReason("no budget")
      #expect(rig.model.canConfirm && rig.model.blockedText == nil)
      let shown = try #require(rig.model.command)
      #expect(
        shown.display
          == "/opt/ai-dev workflow abandon --format json --approver git@example.invalid "
          + "--reason 'no budget' -- a abandoned")
      rig.model.close()
      #expect(rig.decisions.runs.isEmpty)
      // The next one does not remember it.
      await rig.open(.abandon)
      #expect(rig.model.reason == "")
    }
  }

  @Test("the notice that it is final is only for Abandon")
  func approveIsNotFinal() async {
    let rig = DecisionRig()
    await rig.open(.approve)
    #expect(!rig.model.notice.contains("undone"))
  }

  @Test("the result shows the state ai-dev says it left, even if NEO showed another")
  func abandonedFrom() async throws {
    let rig = DecisionRig()
    await rig.open(.abandon)
    rig.model.typeReason("no budget")
    rig.decisions.result = DecisionRig.abandoned(from: .tasked)
    rig.model.confirm()
    #expect(await eventually { rig.model.verdict != nil })
    #expect(rig.decisions.runs.count == 1)
    #expect(rig.decisions.runs.first?.command.request.verb == .abandon)
    let result = try #require(rig.model.result)
    #expect(result == .init(title: "Applied", lines: ["Tasked (tasked) → Abandoned (abandoned)"]))
  }

  @Test("abandoning is never celebrated, from any state")
  func abandonIsNotCelebrated() {
    for state in WorkflowState.allCases {
      #expect(DecisionRig.abandoned(from: state).approvedFeature == nil)
    }
  }

  // MARK: Nothing that is not proven (US4)

  @Test("Confirm follows what NEO reads while the dialog is open, and nothing is run (FR-009)")
  func followsReadings() async {
    let rig = DecisionRig()
    await rig.open()
    let unreadable = "NEO cannot read this feature now."
    func feature(_ state: FeatureState) -> ProjectSnapshot {
      PanelSample.project([
        ProjectFeature(
          id: "a", state: state, next: NextStepReport(featureID: "a", outcome: .stateInvalid))
      ])
    }
    let changes: [(ProjectSnapshot?, String)] = [
      (
        PanelSample.project([("a", .approved)]),
        "This feature is now Approved (approved). Close this and decide again."
      ),
      (feature(.stateInvalid), unreadable), (feature(.featureUnknown), unreadable),
      (PanelSample.project([("b", .planned)]), unreadable), (nil, unreadable),
    ]
    for (project, why) in changes {
      rig.service.publish(project: project)
      #expect(rig.model.blockedText == why)
      #expect(!rig.model.canConfirm)
      rig.model.confirm()
      #expect(rig.model.phase == .editing)
      // The state shown is true again.
      rig.publish(.planned)
      #expect(rig.model.canConfirm && rig.model.blockedText == nil)
    }
    #expect(rig.decisions.runs.isEmpty)
  }

  @Test("each verdict has its result, and the state stays unsaid until the newer reading ends")
  func verdicts() async throws {
    let refused = DecisionRig.refused(
      .artifactsMissing, missing: ["plan.md"], warnings: "ai-dev: warning: disk")
    for (run, title, lines) in [
      (DecisionRig.applied(), "Applied", ["Planned (planned) → Tasked (tasked)"]),
      (
        refused, "Not applied",
        [
          "Required artifacts are missing (artifacts_missing)",
          "Planned (planned) → Tasked (tasked)", "Missing artifact: plan.md",
        ]
      ),
      (
        GateRun(result: .outcomeUnknown, warnings: "write failed"), "Result unknown",
        ["ai-dev did not give a clear answer. The decision may or may not have been recorded."]
      ),
      (
        GateRun(result: .failed(.timedOut)), "Result unknown",
        ["ai-dev did not give a clear answer. The decision may or may not have been recorded."]
      ),
      (
        GateRun(result: .failed(.launchFailed)), "Not run",
        ["ai-dev could not be started. Nothing was changed."]
      ),
    ] {
      let rig = DecisionRig()
      rig.decisions.result = run
      rig.decisions.readGate.close()
      await rig.open()
      rig.model.confirm()
      #expect(await eventually { rig.model.verdict != nil })
      #expect(rig.model.result == .init(title: title, lines: lines))
      #expect(rig.model.warnings == (run.warnings.isEmpty ? nil : run.warnings))
      // What NEO knew before the command is not shown as the state after it.
      #expect(rig.model.stateNow == "State now: Reading…")
      // That reading fails.
      rig.service.publish(project: nil)
      rig.decisions.readGate.open()
      #expect(await eventually { rig.model.stateNow == "NEO cannot read this feature now." })
      #expect(rig.model.result?.title == title)
      // A later change is shown too, and never changes the result.
      rig.publish(.tasked)
      #expect(rig.model.stateNow == "State now: Tasked (tasked)")
      #expect(rig.model.result?.title == title)
      #expect(rig.decisions.runs.count == 1 && rig.decisions.readings == 1)
    }
  }

  @Test("closing during the reading leaves nothing of it in the next dialog")
  func closesWhileReading() async {
    let rig = DecisionRig()
    rig.decisions.result = DecisionRig.applied()
    rig.decisions.readGate.close()
    await rig.open()
    rig.model.confirm()
    #expect(await eventually { rig.decisions.readings == 1 })
    rig.model.close()
    #expect(rig.model.phase == .closed)
    rig.publish(.tasked)
    #expect(await rig.open(.approve, .tasked))
    #expect(rig.model.verdict == nil && rig.model.canConfirm)
    rig.decisions.readGate.open()
    try? await Task.sleep(for: .milliseconds(30))
    #expect(rig.model.phase == .editing && rig.model.canConfirm)
    #expect(rig.decisions.runs.count == 1)
  }

  @Test("the reading of a closed result does not end the one of the same command confirmed again")
  func sameCommandAgain() async {
    let rig = DecisionRig()
    rig.decisions.result = DecisionRig.refused(.stateConflict)
    rig.decisions.readGate.close()
    await rig.open()
    rig.model.confirm()
    #expect(await eventually { rig.decisions.readings == 1 })
    rig.model.close()
    await rig.open()
    rig.decisions.runGate.close()
    rig.model.confirm()
    #expect(await eventually { rig.decisions.runs.count == 2 })
    #expect(rig.decisions.runs[0] == rig.decisions.runs[1])
    // The first reading ends while the second command runs; the second reading has not started.
    rig.decisions.readGate.open()
    try? await Task.sleep(for: .milliseconds(30))
    rig.decisions.readGate.close()
    rig.decisions.runGate.open()
    #expect(await eventually { rig.decisions.readings == 2 })
    #expect(rig.model.stateNow == "State now: Reading…")
    rig.decisions.readGate.open()
    #expect(await eventually { rig.model.stateNow == "State now: Planned (planned)" })
  }
}

import Foundation
import Testing

@testable import NEOCore

/// Spec 002 data-model.md (*LiveSession*), research W4 and contracts/ai-dev-watch-consumption.md
/// (*Sequence rules*), fed with decoded fixture lines.
struct LiveSessionTests {
  private func events(_ fixture: FixtureCase) throws -> [WatchEvent] {
    try Fixtures.lines(of: fixture).map { try #require(WatchEvent.decode(line: $0)) }
  }

  private func steps(_ events: [WatchEvent], featureID: String = "implemented") -> [LiveStep] {
    var session = LiveSession(featureID: featureID)
    return events.map { session.apply($0) }
  }

  private func heartbeat(_ seq: Int) -> WatchEvent { WatchEvent(seq: seq, kind: .heartbeat) }

  private static let healthy = EnvironmentReport(
    ready: true, checks: [.init(id: "git-tool", name: "Git", failed: false)])
  private static let gitFails = EnvironmentReport(
    ready: false, checks: [.init(id: "git-tool", name: "Git", failed: true)])

  /// A next step that fits `state` for feature `id`; its exact outcome does not matter where it is used.
  private func nextStep(_ id: String, _ state: FeatureState) -> NextStepReport {
    switch state {
    case .stateReported(let workflowState) where workflowState.isTerminal:
      NextStepReport(featureID: id, outcome: .workflowTerminal(state: workflowState))
    case .stateReported(let workflowState):
      NextStepReport(
        featureID: id, outcome: .stepRecommended(state: workflowState, activity: "step"))
    case .featureUnknown:
      NextStepReport(featureID: id, outcome: .featureUnknown)
    case .stateInvalid:
      NextStepReport(featureID: id, outcome: .stateInvalid)
    }
  }

  private func snapshot(
    _ seq: Int, _ features: [String: FeatureState],
    environment: EnvironmentReport = LiveSessionTests.healthy
  ) -> WatchEvent {
    WatchEvent(
      seq: seq,
      kind: .snapshot(
        features: features.reduce(into: [:]) {
          $0[$1.key] = WatchFeature(state: $1.value, next: nextStep($1.key, $1.value))
        },
        environment: environment))
  }

  private func change(_ seq: Int, _ feature: String, _ state: WorkflowState) -> WatchEvent {
    WatchEvent(
      seq: seq,
      kind: .workflowStateChanged(feature: feature, state: .stateReported(state), humanGate: nil))
  }

  private func stopped(_ seq: Int, _ reason: StopReason) -> WatchEvent {
    WatchEvent(seq: seq, kind: .watchStopped(reason: reason, detail: nil, remedy: nil))
  }

  // MARK: Real and synthetic sessions

  @Test("approval-live: the snapshot state, the approval, nothing in between, then the end")
  func approvalLive() throws {
    var session = LiveSession(featureID: "implemented")
    let result = try events(try Fixtures.realWatch("approval-live")).map { session.apply($0) }
    #expect(result.first == .state(.stateReported(.implemented)))
    #expect(result.last == .ended(.signal, nil, nil))
    let states = result.filter {
      if case .state = $0 { return true }
      return false
    }
    // The approval publishes approved as a recorded approval (spec 004 research E8); the
    // next_step_changed after it publishes approved again with the terminal next step (research E5),
    // without reporting the approval a second time.
    #expect(states.first == .state(.stateReported(.implemented)))
    #expect(states.count == 3)
    #expect(states[1] == .state(.stateReported(.approved), recordedApproval: true))
    #expect(states[2] == .state(.stateReported(.approved)))
    #expect(
      result.dropFirst().dropLast().allSatisfy {
        $0 == .nothing || $0 == states[1] || $0 == states[2]
      })
    #expect(session.next?.outcome == .workflowTerminal(state: .approved))
  }

  @Test("approval-without-gate gives the same states, and the last one is Idle (Q1, FR-005)")
  func approvalWithoutGate() throws {
    let result = steps(try events(try Fixtures.syntheticWatch("approval-without-gate")))
    #expect(result == [.state(.stateReported(.implemented)), .state(.stateReported(.approved))])
    let status = StateEngine.status(
      for: EngineInputs(
        observation: .queried(
          featureID: "implemented",
          FeatureReads(
            state: .report(
              WorkflowStateReport(featureID: "implemented", outcome: .stateReported(.approved))))),
        now: .now))
    #expect(status.state == .idle)
  }

  @Test("other-feature: only the snapshot state, then nothing twice")
  func otherFeature() throws {
    let result = steps(try events(try Fixtures.syntheticWatch("other-feature")))
    #expect(result == [.state(.stateReported(.implemented)), .nothing, .nothing])
  }

  @Test("feature-removed gives featureUnknown")
  func featureRemoved() throws {
    let result = steps(try events(try Fixtures.syntheticWatch("feature-removed")))
    #expect(result == [.state(.stateReported(.implemented)), .state(.featureUnknown)])
  }

  @Test("a feature_added of the observed id gives its state")
  func featureAdded() {
    let added = WatchEvent(
      seq: 2,
      kind: .featureAdded(
        feature: "implemented",
        WatchFeature(
          state: .stateReported(.draft),
          next: nextStep("implemented", .stateReported(.draft)))))
    #expect(
      steps([snapshot(1, [:]), added]) == [.state(.featureUnknown), .state(.stateReported(.draft))])
  }

  @Test("a snapshot without the observed id gives featureUnknown")
  func snapshotWithoutID() {
    #expect(
      steps([snapshot(1, ["other": .stateReported(.draft)])]) == [.state(.featureUnknown)])
  }

  @Test("unknown-event-and-members: the snapshot state, nothing, then the change")
  func unknownEvent() throws {
    let result = steps(try events(try Fixtures.syntheticWatch("unknown-event-and-members")))
    #expect(
      result == [.state(.stateReported(.implemented)), .nothing, .state(.stateReported(.approved))])
  }

  @Test("no-snapshot-first is a protocol error")
  func noSnapshotFirst() throws {
    #expect(steps(try events(try Fixtures.syntheticWatch("no-snapshot-first"))) == [.protocolError])
  }

  @Test("a first event with seq other than 1 is a protocol error")
  func firstSeqNotOne() {
    #expect(steps([snapshot(2, [:])]) == [.protocolError])
    #expect(steps([stopped(2, .signal)]) == [.protocolError])
  }

  @Test("any event after the end is a protocol error")
  func afterEnd() {
    var session = LiveSession(featureID: "implemented")
    #expect(session.apply(snapshot(1, [:])) == .state(.featureUnknown))
    #expect(session.apply(stopped(2, .signal)) == .ended(.signal, nil, nil))
    #expect(session.phase == .ended)
    #expect(session.apply(heartbeat(3)) == .protocolError)
    #expect(session.phase == .ended)
  }

  @Test("watch-unavailable at seq 1 ends with ai-dev's detail and remedy")
  func watchUnavailable() throws {
    let result = steps(try events(try Fixtures.syntheticWatch("watch-unavailable")))
    #expect(
      result == [
        .ended(
          .watchUnavailable, "inotify watch limit reached (fs.inotify.max_user_watches)",
          "sudo sysctl fs.inotify.max_user_watches=524288")
      ])
  }

  @Test("project-gone and internal-error end with their reason")
  func otherEnds() throws {
    #expect(
      steps(try events(try Fixtures.syntheticWatch("project-gone"))).last
        == .ended(.projectGone, nil, nil))
    #expect(
      steps(try events(try Fixtures.syntheticWatch("internal-error"))).last
        == .ended(.internalError, "synthetic internal failure", nil))
  }

  // MARK: Sequence cases (FR-004)

  @Test("seq-gap: states at 1 and 2; the change at 4 is a gap that ends the session (G9 finding 3)")
  func seqGap() throws {
    var session = LiveSession(featureID: "implemented")
    let all = try events(try Fixtures.syntheticWatch("seq-gap"))
    #expect(session.phase == .awaitingFirst)
    #expect(session.lastSeq == nil)
    #expect(session.apply(all[0]) == .state(.stateReported(.tasked)))
    #expect(session.phase == .live)
    #expect(session.apply(all[1]) == .state(.stateReported(.implemented)))
    #expect(session.apply(all[2]) == .protocolError)
    #expect(session.phase == .ended)
  }

  @Test("repeat-seq: the repeated 2 ends the session")
  func repeatSeq() throws {
    var session = LiveSession(featureID: "implemented")
    let all = try events(try Fixtures.syntheticWatch("repeat-seq"))
    #expect(session.apply(all[0]) == .state(.stateReported(.tasked)))
    #expect(session.apply(all[1]) == .state(.stateReported(.implemented)))
    #expect(session.apply(all[2]) == .protocolError)
    #expect(session.phase == .ended)
  }

  @Test(
    "a snapshot that skips seq numbers is applied at once; a repeated snapshot ends the session")
  func gappedSnapshot() {
    var session = LiveSession(featureID: "implemented")
    _ = session.apply(snapshot(1, ["implemented": .stateReported(.draft)]))
    #expect(
      session.apply(change(2, "implemented", .specified)) == .state(.stateReported(.specified)))
    #expect(
      session.apply(snapshot(5, ["implemented": .stateReported(.planned)]))
        == .state(.stateReported(.planned)))
    #expect(session.phase == .live)
    #expect(session.lastSeq == 5)
    #expect(session.apply(snapshot(5, ["implemented": .stateReported(.planned)])) == .protocolError)
  }

  @Test("resync: nothing at 2 and 3, restored at 4")
  func resync() throws {
    var session = LiveSession(featureID: "implemented")
    let all = try events(try Fixtures.syntheticWatch("resync"))
    #expect(session.apply(all[0]) == .state(.stateReported(.tasked)))
    #expect(session.apply(all[1]) == .nothing)
    #expect(session.phase == .awaitingSnapshot)
    #expect(session.apply(all[2]) == .nothing)
    #expect(session.phase == .awaitingSnapshot)
    #expect(session.apply(all[3]) == .state(.stateReported(.implemented)))
    #expect(session.phase == .live)
  }

  @Test("after resync_required, a snapshot with seq not above the last is ignored")
  func staleSnapshot() {
    var session = LiveSession(featureID: "implemented")
    #expect(session.apply(snapshot(1, ["implemented": .stateReported(.draft)])) != .nothing)
    #expect(
      session.apply(change(2, "implemented", .specified)) == .state(.stateReported(.specified)))
    #expect(session.apply(WatchEvent(seq: 3, kind: .resyncRequired)) == .nothing)
    #expect(session.phase == .awaitingSnapshot)
    #expect(session.apply(snapshot(3, ["implemented": .stateReported(.planned)])) == .nothing)
    #expect(session.apply(snapshot(2, ["implemented": .stateReported(.planned)])) == .nothing)
    #expect(session.phase == .awaitingSnapshot)
    #expect(
      session.apply(snapshot(4, ["implemented": .stateReported(.planned)]))
        == .state(.stateReported(.planned)))
    #expect(session.phase == .live)
  }

  @Test("watch_stopped while awaiting a snapshot ends the session")
  func stoppedWhileAwaiting() {
    var session = LiveSession(featureID: "implemented")
    _ = session.apply(snapshot(1, [:]))
    #expect(session.apply(WatchEvent(seq: 2, kind: .resyncRequired)) == .nothing)
    #expect(session.phase == .awaitingSnapshot)
    #expect(session.apply(stopped(3, .internalError)) == .ended(.internalError, nil, nil))
    #expect(session.phase == .ended)
  }

  @Test("heartbeats in sequence keep the session live and change nothing")
  func heartbeats() {
    var session = LiveSession(featureID: "implemented")
    _ = session.apply(snapshot(1, [:]))
    #expect(session.apply(heartbeat(2)) == .nothing)
    #expect(session.apply(heartbeat(3)) == .nothing)
    #expect(session.phase == .live)
    #expect(session.lastSeq == 3)
  }

  // MARK: spec 004: next and environment (research E5)

  @Test("the session keeps the snapshot's next step and environment")
  func snapshotReads() {
    var session = LiveSession(featureID: "f")
    #expect(session.next == nil)
    #expect(session.environment == nil)
    #expect(
      session.apply(snapshot(1, ["f": .stateReported(.planned)], environment: Self.gitFails))
        == .state(.stateReported(.planned)))
    #expect(session.next == nextStep("f", .stateReported(.planned)))
    #expect(session.environment == Self.gitFails)
  }

  @Test("next_step_changed of the observed feature replaces its next step and publishes")
  func nextStepChanged() throws {
    var session = LiveSession(featureID: "planned")
    let events = try events(try Fixtures.syntheticWatch("next-step-changed"))
    #expect(session.apply(events[0]) == .state(.stateReported(.specified)))
    #expect(
      session.next?.outcome == .stepRecommended(state: .specified, activity: "plan"))
    #expect(session.apply(events[1]) == .state(.stateReported(.planned)))
    // Until next_step_changed arrives, the next step is the old one (research E6 handles the mismatch).
    #expect(session.next?.outcome == .stepRecommended(state: .specified, activity: "plan"))
    #expect(session.apply(events[2]) == .nothing)
    #expect(session.apply(events[3]) == .state(.stateReported(.planned)))
    #expect(session.next?.outcome == .stepRecommended(state: .planned, activity: "tasks"))
  }

  @Test("another feature's next_step_changed changes nothing")
  func otherFeatureNext() {
    var session = LiveSession(featureID: "f")
    _ = session.apply(snapshot(1, ["f": .stateReported(.planned)]))
    let before = session.next
    let other = WatchEvent(
      seq: 2,
      kind: .nextStepChanged(
        feature: "g",
        next: NextStepReport(featureID: "g", outcome: .workflowTerminal(state: .approved))))
    #expect(session.apply(other) == .nothing)
    #expect(session.next == before)
    #expect(session.lastSeq == 2)
  }

  @Test("feature_added carries the next step; feature_removed clears it")
  func addedRemovedNext() {
    var session = LiveSession(featureID: "f")
    _ = session.apply(snapshot(1, [:]))
    #expect(session.next == nil)
    let added = WatchEvent(
      seq: 2,
      kind: .featureAdded(
        feature: "f",
        WatchFeature(state: .stateReported(.draft), next: nextStep("f", .stateReported(.draft)))))
    #expect(session.apply(added) == .state(.stateReported(.draft)))
    #expect(session.next == nextStep("f", .stateReported(.draft)))
    #expect(
      session.apply(WatchEvent(seq: 3, kind: .featureRemoved(feature: "f")))
        == .state(.featureUnknown))
    #expect(session.next == nil)
  }

  @Test("the snapshot after a resync replaces the next step and environment")
  func resyncReplaces() {
    var session = LiveSession(featureID: "f")
    _ = session.apply(snapshot(1, ["f": .stateReported(.draft)], environment: Self.gitFails))
    _ = session.apply(WatchEvent(seq: 2, kind: .resyncRequired))
    #expect(
      session.apply(snapshot(3, ["f": .stateReported(.tasked)]))
        == .state(.stateReported(.tasked)))
    #expect(session.next == nextStep("f", .stateReported(.tasked)))
    #expect(session.environment == Self.healthy)
  }

  // MARK: spec 004 US3: environment_changed

  @Test("environment_changed replaces the environment and republishes the current state")
  func environmentChanged() throws {
    var session = LiveSession(featureID: "approved")
    let events = try events(try Fixtures.syntheticWatch("environment-changed"))
    #expect(session.apply(events[0]) == .state(.stateReported(.approved)))
    #expect(session.environment?.firstCountingFailure == nil)
    #expect(session.apply(events[1]) == .state(.stateReported(.approved)))
    #expect(session.environment?.firstCountingFailure?.name == "Git")
    #expect(session.apply(events[2]) == .state(.stateReported(.approved)))
    #expect(session.environment?.firstCountingFailure == nil)
  }

  @Test("environment_changed applies whatever feature is observed, an unknown one included")
  func environmentChangedUnknownFeature() {
    var session = LiveSession(featureID: "missing")
    _ = session.apply(snapshot(1, ["f": .stateReported(.planned)]))
    let change = WatchEvent(seq: 2, kind: .environmentChanged(environment: Self.gitFails))
    #expect(session.apply(change) == .state(.featureUnknown))
    #expect(session.environment == Self.gitFails)
  }

  // MARK: spec 004 US4: recorded approvals

  private func gated(
    _ seq: Int, _ feature: String, _ state: WorkflowState, _ gate: HumanGateDecision?
  ) -> WatchEvent {
    WatchEvent(
      seq: seq,
      kind: .workflowStateChanged(
        feature: feature, state: .stateReported(state), humanGate: gate))
  }

  @Test("only a change to approved with an approval gate, for the observed feature, is recorded")
  func recordedApprovalOnly() {
    var session = LiveSession(featureID: "f")
    _ = session.apply(
      snapshot(1, ["f": .stateReported(.implemented), "g": .stateReported(.implemented)]))
    // Another feature's approval.
    #expect(session.apply(gated(2, "g", .approved, .approval)) == .nothing)
    // No gate, an abandonment gate, an unknown decision.
    #expect(session.apply(gated(3, "f", .approved, nil)) == .state(.stateReported(.approved)))
    #expect(
      session.apply(gated(4, "f", .abandoned, .abandonment)) == .state(.stateReported(.abandoned)))
    #expect(
      session.apply(gated(5, "f", .approved, .other("future"))) == .state(.stateReported(.approved))
    )
    // An approval gate on a change to another state does not count.
    #expect(session.apply(gated(6, "f", .tasked, .approval)) == .state(.stateReported(.tasked)))
    #expect(
      session.apply(gated(7, "f", .approved, .approval))
        == .state(.stateReported(.approved), recordedApproval: true))
  }

  @Test("never from a snapshot, feature_added or the snapshot after a resync")
  func noApprovalFromFullStates() {
    var session = LiveSession(featureID: "f")
    #expect(
      session.apply(snapshot(1, ["f": .stateReported(.approved)]))
        == .state(.stateReported(.approved)))
    #expect(
      session.apply(WatchEvent(seq: 2, kind: .featureRemoved(feature: "f")))
        == .state(.featureUnknown))
    let added = WatchEvent(
      seq: 3,
      kind: .featureAdded(
        feature: "f",
        WatchFeature(
          state: .stateReported(.approved), next: nextStep("f", .stateReported(.approved)))))
    #expect(session.apply(added) == .state(.stateReported(.approved)))
    #expect(session.apply(WatchEvent(seq: 4, kind: .resyncRequired)) == .nothing)
    #expect(
      session.apply(snapshot(5, ["f": .stateReported(.approved)]))
        == .state(.stateReported(.approved)))
  }
}

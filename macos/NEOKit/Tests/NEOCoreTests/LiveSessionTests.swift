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

  private func snapshot(_ seq: Int, _ features: [String: FeatureState]) -> WatchEvent {
    WatchEvent(seq: seq, kind: .snapshot(features: features))
  }

  private func change(_ seq: Int, _ feature: String, _ state: WorkflowState) -> WatchEvent {
    WatchEvent(
      seq: seq, kind: .workflowStateChanged(feature: feature, state: .stateReported(state)))
  }

  private func stopped(_ seq: Int, _ reason: StopReason) -> WatchEvent {
    WatchEvent(seq: seq, kind: .watchStopped(reason: reason, detail: nil, remedy: nil))
  }

  // MARK: Real and synthetic sessions

  @Test("approval-live: the snapshot state, the approval, nothing in between, then the end")
  func approvalLive() throws {
    let result = steps(try events(try Fixtures.realWatch("approval-live")))
    #expect(result.first == .state(.stateReported(.implemented)))
    #expect(result.last == .ended(.signal, nil, nil))
    let states = result.filter {
      if case .state = $0 { return true }
      return false
    }
    #expect(states == [.state(.stateReported(.implemented)), .state(.stateReported(.approved))])
    #expect(result.dropFirst().dropLast().allSatisfy { $0 == .nothing || $0 == states[1] })
  }

  @Test("approval-without-gate gives the same states, and the last one is Idle (Q1, FR-005)")
  func approvalWithoutGate() throws {
    let result = steps(try events(try Fixtures.syntheticWatch("approval-without-gate")))
    #expect(result == [.state(.stateReported(.implemented)), .state(.stateReported(.approved))])
    let status = StateEngine.status(
      for: .queried(
        featureID: "implemented",
        .report(WorkflowStateReport(featureID: "implemented", outcome: .stateReported(.approved)))))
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
      seq: 2, kind: .featureAdded(feature: "implemented", state: .stateReported(.draft)))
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
}

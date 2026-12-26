import Foundation
import Testing

@testable import NEOCore

/// Spec 006 data-model.md (*ProjectSession*), with spec 002's sequence rules (research W4 and
/// contracts/ai-dev-watch-consumption.md, *Sequence rules*), fed with decoded fixture lines.
struct ProjectSessionTests {
  private func events(_ name: String) throws -> [WatchEvent] {
    try events(try Fixtures.syntheticWatch(name))
  }

  private func events(_ fixture: FixtureCase) throws -> [WatchEvent] {
    try Fixtures.lines(of: fixture).map { try #require(WatchEvent.decode(line: $0)) }
  }

  private func steps(_ events: [WatchEvent]) -> [ProjectStep] {
    var session = ProjectSession()
    return events.map { session.apply($0) }
  }

  /// A step reduced to what most tests compare: the state of `id`, or the step's name.
  private enum Seen: Equatable {
    case state(FeatureState?)
    case approved(String)
    case nothing
    case ended(StopReason)
    case protocolError
  }

  private func seen(_ steps: [ProjectStep], _ id: String = "implemented") -> [Seen] {
    steps.map { step in
      switch step {
      case .changed(_, .some(let approved)): .approved(approved)
      case .changed(let project, nil): .state(project.feature(id)?.state)
      case .nothing: .nothing
      case .ended(let reason, _, _): .ended(reason)
      case .protocolError: .protocolError
      }
    }
  }

  private func event(_ seq: Int, _ kind: WatchEvent.Kind) -> WatchEvent {
    WatchEvent(seq: seq, kind: kind)
  }

  private func snapshot(_ seq: Int, _ features: [ProjectFeature] = []) -> WatchEvent {
    event(seq, .snapshot(Sample.project(features)))
  }

  private func change(
    _ seq: Int, _ feature: String, _ state: WorkflowState, _ gate: HumanGateDecision? = nil
  ) -> WatchEvent {
    event(
      seq,
      .workflowStateChanged(feature: feature, state: .stateReported(state), humanGate: gate))
  }

  private func stopped(_ seq: Int, _ reason: StopReason) -> WatchEvent {
    event(seq, .watchStopped(reason: reason, detail: nil, remedy: nil))
  }

  // MARK: Real and synthetic sessions

  @Test("the real whole-project approval: the snapshot, the approval, the next step, the end")
  func approvalLive() throws {
    var session = ProjectSession()
    let all = try events(try Fixtures.realWatchV070("project-approval-live"))
    let result = seen(all.map { session.apply($0) }, "waiting-review")
    #expect(
      result == [
        .state(.stateReported(.implemented)), .approved("waiting-review"),
        .state(.stateReported(.approved)), .ended(.signal),
      ])
    #expect(
      session.project?.feature("waiting-review")?.next.outcome
        == .workflowTerminal(state: .approved))
    #expect(session.project?.features.count == 10)
  }

  @Test("an approval without a gate changes the state and records no approval")
  func approvalWithoutGate() throws {
    #expect(
      seen(steps(try events("approval-without-gate"))) == [
        .state(.stateReported(.implemented)), .state(.stateReported(.approved)),
      ])
  }

  @Test("project-events: the project after each event")
  func projectEvents() throws {
    let all = try events("project-events")
    var session = ProjectSession()
    var projects: [ProjectSnapshot] = []
    for event in all.prefix(8) {
      guard case .changed(let project, nil) = session.apply(event) else {
        // The state change of line 5 carries an approval of `implemented`, not of `approved`.
        Issue.record("line \(event.seq) gave no plain change")
        return
      }
      projects.append(project)
      #expect(session.project == project)
    }
    #expect(projects[0].features.map(\.id) == ["a-tasked", "b-specified", "fin"])
    #expect(projects[0].setup.agents.first?.availability == .available)
    #expect(projects[1].setup.agents.first?.availability == .unavailable)
    #expect(projects[1].features == projects[0].features)
    #expect(projects[1].environment.firstCountingFailure == nil)
    #expect(projects[2].environment.firstCountingFailure != nil)
    // By bytes: `é` written as e + accent goes before `fin`.
    #expect(
      projects[3].features.map(\.id) == ["a-tasked", "b-specified", "e\u{301}tape", "fin"])
    #expect(projects[4].feature("a-tasked")?.state == .stateReported(.implemented))
    #expect(projects[4].feature("a-tasked")?.next == projects[0].feature("a-tasked")?.next)
    #expect(projects[4].feature("b-specified") == projects[0].feature("b-specified"))
    #expect(
      projects[5].feature("b-specified")?.artifacts.map(\.status)
        == ["present", "present", "present"])
    #expect(
      projects[6].feature("a-tasked")?.next.outcome
        == .stepRecommended(state: .implemented, activity: "review"))
    #expect(projects[7].features.map(\.id) == ["a-tasked", "b-specified", "e\u{301}tape"])
    #expect(session.apply(all[8]) == .nothing)
    #expect(session.apply(all[9]) == .nothing)
    #expect(session.phase == .awaitingSnapshot)
    guard case .changed(let last, nil) = session.apply(all[10]) else {
      Issue.record("the snapshot after resync_required was not applied")
      return
    }
    #expect(last.features.map(\.id) == ["a-tasked", "b-specified"])
    #expect(last.environment.firstCountingFailure == nil)
    #expect(session.apply(all[11]) == .ended(.signal, nil, nil))
  }

  @Test("a change of a feature the project does not have ends the session")
  func unknownFeature() throws {
    #expect(steps(try events("project-unknown-feature-event")).last == .protocolError)
    #expect(
      seen(steps(try events("other-feature"))).dropFirst() == [.protocolError, .protocolError])
    for kind in [
      WatchEvent.Kind.workflowStateChanged(
        feature: "g", state: .stateReported(.approved), humanGate: .approval),
      .nextStepChanged(feature: "g", next: Sample.feature("g", .draft).next),
      .artifactsChanged(feature: "g", []),
    ] {
      var session = ProjectSession()
      _ = session.apply(snapshot(1, [Sample.feature("f", .draft)]))
      #expect(session.apply(event(2, kind)) == .protocolError)
      #expect(session.phase == .ended)
    }
  }

  @Test("feature_added replaces a feature with the same id; feature_removed removes it")
  func addedRemoved() {
    var session = ProjectSession()
    _ = session.apply(snapshot(1, [Sample.feature("b", .draft)]))
    _ = session.apply(event(2, .featureAdded(Sample.feature("a", .planned))))
    _ = session.apply(event(3, .featureAdded(Sample.feature("c", .planned))))
    _ = session.apply(event(4, .featureAdded(Sample.feature("b", .tasked))))
    #expect(
      session.project?.features == [
        Sample.feature("a", .planned), Sample.feature("b", .tasked), Sample.feature("c", .planned),
      ])
    _ = session.apply(event(5, .featureRemoved(feature: "b")))
    #expect(session.project?.features.map(\.id) == ["a", "c"])
    // Already gone: ai-dev and NEO agree.
    #expect(session.apply(event(6, .featureRemoved(feature: "b"))) != .protocolError)
  }

  @Test("feature-removed leaves the project without it")
  func featureRemoved() throws {
    #expect(
      seen(steps(try events("feature-removed"))) == [
        .state(.stateReported(.implemented)), .state(nil),
      ])
  }

  @Test("unknown-event-and-members: the snapshot, nothing, then the change")
  func unknownEvent() throws {
    #expect(
      seen(steps(try events("unknown-event-and-members"))) == [
        .state(.stateReported(.implemented)), .nothing, .state(.stateReported(.approved)),
      ])
  }

  @Test("next-step-changed: the state first, then the next step")
  func nextStepChanged() throws {
    var session = ProjectSession()
    let all = try events("next-step-changed")
    _ = session.apply(all[0])
    _ = session.apply(all[1])
    #expect(session.project?.feature("planned")?.state == .stateReported(.planned))
    // Until next_step_changed arrives, the next step is the old one; the engine handles it.
    #expect(
      session.project?.feature("planned")?.next.outcome
        == .stepRecommended(state: .specified, activity: "plan"))
    _ = session.apply(all[2])
    _ = session.apply(all[3])
    #expect(
      session.project?.feature("planned")?.next.outcome
        == .stepRecommended(state: .planned, activity: "tasks"))
  }

  @Test("environment-changed replaces the environment only")
  func environmentChanged() throws {
    let projects = steps(try events("environment-changed")).compactMap { step in
      if case .changed(let project, _) = step { project } else { nil }
    }
    #expect(projects.map { $0.environment.firstCountingFailure?.name } == [nil, "Git", nil])
    #expect(projects.allSatisfy { $0.features == projects[0].features })
  }

  // MARK: Beginning and end

  @Test("no-snapshot-first, or a first seq other than 1, is a protocol error")
  func firstEvent() throws {
    #expect(steps(try events("no-snapshot-first")) == [.protocolError])
    #expect(steps([snapshot(2)]) == [.protocolError])
    #expect(steps([stopped(2, .signal)]) == [.protocolError])
  }

  @Test("any event after the end is a protocol error")
  func afterEnd() {
    var session = ProjectSession()
    _ = session.apply(snapshot(1))
    #expect(session.apply(stopped(2, .signal)) == .ended(.signal, nil, nil))
    #expect(session.phase == .ended)
    #expect(session.apply(event(3, .heartbeat)) == .protocolError)
    #expect(session.phase == .ended)
  }

  @Test("each ending keeps its reason, detail and remedy")
  func ends() throws {
    #expect(
      steps(try events("watch-unavailable")) == [
        .ended(
          .watchUnavailable, "inotify watch limit reached (fs.inotify.max_user_watches)",
          "sudo sysctl fs.inotify.max_user_watches=524288")
      ])
    #expect(steps(try events("project-gone")).last == .ended(.projectGone, nil, nil))
    #expect(
      steps(try events("internal-error")).last
        == .ended(.internalError, "synthetic internal failure", nil))
  }

  // MARK: Sequence rules (spec 002 FR-004)

  @Test("seq-gap: the change at 4 is a gap that ends the session")
  func seqGap() throws {
    var session = ProjectSession()
    let all = try events("seq-gap")
    #expect(session.phase == .awaitingFirst)
    #expect(session.lastSeq == nil)
    #expect(seen([session.apply(all[0])]) == [.state(.stateReported(.tasked))])
    #expect(session.phase == .live)
    #expect(seen([session.apply(all[1])]) == [.state(.stateReported(.implemented))])
    #expect(session.apply(all[2]) == .protocolError)
    #expect(session.phase == .ended)
  }

  @Test("repeat-seq: the repeated 2 ends the session")
  func repeatSeq() throws {
    #expect(
      seen(steps(Array(try events("repeat-seq").prefix(3)))) == [
        .state(.stateReported(.tasked)), .state(.stateReported(.implemented)), .protocolError,
      ])
  }

  @Test("a snapshot that skips seq numbers is applied; a repeated snapshot ends the session")
  func gappedSnapshot() {
    var session = ProjectSession()
    _ = session.apply(snapshot(1, [Sample.feature("f", .draft)]))
    _ = session.apply(change(2, "f", .specified))
    let planned = Sample.project([Sample.feature("f", .planned)])
    #expect(session.apply(event(5, .snapshot(planned))) == .changed(planned))
    #expect(session.phase == .live)
    #expect(session.lastSeq == 5)
    #expect(session.apply(event(5, .snapshot(planned))) == .protocolError)
  }

  @Test("resync: nothing at 2 and 3, restored at 4")
  func resync() throws {
    #expect(
      seen(steps(try events("resync"))) == [
        .state(.stateReported(.tasked)), .nothing, .nothing, .state(.stateReported(.implemented)),
      ])
  }

  @Test("after resync_required, a snapshot with seq not above the last is ignored")
  func staleSnapshot() {
    var session = ProjectSession()
    _ = session.apply(snapshot(1, [Sample.feature("f", .draft)]))
    _ = session.apply(change(2, "f", .specified))
    #expect(session.apply(event(3, .resyncRequired)) == .nothing)
    let planned = [Sample.feature("f", .planned)]
    #expect(session.apply(snapshot(3, planned)) == .nothing)
    #expect(session.apply(snapshot(2, planned)) == .nothing)
    #expect(session.phase == .awaitingSnapshot)
    #expect(session.apply(snapshot(4, planned)) == .changed(Sample.project(planned)))
    #expect(session.phase == .live)
  }

  @Test("watch_stopped while awaiting a snapshot ends the session")
  func stoppedWhileAwaiting() {
    #expect(
      steps([snapshot(1), event(2, .resyncRequired), stopped(3, .internalError)]).last
        == .ended(.internalError, nil, nil))
  }

  @Test("heartbeats in sequence keep the session live and change nothing")
  func heartbeats() {
    var session = ProjectSession()
    _ = session.apply(snapshot(1))
    #expect(session.apply(event(2, .heartbeat)) == .nothing)
    #expect(session.apply(event(3, .heartbeat)) == .nothing)
    #expect(session.phase == .live)
    #expect(session.lastSeq == 3)
  }

  // MARK: Recorded approvals (CLAUDE.md §3 rule 4)

  @Test("only a change to approved with an approval gate is recorded, for any feature")
  func recordedApprovalOnly() {
    var session = ProjectSession()
    _ = session.apply(
      snapshot(1, [Sample.feature("f", .implemented), Sample.feature("g", .implemented)]))
    let changes: [(WatchEvent, Seen)] = [
      (change(2, "g", .approved, .approval), .approved("g")),
      (change(3, "f", .approved), .state(.stateReported(.approved))),
      (change(4, "f", .abandoned, .abandonment), .state(.stateReported(.abandoned))),
      (change(5, "f", .approved, .other("future")), .state(.stateReported(.approved))),
      (change(6, "f", .tasked, .approval), .state(.stateReported(.tasked))),
      (change(7, "f", .approved, .approval), .approved("f")),
    ]
    for (event, expected) in changes {
      #expect(seen([session.apply(event)], "f") == [expected], "\(event.seq)")
    }
  }

  @Test("never from a snapshot, feature_added or the snapshot after a resync")
  func noApprovalFromFullStates() {
    let approved = Sample.feature("f", .approved)
    let result = steps([
      snapshot(1, [approved]), event(2, .featureRemoved(feature: "f")),
      event(3, .featureAdded(approved)), event(4, .resyncRequired), snapshot(5, [approved]),
    ])
    for case .changed(_, let approvedFeature) in result {
      #expect(approvedFeature == nil)
    }
    #expect(!result.contains(.protocolError))
  }
}

import Foundation
import Testing

@testable import NEOCore

/// Spec 002 research W2 and contracts/ai-dev-watch-consumption.md (*Line acceptance*), against the
/// real `watch` captures of ai-dev v0.5.2 and the synthetic cases.
struct WatchEventTests {
  private func data(_ text: String) -> Data { Data(text.utf8) }

  /// The contract's type name of a decoded event.
  private func typeName(_ event: WatchEvent) -> String {
    switch event.kind {
    case .snapshot: "snapshot"
    case .workflowStateChanged: "workflow_state_changed"
    case .featureAdded: "feature_added"
    case .featureRemoved: "feature_removed"
    case .resyncRequired: "resync_required"
    case .watchStopped: "watch_stopped"
    case .heartbeat: "heartbeat"
    case .other(let type): type
    }
  }

  /// The envelope's `type` member of a raw line.
  private func rawType(_ line: Data) throws -> String {
    let object = try #require(try JSONSerialization.jsonObject(with: line) as? [String: Any])
    return try #require(object["type"] as? String)
  }

  private func decodeAll(_ fixture: FixtureCase) throws -> [WatchEvent] {
    try Fixtures.lines(of: fixture).map { try #require(WatchEvent.decode(line: $0)) }
  }

  private func snapshotFeatures(_ event: WatchEvent) throws -> [String: FeatureState] {
    guard case .snapshot(let features) = event.kind else {
      Issue.record("not a snapshot: \(event)")
      throw FixtureError(description: "not a snapshot")
    }
    return features
  }

  // MARK: Real captures

  @Test("every line of every real watch case decodes to the event type it names")
  func realCasesDecode() throws {
    for name in Fixtures.realWatchCaseNames {
      let fixture = try Fixtures.realWatch(name)
      for line in Fixtures.lines(of: fixture) where name != "help" {
        let event = try #require(WatchEvent.decode(line: line), "\(name)")
        #expect(typeName(event) == (try rawType(line)), "\(name)")
        #expect(event.seq >= 1)
      }
    }
    #expect(Fixtures.lines(of: try Fixtures.realWatch("usage-dotdot")).isEmpty)
  }

  @Test("the snapshot keeps each feature's state")
  func snapshotStates() throws {
    let cases: [(String, String, FeatureState)] = [
      ("snapshot-implemented", "implemented", .stateReported(.implemented)),
      ("snapshot-feature-unknown", "feature-unknown", .featureUnknown),
      ("snapshot-option-like-id", "--help", .featureUnknown),
      ("snapshot-state-invalid", "state-invalid", .stateInvalid),
    ]
    for (name, id, expected) in cases {
      let events = try decodeAll(try Fixtures.realWatch(name))
      #expect(events.count == 1)
      #expect(try snapshotFeatures(events[0]) == [id: expected], "\(name)")
    }
  }

  @Test("whitespace-id is a watch_stopped internal_error with ai-dev's detail verbatim")
  func whitespaceID() throws {
    let events = try decodeAll(try Fixtures.realWatch("whitespace-id"))
    guard case .watchStopped(let reason, let detail, let remedy) = events.first?.kind else {
      Issue.record("expected watch_stopped")
      return
    }
    #expect(reason == .internalError)
    #expect(detail?.hasPrefix("workflow state report cannot be rendered") == true)
    #expect(remedy == nil)
  }

  // MARK: Line acceptance, contract rules 1–5

  private let heartbeat =
    #"{"schema_version":"ai-dev.watch/v1","seq":1,"type":"heartbeat","time":"t","project":"/p","data":{}}"#

  @Test("a valid heartbeat is accepted")
  func validHeartbeat() {
    #expect(WatchEvent.decode(line: data(heartbeat)) == WatchEvent(seq: 1, kind: .heartbeat))
  }

  @Test(
    "a line that breaks exactly one acceptance rule is rejected",
    arguments: [
      #"[1,2]"#,
      #""text""#,
      #"{"seq":1,"type":"heartbeat","data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v2","seq":1,"type":"heartbeat","data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":0,"type":"heartbeat","data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":-1,"type":"heartbeat","data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":1.5,"type":"heartbeat","data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":"1","type":"heartbeat","data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v1","type":"heartbeat","data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":1,"type":5,"data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":1,"type":"heartbeat","data":[]}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":1,"type":"heartbeat","data":"x"}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":1,"type":"heartbeat"}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":1,"type":"snapshot","data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"workflow_state_changed","data":{"feature":"a"}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"feature_added","data":{"state":{"feature_id":"a","outcome":"feature_unknown"}}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"feature_removed","data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"watch_stopped","data":{}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"watch_stopped","data":{"reason":"signal","detail":3}}"#,
    ])
  func rejected(line: String) {
    #expect(WatchEvent.decode(line: data(line)) == nil)
  }

  @Test("the synthetic not-json and other-schema lines are rejected")
  func syntheticRejected() throws {
    let notJSON = Fixtures.lines(of: try Fixtures.syntheticWatch("not-json"))
    #expect(WatchEvent.decode(line: notJSON[0]) != nil)
    #expect(WatchEvent.decode(line: notJSON[1]) == nil)
    let otherSchema = Fixtures.lines(of: try Fixtures.syntheticWatch("other-schema"))
    #expect(WatchEvent.decode(line: otherSchema[0]) == nil)
  }

  @Test("unknown members anywhere and unknown types are accepted")
  func unknownAccepted() throws {
    let events = try decodeAll(try Fixtures.syntheticWatch("unknown-event-and-members"))
    #expect(try snapshotFeatures(events[0]) == ["implemented": .stateReported(.implemented)])
    #expect(events[1] == WatchEvent(seq: 2, kind: .other(type: "future_event")))
    #expect(
      events[2]
        == WatchEvent(
          seq: 3,
          kind: .workflowStateChanged(feature: "implemented", state: .stateReported(.approved))
        ))
  }

  // MARK: watch_stopped

  @Test(
    "watch_stopped decodes each reason; any other reason is kept as other",
    arguments: [
      ("signal", StopReason.signal), ("project_gone", .projectGone),
      ("watch_unavailable", .watchUnavailable), ("internal_error", .internalError),
      ("something_new", .other("something_new")),
    ])
  func stopReasons(raw: String, expected: StopReason) {
    let line =
      #"{"schema_version":"ai-dev.watch/v1","seq":3,"type":"watch_stopped","data":{"reason":"\#(raw)"}}"#
    #expect(
      WatchEvent.decode(line: data(line))
        == WatchEvent(seq: 3, kind: .watchStopped(reason: expected, detail: nil, remedy: nil)))
  }

  @Test("detail and remedy are kept verbatim")
  func detailRemedy() throws {
    let events = try decodeAll(try Fixtures.syntheticWatch("watch-unavailable"))
    #expect(
      events
        == [
          WatchEvent(
            seq: 1,
            kind: .watchStopped(
              reason: .watchUnavailable,
              detail: "inotify watch limit reached (fs.inotify.max_user_watches)",
              remedy: "sudo sysctl fs.inotify.max_user_watches=524288"))
        ])
  }

  // MARK: State objects

  @Test("a state object whose feature_id differs from its feature member rejects the line")
  func mismatchedState() {
    let change =
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"workflow_state_changed","data":{"feature":"a","state":{"feature_id":"b","state":"draft","terminal":false,"outcome":"state_reported"}}}"#
    #expect(WatchEvent.decode(line: data(change)) == nil)
    let snapshot =
      #"{"schema_version":"ai-dev.watch/v1","seq":1,"type":"snapshot","data":{"features":[{"feature":"a","state":{"feature_id":"b","outcome":"feature_unknown"}}]}}"#
    #expect(WatchEvent.decode(line: data(snapshot)) == nil)
  }

  @Test("a non-canonical state rejects the line")
  func nonCanonicalState() {
    let change =
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"feature_added","data":{"feature":"a","state":{"feature_id":"a","state":"not-a-state","terminal":false,"outcome":"state_reported"}}}"#
    #expect(WatchEvent.decode(line: data(change)) == nil)
  }

  @Test("human_gate is never read: with or without it, the change decodes the same")
  func humanGateIgnored() throws {
    let live = try decodeAll(try Fixtures.realWatch("approval-live"))
    let withoutGate = try decodeAll(try Fixtures.syntheticWatch("approval-without-gate"))
    let expected = WatchEvent.Kind.workflowStateChanged(
      feature: "implemented", state: .stateReported(.approved))
    #expect(live.first { typeName($0) == "workflow_state_changed" }?.kind == expected)
    #expect(withoutGate[1].kind == expected)
  }

  @Test("feature_removed and feature_added decode their members")
  func addedRemoved() throws {
    let removed = try decodeAll(try Fixtures.syntheticWatch("feature-removed"))
    #expect(removed[1] == WatchEvent(seq: 2, kind: .featureRemoved(feature: "implemented")))
    let other = try decodeAll(try Fixtures.syntheticWatch("other-feature"))
    #expect(
      other[1]
        == WatchEvent(
          seq: 2, kind: .workflowStateChanged(feature: "planned", state: .stateReported(.tasked))))
    #expect(
      other[2]
        == WatchEvent(
          seq: 3, kind: .featureAdded(feature: "new-feature", state: .stateReported(.draft))))
    let resync = try decodeAll(try Fixtures.syntheticWatch("resync"))
    #expect(resync[1] == WatchEvent(seq: 2, kind: .resyncRequired))
  }
}

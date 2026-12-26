import Foundation
import Testing

@testable import NEOCore

/// Spec 002 research W2 and contracts/ai-dev-watch-consumption.md (*Line acceptance*), and spec 006
/// contracts/ai-dev-project-consumption.md, against the real `watch` captures of ai-dev v0.5.2 and
/// v0.7.0 and the synthetic cases.
struct WatchEventTests {
  private func data(_ text: String) -> Data { Data(text.utf8) }

  /// The contract's type name of a decoded event.
  private func typeName(_ event: WatchEvent) -> String {
    switch event.kind {
    case .snapshot: "snapshot"
    case .workflowStateChanged: "workflow_state_changed"
    case .featureAdded: "feature_added"
    case .featureRemoved: "feature_removed"
    case .nextStepChanged: "next_step_changed"
    case .artifactsChanged: "artifacts_changed"
    case .agentsConfigChanged: "agents_config_changed"
    case .environmentChanged: "environment_changed"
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

  private func project(_ event: WatchEvent) throws -> ProjectSnapshot {
    guard case .snapshot(let project) = event.kind else {
      throw FixtureError(description: "not a snapshot: \(event)")
    }
    return project
  }

  private func snapshotFeatures(_ event: WatchEvent) throws -> [String: FeatureState] {
    Dictionary(uniqueKeysWithValues: try project(event).features.map { ($0.id, $0.state) })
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
    for name in try Fixtures.caseNames(Fixtures.realV070, "watch") where name != "help" {
      for line in Fixtures.lines(of: try Fixtures.realWatchV070(name)) {
        let event = try #require(WatchEvent.decode(line: line), "\(name)")
        #expect(typeName(event) == (try rawType(line)), "\(name)")
      }
    }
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
          kind: .workflowStateChanged(
            feature: "implemented", state: .stateReported(.approved), humanGate: nil)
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

  @Test("human_gate decodes: approval (real), absent or null (none), abandonment (spec 004 T028)")
  func humanGate() throws {
    let live = try decodeAll(try Fixtures.realWatch("approval-live"))
    #expect(
      live.first { typeName($0) == "workflow_state_changed" }?.kind
        == .workflowStateChanged(
          feature: "implemented", state: .stateReported(.approved), humanGate: .approval))
    let withoutGate = try decodeAll(try Fixtures.syntheticWatch("approval-without-gate"))
    #expect(
      withoutGate[1].kind
        == .workflowStateChanged(
          feature: "implemented", state: .stateReported(.approved), humanGate: nil))
    let abandonment = try decodeAll(try Fixtures.syntheticWatch("approval-abandonment"))
    #expect(
      abandonment[1].kind
        == .workflowStateChanged(
          feature: "implemented", state: .stateReported(.abandoned), humanGate: .abandonment))
  }

  private static let changePrefix =
    #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"workflow_state_changed","data":{"feature":"a","state":{"feature_id":"a","state":"approved","terminal":true,"outcome":"state_reported"}"#

  @Test(
    "human_gate null, absent, approval, abandonment and an unknown decision",
    arguments: [
      ("", nil), (#","human_gate":null"#, nil),
      (#","human_gate":{"decision":"approval","approver":"x"}"#, HumanGateDecision.approval),
      (#","human_gate":{"decision":"abandonment"}"#, .abandonment),
      (#","human_gate":{"decision":"future"}"#, .other("future")),
    ])
  func humanGateValues(member: String, expected: HumanGateDecision?) {
    #expect(
      WatchEvent.decode(line: data(Self.changePrefix + member + "}}"))?.kind
        == .workflowStateChanged(
          feature: "a", state: .stateReported(.approved), humanGate: expected))
  }

  @Test(
    "a human_gate that is not null nor an object with a string decision rejects the line",
    arguments: [
      #","human_gate":{}"#, #","human_gate":{"decision":1}"#, #","human_gate":"approval""#,
      #","human_gate":[]"#,
    ])
  func malformedHumanGate(member: String) {
    #expect(WatchEvent.decode(line: data(Self.changePrefix + member + "}}")) == nil)
  }

  @Test("feature_removed and feature_added decode their members")
  func addedRemoved() throws {
    let removed = try decodeAll(try Fixtures.syntheticWatch("feature-removed"))
    #expect(removed[1] == WatchEvent(seq: 2, kind: .featureRemoved(feature: "implemented")))
    let other = try decodeAll(try Fixtures.syntheticWatch("other-feature"))
    #expect(
      other[1]
        == WatchEvent(
          seq: 2,
          kind: .workflowStateChanged(
            feature: "planned", state: .stateReported(.tasked), humanGate: nil)))
    guard case .featureAdded(let feature) = other[2].kind else {
      Issue.record("expected feature_added")
      return
    }
    #expect(feature.id == "new-feature")
    #expect(feature.state == .stateReported(.draft))
    #expect(feature.next.featureID == "new-feature")
    let resync = try decodeAll(try Fixtures.syntheticWatch("resync"))
    #expect(resync[1] == WatchEvent(seq: 2, kind: .resyncRequired))
  }

  // MARK: spec 004: next and environment (research E5)

  /// One line of a fixture as a JSON object, to break one member at a time.
  private func object(_ line: Data) throws -> [String: Any] {
    try #require(try JSONSerialization.jsonObject(with: line) as? [String: Any])
  }

  private func line(_ object: [String: Any]) throws -> Data {
    try JSONSerialization.data(withJSONObject: object)
  }

  @Test("the snapshot keeps each feature's next step and the environment (v0.5.2 and v0.7.0)")
  func snapshotNextAndEnvironment() throws {
    for fixture in [
      try Fixtures.realWatch("snapshot-implemented"),
      try Fixtures.load(Fixtures.realV070.appending(path: "watch/snapshot-implemented")),
    ] {
      let events = try decodeAll(fixture)
      let project = try project(events[0])
      #expect(
        project.feature("implemented")?.next
          == NextStepReport(
            featureID: "implemented",
            outcome: .stepRecommended(state: .implemented, activity: "review")))
      #expect(project.environment.ready == false)
      #expect(project.environment.firstCountingFailure?.id == "git-repository")
    }
    let unknown = try decodeAll(try Fixtures.realWatch("snapshot-feature-unknown"))
    #expect(try project(unknown[0]).feature("feature-unknown")?.next.outcome == .featureUnknown)
  }

  @Test("next_step_changed decodes its feature and next step")
  func nextStepChanged() throws {
    let events = try decodeAll(try Fixtures.syntheticWatch("next-step-changed"))
    #expect(events.count == 4)
    #expect(
      events[3]
        == WatchEvent(
          seq: 4,
          kind: .nextStepChanged(
            feature: "planned",
            next: NextStepReport(
              featureID: "planned", outcome: .stepRecommended(state: .planned, activity: "tasks"))))
    )
    let live = try decodeAll(
      try Fixtures.load(Fixtures.realV070.appending(path: "watch/approval-live")))
    #expect(
      live.contains {
        $0.kind
          == .nextStepChanged(
            feature: "implemented",
            next: NextStepReport(
              featureID: "implemented", outcome: .workflowTerminal(state: .approved)))
      })
  }

  @Test("every line of the new synthetic watch cases decodes, except next-malformed")
  func newSyntheticCases() throws {
    for name in ["next-step-changed", "environment-changed", "approval-abandonment"] {
      for line in Fixtures.lines(of: try Fixtures.syntheticWatch(name)) {
        #expect(WatchEvent.decode(line: line) != nil, "\(name)")
      }
    }
    let malformed = Fixtures.lines(of: try Fixtures.syntheticWatch("next-malformed"))
    #expect(WatchEvent.decode(line: malformed[0]) == nil)
  }

  @Test(
    "a malformed next or environment rejects the line",
    arguments: [
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"next_step_changed","data":{"feature":"a","next":{"feature_id":"b","outcome":"feature_unknown"}}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"next_step_changed","data":{"feature":"a","next":{"feature_id":"a","outcome":"future"}}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"next_step_changed","data":{"feature":"a"}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"next_step_changed","data":{"next":{"feature_id":"a","outcome":"feature_unknown"}}}"#,
    ])
  func malformedNextOrEnvironment(text: String) {
    #expect(WatchEvent.decode(line: data(text)) == nil)
  }

  // MARK: spec 004 US3: environment_changed

  @Test("environment_changed decodes to the full environment that replaces the session's")
  func environmentChanged() throws {
    let lines = Fixtures.lines(of: try Fixtures.syntheticWatch("environment-changed"))
    let failing = try #require(WatchEvent.decode(line: lines[1]))
    guard case .environmentChanged(let environment) = failing.kind else {
      Issue.record("not environmentChanged: \(failing.kind)")
      return
    }
    #expect(failing.seq == 2)
    #expect(environment.ready == false)
    #expect(environment.firstCountingFailure?.id == "git-tool")
    #expect(environment.firstCountingFailure?.name == "Git")
    let restored = try #require(WatchEvent.decode(line: lines[2]))
    guard case .environmentChanged(let after) = restored.kind else {
      Issue.record("not environmentChanged: \(restored.kind)")
      return
    }
    #expect(after.firstCountingFailure == nil)
  }

  @Test(
    "an environment_changed without a valid environment rejects the line",
    arguments: [
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"environment_changed","data":{"checks":[]}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"environment_changed","data":{"checks":[],"environment":"x"}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"environment_changed","data":{"checks":[],"environment":{"overall":"ready","checks":[]}}}"#,
      #"{"schema_version":"ai-dev.watch/v1","seq":2,"type":"environment_changed","data":{"checks":[],"environment":{"overall":"ready","checks":[{"id":"git-tool","name":"Git","area":"Environment","explanation":"x","remediation":"x","status":"fail"}]}}}"#,
    ])
  func malformedEnvironmentChanged(text: String) {
    #expect(WatchEvent.decode(line: data(text)) == nil)
  }

  // MARK: spec 006: the whole project

  @Test("the real project snapshot keeps every feature in ai-dev's order, with its parts")
  func projectSnapshot() throws {
    let project = try project(try decodeAll(try Fixtures.realWatchV070("project-snapshot"))[0])
    #expect(
      project.features.map(\.id) == [
        "abandoned", "approved", "artifacts-inconsistent", "draft", "implemented", "planned",
        "specified", "state-invalid", "tasked",
      ])
    #expect(project.feature("state-invalid")?.isUnreadable == true)
    #expect(project.features.filter(\.isUnreadable).count == 1)
    #expect(
      project.feature("planned")?.artifacts == [
        ArtifactStatus(name: "spec.md", status: "present"),
        ArtifactStatus(name: "plan.md", status: "present"),
        ArtifactStatus(name: "tasks.md", status: "absent"),
      ])
    #expect(project.setup.outcome == .notConfigured)
    #expect(project.setup.roles.count == Role.allCases.count)
    #expect(project.feature("missing") == nil)
  }

  @Test("an empty folder is a project without features")
  func emptyProject() throws {
    let project = try project(try decodeAll(try Fixtures.realWatchV070("project-empty"))[0])
    #expect(project.features.isEmpty)
    #expect(!project.environment.checks.isEmpty)
  }

  @Test("a decomposed é before f stays where ai-dev put it, and is found however it is typed")
  func byteOrder() throws {
    let project = try project(try decodeAll(try Fixtures.syntheticWatch("project-several"))[0])
    #expect(project.features.count == 11)
    #expect(project.features.suffix(2).map(\.id) == ["e\u{301}tape", "fin"])
    let typed = try #require(project.feature("\u{E9}tape"))
    #expect(typed.id.utf8.elementsEqual("e\u{301}tape".utf8))
  }

  @Test("two ids that differ only in how an accent is written are two features")
  func canonicallyEqualIDs() {
    let both = [Sample.feature("e\u{301}", .draft), Sample.feature("\u{E9}", .planned)]
    let project = ProjectSnapshot(
      features: both, setup: Sample.setup, environment: Sample.healthy)
    #expect(project?.features.count == 2)
    #expect(project?.feature("\u{E9}")?.state == .stateReported(.planned))
    #expect(project?.feature("e\u{301}")?.state == .stateReported(.draft))
    #expect(
      ProjectSnapshot(
        features: [both[0], both[0]], setup: Sample.setup, environment: Sample.healthy) == nil)
  }

  @Test("hostile text decodes verbatim")
  func hostileText() throws {
    let fixture = try Fixtures.syntheticWatch("project-hostile-text")
    let project = try project(try decodeAll(fixture)[0])
    let raw = try object(Fixtures.lines(of: fixture)[0])
    let features = try #require((raw["data"] as? [String: Any])?["features"] as? [[String: Any]])
    #expect(project.features.map(\.id) == features.map { $0["feature"] as? String })
    #expect(project.features[0].id.contains("\u{202E}<b>**x**</b>"))
    #expect(project.setup.warnings.first?.contains("\u{07}") == true)
    #expect(project.environment.firstCountingFailure?.name.contains("$(id)") == true)
  }

  @Test("every event of project-events decodes to its type, with the agents and artifacts")
  func projectEvents() throws {
    let fixture = try Fixtures.syntheticWatch("project-events")
    let events = try decodeAll(fixture)
    #expect(events.count == 12)
    for (event, line) in zip(events, Fixtures.lines(of: fixture)) {
      #expect(typeName(event) == (try rawType(line)))
    }
    guard case .agentsConfigChanged(let setup) = events[1].kind else {
      Issue.record("expected agents_config_changed")
      return
    }
    #expect(setup.agents.first?.availability == .unavailable)
    guard case .artifactsChanged("b-specified", let artifacts) = events[5].kind else {
      Issue.record("expected artifacts_changed")
      return
    }
    #expect(artifacts.map(\.status) == ["present", "present", "present"])
  }

  /// One change to a good line that breaks one rule; the path leads to the member, nil removes it.
  struct Break: Sendable, CustomTestStringConvertible {
    var testDescription: String
    var json: String?
    init(_ path: String, _ json: String?) {
      testDescription = path
      self.json = json
    }
  }

  /// `value` with the member at `path` (keys and array positions) replaced or removed.
  private func replacing(_ value: Any, _ path: ArraySlice<Substring>, _ new: Any?) throws -> Any {
    let key = try #require(path.first)
    let rest = path.dropFirst()
    if var array = value as? [Any] {
      let index = try #require(Int(key))
      array[index] = try rest.isEmpty ? #require(new) : replacing(array[index], rest, new)
      return array
    }
    var object = try #require(value as? [String: Any])
    try #require(object[String(key)] != nil, "\(key)")
    object[String(key)] = try rest.isEmpty ? new : replacing(object[String(key)]!, rest, new)
    return object
  }

  private func broken(_ line: Data, _ change: Break) throws -> Data {
    let new = try change.json.map {
      try JSONSerialization.jsonObject(with: data($0), options: [.fragmentsAllowed])
    }
    let path = change.testDescription.split(separator: ".")
    return try JSONSerialization.data(
      withJSONObject: try replacing(try object(line), path[...], new))
  }

  @Test(
    "a snapshot that breaks exactly one rule is rejected",
    arguments: [
      Break("data.features", nil), Break("data.features", "{}"), Break("data.features.0", "1"),
      Break("data.features.0.feature", nil), Break("data.features.0.feature", "1"),
      Break("data.features.0.feature", #""other""#),
      Break("data.features.0.state", nil), Break("data.features.0.state.state", #""future""#),
      Break("data.features.0.next", nil), Break("data.features.0.next.outcome", #""future""#),
      Break("data.features.0.artifacts", nil), Break("data.features.0.artifacts", "{}"),
      Break("data.features.0.artifacts.0", #""spec.md""#),
      Break("data.features.0.artifacts.0.name", nil),
      Break("data.features.0.artifacts.0.status", "true"),
      Break("data.setup", nil), Break("data.setup", "[]"), Break("data.setup.roles", nil),
      Break("data.setup.schema_version", #""ai-dev.setup/v2""#),
      Break("data.setup.outcome", #""future""#),
      Break("data.setup.outcome", #""configuration_invalid""#),
      Break("data.setup.agents.0.availability", #""maybe""#),
      Break("data.environment", nil), Break("data.environment.overall", #""ready""#),
      Break("data.environment.checks", "[]"),
    ])
  func brokenSnapshot(change: Break) throws {
    let line = Fixtures.lines(of: try Fixtures.realWatchV070("project-snapshot"))[0]
    #expect(WatchEvent.decode(line: line) != nil)
    #expect(WatchEvent.decode(line: try broken(line, change)) == nil)
  }

  @Test(
    "a broken artifacts_changed or agents_config_changed is rejected",
    arguments: [
      (1, Break("data.setup", nil)), (1, Break("data.setup.agents", nil)),
      (5, Break("data.feature", nil)), (5, Break("data.artifacts", nil)),
      (5, Break("data.artifacts.0.name", "1")),
    ])
  func brokenEvents(index: Int, change: Break) throws {
    let line = Fixtures.lines(of: try Fixtures.syntheticWatch("project-events"))[index]
    #expect(WatchEvent.decode(line: line) != nil)
    #expect(WatchEvent.decode(line: try broken(line, change)) == nil)
  }

  @Test("an invalid configuration is a valid setup, though setup show exits 1 for it")
  func invalidConfiguration() throws {
    let fixture = try Fixtures.load(
      Fixtures.realV070.appending(path: "setup-show/configuration-invalid"))
    #expect(fixture.exitCode == 1)
    let setup = SetupReport.validated(setupObject: fixture.standardOutput)
    #expect(setup?.outcome == .configurationInvalid)
    #expect(setup?.reasons.isEmpty == false)
  }

  // MARK: spec 006: --once

  @Test("--once: exit 0 with one snapshot is the project")
  func onceProject() throws {
    for fixture in [
      try Fixtures.realWatchV070("project-snapshot"), try Fixtures.realWatchV070("project-empty"),
      try Fixtures.syntheticWatch("project-several"),
      try Fixtures.syntheticWatch("project-hostile-text"),
    ] {
      let expected = try project(try decodeAll(fixture)[0])
      #expect(
        ObservationResult.interpretOnce(
          exitCode: fixture.exitCode, standardOutput: fixture.standardOutput) == .project(expected),
        "\(fixture.name)")
    }
  }

  @Test("--once: exit 1 with watch_stopped is an unreadable project, with ai-dev's detail")
  func onceStopped() throws {
    let fixture = try Fixtures.syntheticWatch("project-once-stopped")
    #expect(
      ObservationResult.interpretOnce(
        exitCode: fixture.exitCode, standardOutput: fixture.standardOutput)
        == .projectUnreadable(detail: "cannot read specs: permission denied"))
    let bare = #"""
      {"schema_version":"ai-dev.watch/v1","seq":1,"type":"watch_stopped","data":{"reason":"internal_error"}}
      """#
    #expect(
      ObservationResult.interpretOnce(exitCode: 1, standardOutput: data(bare + "\n"))
        == .projectUnreadable(detail: nil))
  }

  @Test("--once: exit 2 is ai-dev's failure, and anything else is unreadable")
  func onceFailures() throws {
    let snapshot = try Fixtures.realWatchV070("project-snapshot").standardOutput
    let stopped = try Fixtures.syntheticWatch("project-once-stopped").standardOutput
    let second = data(
      String(decoding: snapshot, as: UTF8.self).replacing(#""seq":1,"#, with: #""seq":2,"#))
    #expect(second != snapshot)
    func once(_ exitCode: Int32, _ output: Data) -> ObservationResult {
      ObservationResult.interpretOnce(exitCode: exitCode, standardOutput: output)
    }
    #expect(once(2, snapshot) == .projectFailed(.exit2))
    #expect(once(2, Data()) == .projectFailed(.exit2))
    let unreadable: [(Int32, Data)] = [
      (0, Data()), (0, data("\n")), (0, data("text\n")), (0, stopped), (1, snapshot), (1, Data()),
      (3, snapshot), (-1, stopped), (0, snapshot + snapshot), (0, snapshot + data("\n")),
      (0, second), (0, data(heartbeat + "\n")),
    ]
    for (index, (exitCode, output)) in unreadable.enumerated() {
      #expect(once(exitCode, output) == .projectFailed(.unreadable), "\(index)")
    }
    for name in ["project-malformed-setup", "project-malformed-feature", "project-repeated-id"] {
      let fixture = try Fixtures.syntheticWatch(name)
      #expect(
        once(fixture.exitCode, fixture.standardOutput) == .projectFailed(.unreadable), "\(name)")
    }
  }
}

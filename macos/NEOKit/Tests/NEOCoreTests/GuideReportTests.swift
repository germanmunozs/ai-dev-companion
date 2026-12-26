import Foundation
import Testing

@testable import NEOCore

/// spec 005 contracts/adapter-consumption.md (*workflow guide*), research F2 and F8, against the real
/// ai-dev v0.7.0 fixtures and the synthetic cases.
struct GuideReportTests {
  /// What one case must decode to. Templates and statement are compared separately, verbatim.
  private enum Expected {
    case step(WorkflowState, String, Role, agent: String?, GuideAvailability, ConfigurationSource)
    case terminal(WorkflowState)
    case inconsistent(WorkflowState, [String])
    case featureUnknown
    case stateInvalid
    case failed(ReadFailure)
  }

  private static let real: [String: Expected] = [
    "draft": .step(
      .draft, "specify", .specification, agent: "claude-code", .available, .builtIn),
    "specified": .step(.specified, "plan", .planning, agent: "claude-code", .available, .builtIn),
    "planned": .step(.planned, "tasks", .planning, agent: "claude-code", .available, .builtIn),
    "tasked": .step(
      .tasked, "implement", .implementation, agent: "codex-cli", .available, .builtIn),
    "implemented": .step(
      .implemented, "review", .review, agent: "claude-code", .available, .builtIn),
    "approved": .terminal(.approved),
    "abandoned": .terminal(.abandoned),
    "artifacts-inconsistent": .inconsistent(.planned, ["plan.md"]),
    "feature-unknown": .featureUnknown,
    "state-invalid": .stateInvalid,
    "agent-unavailable": .step(
      .tasked, "implement", .implementation, agent: "factory-droid", .unavailable, .project),
    "configuration-invalid": .step(
      .tasked, "implement", .implementation, agent: nil, .configurationInvalid, .project),
    "usage-whitespace-id": .failed(.exit2),
  ]

  private static let synthetic: [String: Expected] = [
    "unknown-schema-version": .failed(.unreadable),
    "unknown-outcome": .failed(.unreadable),
    "outcome-exit-mismatch": .failed(.unreadable),
    "missing-statement": .failed(.unreadable),
    "extra-member": .step(
      .planned, "tasks", .planning, agent: "claude-code", .available, .builtIn),
    // Hostile text decodes verbatim; only showing it makes it plain (spec 006).
    "hostile-text": .step(
      .planned,
      "tasks \u{202E}<b>**x**</b> [a](https://example.invalid)\n\u{07}\u{2028}%@ $(id)",
      .planning, agent: "claude-code", .available, .builtIn),
  ]

  private func load(_ name: String) throws -> FixtureCase {
    try Fixtures.load(Fixtures.realV070.appending(path: "workflow-guide/\(name)"))
  }

  /// Decodes a case for the feature id it requested: its last argument.
  private func interpret(_ fixture: FixtureCase) throws -> ReadResult<GuideReport> {
    GuideReport.interpret(
      exitCode: fixture.exitCode, standardOutput: fixture.standardOutput,
      requestedID: try #require(fixture.argv.last))
  }

  private func check(_ fixture: FixtureCase, _ expected: Expected) throws {
    let result = try interpret(fixture)
    if case .failed(let failure) = expected {
      #expect(result == .failed(failure), "\(fixture.name)")
      return
    }
    guard case .report(let report) = result else {
      Issue.record("\(fixture.name): expected a report, got \(result)")
      return
    }
    var want = GuideReport(
      featureID: try #require(fixture.argv.last), outcome: .stateInvalid,
      templates: report.templates, statement: report.statement)
    switch expected {
    case .step(let state, let activity, let role, let agent, let availability, let source):
      want.outcome = .stepRecommended
      want.state = state
      want.activity = activity
      want.role = role
      want.agentID = agent
      want.availability = availability
      want.source = source
    case .terminal(let state):
      want.outcome = .workflowTerminal
      want.state = state
    case .inconsistent(let state, let missing):
      want.outcome = .artifactsInconsistent
      want.state = state
      want.missingArtifacts = missing
    case .featureUnknown: want.outcome = .featureUnknown
    case .stateInvalid: want.outcome = .stateInvalid
    case .failed: break
    }
    #expect(report == want, "\(fixture.name)")

    // Verbatim (FR-007): every template text and the statement equal the JSON strings.
    let object = try #require(
      try JSONSerialization.jsonObject(with: fixture.standardOutput) as? [String: Any])
    #expect(report.statement == object["statement"] as? String)
    let templates = try #require(object["templates"] as? [[String: Any]])
    #expect(report.templates.count == templates.count)
    for (decoded, raw) in zip(report.templates, templates) {
      #expect(decoded.kind == raw["kind"] as? String)
      #expect(decoded.label == raw["label"] as? String)
      #expect(decoded.command == raw["command"] as? String)
      #expect(decoded.humanSlots == raw["human_slots"] as? [String])
      #expect(decoded.optionalFlags == raw["optional_flags"] as? [String] ?? [])
    }
  }

  @Test("every real case decodes as the contract says, and none is left out")
  func realCases() throws {
    let names = try Fixtures.caseNames(Fixtures.realV070, "workflow-guide")
    #expect(names == Self.real.keys.sorted())
    for name in names {
      try check(try load(name), try #require(Self.real[name]))
    }
  }

  @Test("every synthetic case decodes as the contract says, and none is left out")
  func syntheticCases() throws {
    let names = try Fixtures.caseNames(Fixtures.synthetic, "workflow-guide")
    #expect(names == Self.synthetic.keys.sorted())
    for name in names {
      try check(
        try Fixtures.synthetic("workflow-guide/\(name)"), try #require(Self.synthetic[name]))
    }
  }

  @Test("templates are text: slots stay verbatim, and an unavailable agent has no run template")
  func templates() throws {
    guard case .report(let draft) = try interpret(try load("draft")),
      case .report(let unavailable) = try interpret(try load("agent-unavailable"))
    else {
      Issue.record("expected two reports")
      return
    }
    let run = try #require(draft.templates.first { $0.kind == "run" })
    #expect(run.command.hasSuffix("claude-code )instruction("))
    #expect(run.humanSlots == ["instruction"])
    #expect(run.optionalFlags.isEmpty)
    #expect(draft.templates.last?.optionalFlags == ["--reason"])
    #expect(!unavailable.templates.contains { $0.kind == "run" })
  }

  /// Expects `.unreadable` after one change to the real case `name`.
  private func expectUnreadable(
    _ name: String, _ rule: String, _ change: (inout [String: Any]) -> Void
  ) throws {
    let result = try interpret(try Fixtures.mutated(try load(name), change))
    #expect(result == .failed(.unreadable), "\(name): \(rule)")
  }

  @Test("a member the contract marks absent is unreadable, even as null")
  func absentMembers() throws {
    for name in ["approved", "artifacts-inconsistent", "feature-unknown", "state-invalid"] {
      for (key, value) in [
        ("activity", "plan"), ("role", "planning"), ("agent", "claude-code"),
        ("agent_availability", "available"), ("source", "built_in"),
      ] {
        try expectUnreadable(name, "\(key) present") { $0[key] = value }
      }
      try expectUnreadable(name, "source null") { $0["source"] = NSNull() }
    }
    for name in ["feature-unknown", "state-invalid"] {
      try expectUnreadable(name, "current_state present") { $0["current_state"] = "draft" }
    }
    for name in ["planned", "approved", "feature-unknown"] {
      try expectUnreadable(name, "missing_artifacts present") {
        $0["missing_artifacts"] = ["plan.md"]
      }
    }
    try expectUnreadable("configuration-invalid", "agent present") { $0["agent"] = "claude-code" }
  }

  @Test("a missing or wrong-typed required member is unreadable")
  func requiredMembers() throws {
    for key in [
      "schema_version", "feature_id", "outcome", "current_state", "activity", "role", "agent",
      "agent_availability", "source", "templates", "statement",
    ] {
      try expectUnreadable("planned", "\(key) missing") { $0[key] = nil }
      try expectUnreadable("planned", "\(key) of another type") { $0[key] = 7 }
    }
    try expectUnreadable("approved", "no state") { $0["current_state"] = nil }
    for value: Any in [[String](), [1], "plan.md"] {
      try expectUnreadable("artifacts-inconsistent", "missing_artifacts \(value)") {
        $0["missing_artifacts"] = value
      }
    }
  }

  @Test("a value outside a closed set is unreadable")
  func closedSets() throws {
    for key in ["current_state", "role", "agent_availability", "source"] {
      try expectUnreadable("planned", "unknown \(key)") { $0[key] = "future" }
    }
    try expectUnreadable("approved", "a terminal outcome in a non-terminal state") {
      $0["current_state"] = "planned"
    }
  }

  @Test("a malformed template is unreadable")
  func malformedTemplates() throws {
    let template: [String: Any] = [
      "kind": "future-kind", "label": "l", "command": "c", "human_slots": [String](),
    ]
    let accepted = try interpret(
      try Fixtures.mutated(try load("planned")) { $0["templates"] = [template] })
    guard case .report(let report) = accepted else {
      Issue.record("an unknown template kind is only text: \(accepted)")
      return
    }
    #expect(report.templates.map(\.kind) == ["future-kind"])
    for key in template.keys {
      var broken = template
      broken[key] = nil
      try expectUnreadable("planned", "template without \(key)") { $0["templates"] = [broken] }
    }
    var broken = template
    broken["optional_flags"] = "--reason"
    try expectUnreadable("planned", "optional_flags not an array") { $0["templates"] = [broken] }
    try expectUnreadable("planned", "a template that is a string") { $0["templates"] = ["c"] }
  }

  @Test(
    "another feature id, a wrong exit code, and no JSON object are unreadable; exit 2 is .exit2")
  func envelope() throws {
    let planned = try load("planned")
    func read(_ code: Int32, _ output: Data, _ id: String = "planned") -> ReadResult<GuideReport> {
      GuideReport.interpret(exitCode: code, standardOutput: output, requestedID: id)
    }
    #expect(read(0, planned.standardOutput, "draft") == .failed(.unreadable))
    for code: Int32 in [1, 3, -1] {
      #expect(read(code, planned.standardOutput) == .failed(.unreadable))
    }
    #expect(read(2, planned.standardOutput) == .failed(.exit2))
    for output in [Data(), Data("[1]".utf8), planned.standardOutput + planned.standardOutput] {
      #expect(read(0, output) == .failed(.unreadable))
    }
  }
}

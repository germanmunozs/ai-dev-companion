import Foundation
import Testing

@testable import NEOCore

/// spec 005 contracts/adapter-consumption.md (*setup show*, *agents*, *agent select*), research F3 to
/// F5 and F8, against the real ai-dev v0.7.0 fixtures and the synthetic cases.
struct SetupReportTests {
  private func load(_ path: String) throws -> FixtureCase {
    try Fixtures.load(Fixtures.realV070.appending(path: path))
  }

  /// Every case of `command`, real then synthetic; fails when a case has no expectation or an
  /// expectation has no case (SC-001).
  private func cases<Expected>(
    _ command: String, real: [String: Expected], synthetic: [String: Expected]
  ) throws -> [(FixtureCase, Expected)] {
    var cases: [(FixtureCase, Expected)] = []
    for (root, table) in [(Fixtures.realV070, real), (Fixtures.synthetic, synthetic)] {
      let names = try Fixtures.caseNames(root, command)
      #expect(names == table.keys.sorted())
      for name in names {
        cases.append(
          (
            try Fixtures.load(root.appending(path: "\(command)/\(name)")),
            try #require(table[name])
          ))
      }
    }
    return cases
  }

  // MARK: setup show

  private func setup(_ fixture: FixtureCase) -> ReadResult<SetupReport> {
    SetupReport.interpret(exitCode: fixture.exitCode, standardOutput: fixture.standardOutput)
  }

  /// The eight agents of the v0.7.0 catalog, as captured.
  private static func agents(chosen: Set<String>) -> [SetupAgent] {
    [
      ("claude-code", "Claude Code", true), ("codex-cli", "OpenAI Codex CLI", true),
      ("factory-droid", "Factory Droid", false), ("gemini-cli", "Gemini CLI", true),
      ("kiro-cli", "Kiro CLI", false), ("mistral-vibe", "Mistral Vibe", false),
      ("opencode", "OpenCode", true), ("qwen-code", "Qwen Code", false),
    ].map { id, label, available in
      SetupAgent(
        id: id, label: label, availability: available ? .available : .unavailable,
        chosen: chosen.contains(id))
    }
  }

  private static func roles(implementation: String) -> [RoleAssignment] {
    [
      RoleAssignment(role: .specification, agentID: "claude-code"),
      RoleAssignment(role: .planning, agentID: "claude-code"),
      RoleAssignment(role: .implementation, agentID: implementation),
      RoleAssignment(role: .review, agentID: "claude-code"),
      RoleAssignment(role: .remediation, agentID: implementation),
    ]
  }

  @Test("every setup show case decodes as the contract says, and none is left out")
  func setupCases() throws {
    let real: [String: ReadResult<SetupReport>] = [
      "not-configured": .report(
        SetupReport(
          outcome: .notConfigured, source: .builtIn, agents: Self.agents(chosen: []),
          roles: Self.roles(implementation: "codex-cli"), warnings: [], reasons: [])),
      "configured": .report(
        SetupReport(
          outcome: .configured, source: .project,
          agents: Self.agents(chosen: ["claude-code", "codex-cli"]),
          roles: Self.roles(implementation: "codex-cli"), warnings: [], reasons: [])),
      "configured-warning": .report(
        SetupReport(
          outcome: .configured, source: .project,
          agents: Self.agents(chosen: ["claude-code", "factory-droid"]),
          roles: Self.roles(implementation: "factory-droid"),
          warnings: ["chosen_agent_unavailable:factory-droid"], reasons: [])),
      "configuration-invalid": .report(
        SetupReport(
          outcome: .configurationInvalid, source: nil, agents: Self.agents(chosen: []), roles: [],
          warnings: [],
          reasons: [
            SetupReason(code: "unknown_agent", value: "nope"),
            SetupReason(code: "missing_role", value: "specification"),
            SetupReason(code: "missing_role", value: "planning"),
            SetupReason(code: "missing_role", value: "implementation"),
            SetupReason(code: "missing_role", value: "review"),
            SetupReason(code: "missing_role", value: "remediation"),
          ])),
      "usage-extra-argument": .failed(.exit2),
    ]
    let synthetic: [String: ReadResult<SetupReport>] = [
      "unknown-schema-version": .failed(.unreadable),
      "wrong-command": .failed(.unreadable),
      "source-on-invalid": .failed(.unreadable),
    ]
    for (fixture, expected) in try cases("setup-show", real: real, synthetic: synthetic) {
      #expect(setup(fixture) == expected, "\(fixture.name)")
    }
  }

  private func expectUnreadableSetup(
    _ name: String, _ rule: String, _ change: (inout [String: Any]) -> Void
  ) throws {
    let fixture = try Fixtures.mutated(try load("setup-show/\(name)"), change)
    #expect(setup(fixture) == .failed(.unreadable), "\(name): \(rule)")
  }

  @Test("a reason without a value decodes; a malformed reason is unreadable")
  func reasons() throws {
    let invalid = try load("setup-show/configuration-invalid")
    let noValue = try Fixtures.mutated(invalid) { $0["reasons"] = [["code": "malformed_json"]] }
    guard case .report(let report) = setup(noValue) else {
      Issue.record("expected a report")
      return
    }
    #expect(report.reasons == [SetupReason(code: "malformed_json", value: nil)])
    for reasons: [Any] in [["unknown_agent"], [["value": "x"]], [["code": "c", "value": 1]]] {
      try expectUnreadableSetup("configuration-invalid", "reasons \(reasons)") {
        $0["reasons"] = reasons
      }
    }
  }

  @Test("a setup report that breaks a member rule is unreadable")
  func setupMembers() throws {
    for key in [
      "schema_version", "command", "outcome", "source", "agents", "roles", "warnings", "reasons",
    ] {
      try expectUnreadableSetup("configured", "\(key) missing") { $0[key] = nil }
      try expectUnreadableSetup("configured", "\(key) of another type") { $0[key] = 7 }
    }
    try expectUnreadableSetup("configured", "unknown outcome") { $0["outcome"] = "future" }
    try expectUnreadableSetup("configured", "source built_in") { $0["source"] = "built_in" }
    try expectUnreadableSetup("not-configured", "source project") { $0["source"] = "project" }
    try expectUnreadableSetup("configured", "warnings of another type") { $0["warnings"] = [1] }

    let agent: [String: Any] = [
      "id": "a", "label": "A", "availability": "available", "chosen": true,
    ]
    for key in agent.keys {
      var broken = agent
      broken[key] = nil
      try expectUnreadableSetup("configured", "agent without \(key)") { $0["agents"] = [broken] }
    }
    var broken = agent
    broken["chosen"] = 1
    try expectUnreadableSetup("configured", "chosen as a number") { $0["agents"] = [broken] }
    broken = agent
    broken["availability"] = "inconsistent"
    try expectUnreadableSetup("configured", "unknown availability") { $0["agents"] = [broken] }
  }

  @Test("roles are the five known ones, once each; none for an invalid configuration")
  func setupRoles() throws {
    let names = ["specification", "planning", "implementation", "review", "remediation"]
    func roles(_ names: [String]) -> [[String: Any]] {
      names.map { ["role": $0, "agent": "claude-code"] }
    }
    try expectUnreadableSetup("configured", "four roles") {
      $0["roles"] = roles(Array(names.dropLast()))
    }
    try expectUnreadableSetup("configured", "a repeated role") {
      $0["roles"] = roles(names.dropLast() + ["review"])
    }
    try expectUnreadableSetup("configured", "an unknown role") {
      $0["roles"] = roles(names.dropLast() + ["future"])
    }
    try expectUnreadableSetup("configured", "a role without agent") {
      $0["roles"] = names.map { ["role": $0] }
    }
    try expectUnreadableSetup("configuration-invalid", "roles not empty") {
      $0["roles"] = roles(names)
    }
  }

  @Test("a setup exit code that disagrees with the outcome is unreadable")
  func setupExit() throws {
    let configured = try load("setup-show/configured").standardOutput
    let invalid = try load("setup-show/configuration-invalid").standardOutput
    #expect(
      SetupReport.interpret(exitCode: 1, standardOutput: configured) == .failed(.unreadable))
    #expect(SetupReport.interpret(exitCode: 0, standardOutput: invalid) == .failed(.unreadable))
    #expect(SetupReport.interpret(exitCode: 0, standardOutput: Data()) == .failed(.unreadable))
  }

  // MARK: agents

  private func listing(_ fixture: FixtureCase) -> ReadResult<AgentListing> {
    AgentListing.interpret(exitCode: fixture.exitCode, standardOutput: fixture.standardOutput)
  }

  @Test("every agents case decodes as the contract says, and none is left out")
  func agentsCases() throws {
    let catalog = Self.agents(chosen: []).map {
      ListedAgent(id: $0.id, displayLabel: $0.label, availability: $0.availability)
    }
    let real: [String: ReadResult<AgentListing>] = [
      "listing": .report(AgentListing(agents: catalog)),
      "usage-extra-argument": .failed(.exit2),
    ]
    for (fixture, expected) in try cases(
      "agents", real: real, synthetic: ["unknown-availability": .failed(.unreadable)])
    {
      #expect(listing(fixture) == expected, "\(fixture.name)")
    }
  }

  @Test("an agent id NEO does not know is data; a malformed listing is unreadable")
  func agentsMembers() throws {
    let real = try load("agents/listing")
    let agent: [String: Any] = [
      "id": "future-agent", "display_label": " Future <b> ", "availability": "available",
    ]
    #expect(
      listing(try Fixtures.mutated(real) { $0["agents"] = [agent] })
        == .report(
          AgentListing(agents: [
            ListedAgent(
              id: "future-agent", displayLabel: " Future <b> ", availability: .available)
          ])))
    for key in agent.keys {
      var broken = agent
      broken[key] = nil
      #expect(
        listing(try Fixtures.mutated(real) { $0["agents"] = [broken] }) == .failed(.unreadable),
        "agent without \(key)")
    }
    #expect(listing(try Fixtures.mutated(real) { $0["agents"] = nil }) == .failed(.unreadable))
    #expect(
      AgentListing.interpret(exitCode: 1, standardOutput: real.standardOutput)
        == .failed(.unreadable))
  }

  // MARK: agent select

  private func select(_ fixture: FixtureCase) throws -> ReadResult<RoleSelection> {
    RoleSelection.interpret(
      exitCode: fixture.exitCode, standardOutput: fixture.standardOutput,
      suppliedRole: try #require(fixture.argv.last))
  }

  @Test("every agent select case decodes as the contract says, and none is left out")
  func selectCases() throws {
    let real: [String: ReadResult<RoleSelection>] = [
      "role-selected": .report(
        RoleSelection(
          suppliedRole: "specification", requestedRole: .specification, outcome: .roleSelected,
          agentID: "claude-code", source: .builtIn)),
      "agent-unavailable": .report(
        RoleSelection(
          suppliedRole: "implementation", requestedRole: .implementation,
          outcome: .agentUnavailable, agentID: "factory-droid", source: .project)),
      "configuration-invalid": .report(
        RoleSelection(
          suppliedRole: "planning", requestedRole: .planning, outcome: .configurationInvalid,
          agentID: nil, source: .project)),
      "role-unsupported": .report(
        RoleSelection(
          suppliedRole: "Implementation", requestedRole: nil, outcome: .roleUnsupported,
          agentID: nil, source: .builtIn)),
      "usage-whitespace-role": .failed(.exit2),
    ]
    let synthetic: [String: ReadResult<RoleSelection>] = [
      "selection-inconsistent": .report(
        RoleSelection(
          suppliedRole: "implementation", requestedRole: .implementation,
          outcome: .selectionInconsistent, agentID: "codex-cli", source: .builtIn)),
      "selected-with-mapped-id": .failed(.unreadable),
      "missing-source": .failed(.unreadable),
    ]
    for (fixture, expected) in try cases("agent-select", real: real, synthetic: synthetic) {
      #expect(try select(fixture) == expected, "\(fixture.name)")
    }
  }

  @Test("a selection that breaks a member rule is unreadable")
  func selectMembers() throws {
    func expectUnreadable(
      _ name: String, _ rule: String, _ change: (inout [String: Any]) -> Void
    ) throws {
      let fixture = try Fixtures.mutated(try load("agent-select/\(name)"), change)
      #expect(try select(fixture) == .failed(.unreadable), "\(name): \(rule)")
    }
    try expectUnreadable("role-selected", "another supplied role") {
      $0["supplied_role"] = "planning"
    }
    try expectUnreadable("role-selected", "a requested role other than the supplied one") {
      $0["requested_role"] = "planning"
    }
    try expectUnreadable("role-selected", "no agent") { $0["selected_agent_id"] = nil }
    try expectUnreadable("role-selected", "unknown outcome") { $0["outcome"] = "future" }
    try expectUnreadable("role-selected", "unknown source") { $0["source"] = "future" }
    try expectUnreadable("agent-unavailable", "no mapped agent") { $0["mapped_agent_id"] = nil }
    try expectUnreadable("agent-unavailable", "a selected agent") {
      $0["selected_agent_id"] = "codex-cli"
    }
    for name in ["configuration-invalid", "role-unsupported"] {
      for key in ["selected_agent_id", "mapped_agent_id"] {
        try expectUnreadable(name, "\(key) present") { $0[key] = "codex-cli" }
      }
    }
    try expectUnreadable("role-unsupported", "requested_role present") {
      $0["requested_role"] = "implementation"
    }
    var wrongExit = try load("agent-select/role-selected")
    wrongExit.exitCode = 1
    #expect(try select(wrongExit) == .failed(.unreadable))
  }
}

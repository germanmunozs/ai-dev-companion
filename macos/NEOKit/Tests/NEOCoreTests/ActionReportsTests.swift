import Foundation
import Testing

@testable import NEOCore

/// spec 005 contracts/adapter-consumption.md (*agent run*, *workflow approve|abandon*), research F6 to
/// F8, against the real ai-dev v0.7.0 fixtures and the synthetic cases.
struct ActionReportsTests {
  /// Every case of `command`, real then synthetic; fails when a case has no expectation or an
  /// expectation has no case (SC-001).
  private func cases<Expected>(
    _ command: String, real: [String: Expected], synthetic: [String: Expected]
  ) throws -> [(FixtureCase, Expected)] {
    var cases: [(FixtureCase, Expected)] = []
    for (root, table) in [(Fixtures.realV070, real), (Fixtures.synthetic, synthetic)] {
      guard root == Fixtures.realV070 || !table.isEmpty else { continue }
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

  private func load(_ path: String) throws -> FixtureCase {
    try Fixtures.load(Fixtures.realV070.appending(path: path))
  }

  // MARK: agent run

  /// The agent id a case requested: the argument after `agent run --format json`, "" without one.
  private func run(_ fixture: FixtureCase) -> ReadResult<AgentRunResult> {
    AgentRunResult.interpret(
      exitCode: fixture.exitCode, standardOutput: fixture.standardOutput,
      requestedAgentID: fixture.argv.dropFirst(4).first ?? "")
  }

  @Test("every agent run case decodes as the contract says, and none is left out")
  func runCases() throws {
    let real: [String: ReadResult<AgentRunResult>] = [
      "unsupported-agent": .report(
        AgentRunResult(
          agentID: "no-such-agent", outcome: .executionFailed,
          explanation: "unsupported agent: no-such-agent")),
      "unavailable-agent": .report(
        AgentRunResult(
          agentID: "factory-droid", outcome: .executionFailed,
          explanation: "agent unavailable: factory-droid not found on PATH")),
      "missing-instruction": .report(
        AgentRunResult(
          agentID: "claude-code", outcome: .executionFailed, explanation: "instruction required")),
      "usage-no-agent": .failed(.exit2),
    ]
    let synthetic: [String: ReadResult<AgentRunResult>] = [
      "agent-succeeded": .report(
        AgentRunResult(agentID: "claude-code", outcome: .agentSucceeded, explanation: "")),
      "agent-failed": .report(
        AgentRunResult(
          agentID: "claude-code", outcome: .agentFailed, explanation: "agent exited with code 1")),
      "outcome-exit-mismatch": .failed(.unreadable),
      "missing-explanation": .failed(.unreadable),
    ]
    for (fixture, expected) in try cases("agent-run", real: real, synthetic: synthetic) {
      #expect(run(fixture) == expected, "\(fixture.name)")
    }
  }

  @Test("an agent run report that breaks a rule is unreadable")
  func runRules() throws {
    let failed = try load("agent-run/unavailable-agent")
    let changes: [(String, Any?)] = [
      ("agent_id", "codex-cli"), ("agent_id", nil), ("outcome", "future"), ("outcome", nil),
      ("explanation", ""), ("explanation", 7),
    ]
    for (key, value) in changes {
      let mutated = try Fixtures.mutated(failed) { $0[key] = value }
      #expect(run(mutated) == .failed(.unreadable), "\(key) = \(String(describing: value))")
    }
    let succeeded = try Fixtures.synthetic("agent-run/agent-succeeded")
    #expect(
      run(try Fixtures.mutated(succeeded) { $0["explanation"] = nil }) == .failed(.unreadable))
    for code: Int32 in [1, 3, 130, -1] {
      var wrong = succeeded
      wrong.exitCode = code
      #expect(run(wrong) == .failed(.unreadable), "exit \(code) is never a success")
    }
    var empty = succeeded
    empty.standardOutput = Data()
    #expect(run(empty) == .failed(.unreadable))
  }

  // MARK: workflow approve and abandon

  /// The request a case made, read from its argument list.
  private func request(_ fixture: FixtureCase) throws -> GateRequest {
    let argv = fixture.argv
    func option(_ name: String) -> String? {
      argv.firstIndex(of: name).map { argv[$0 + 1] }
    }
    let separator = try #require(argv.firstIndex(of: "--"))
    return GateRequest(
      verb: argv[1] == "approve" ? .approve : .abandon, featureID: argv[separator + 1],
      suppliedTarget: argv[separator + 2], approver: option("--approver") ?? "",
      reason: option("--reason"))
  }

  private func gate(_ fixture: FixtureCase) throws -> GateResult {
    GateResult.interpret(
      exitCode: fixture.exitCode, standardOutput: fixture.standardOutput,
      request: try request(fixture))
  }

  private static func report(
    _ featureID: String, _ decision: GateReport.Decision, _ outcome: GateReport.Outcome,
    from: WorkflowState? = nil, supplied: String? = nil, target: WorkflowState? = nil,
    reason: String? = nil, missing: [String] = []
  ) -> GateResult {
    .report(
      GateReport(
        featureID: featureID, outcome: outcome, decision: decision,
        approver: "fixtures@example.invalid", fromState: from, suppliedTarget: supplied,
        target: target, reason: reason, missingArtifacts: missing))
  }

  @Test("every approve case decodes as the contract says, and none is left out")
  func approveCases() throws {
    let real: [String: GateResult] = [
      "transition-applied": Self.report(
        "approve-implemented", .approval, .transitionApplied, from: .implemented,
        supplied: "approved", target: .approved, reason: "fixture capture"),
      "transition-applied-no-reason": Self.report(
        "approve-draft", .approval, .transitionApplied, from: .draft, supplied: "specified",
        target: .specified),
      "transition-invalid": Self.report(
        "approved", .approval, .transitionInvalid, from: .approved, supplied: "specified",
        target: .specified),
      "artifacts-missing": Self.report(
        "planned", .approval, .artifactsMissing, from: .planned, supplied: "tasked",
        target: .tasked, missing: ["tasks.md"]),
      "target-unsupported": Self.report(
        "draft", .approval, .targetUnsupported, supplied: "reviewing"),
      "feature-unknown": Self.report("feature-unknown", .approval, .featureUnknown),
      "state-invalid": Self.report("state-invalid", .approval, .stateInvalid),
      "usage-no-approver": .outcomeUnknown,
      "usage-target-abandoned": .outcomeUnknown,
    ]
    let synthetic: [String: GateResult] = [
      "state-conflict": Self.report(
        "state-conflict", .approval, .stateConflict, from: .implemented, supplied: "approved",
        target: .approved),
      "persistence-failed": Self.report(
        "persistence-failed", .approval, .persistenceFailed, from: .implemented,
        supplied: "approved", target: .approved),
      "extra-member": Self.report(
        "extra-member", .approval, .transitionApplied, from: .implemented, supplied: "approved",
        target: .approved, reason: "fixture capture"),
      "committed-then-exit-2": .outcomeUnknown,
      "unknown-outcome": .failed(.unreadable),
      "reason-without-request": .failed(.unreadable),
    ]
    for (fixture, expected) in try cases("workflow-approve", real: real, synthetic: synthetic) {
      #expect(try gate(fixture) == expected, "\(fixture.name)")
    }
  }

  @Test("every abandon case decodes as the contract says, and none is left out")
  func abandonCases() throws {
    let real: [String: GateResult] = [
      "transition-applied": Self.report(
        "abandon-draft", .abandonment, .transitionApplied, from: .draft, supplied: "abandoned",
        target: .abandoned, reason: "fixture capture"),
      "transition-invalid": Self.report(
        "approved", .abandonment, .transitionInvalid, from: .approved, supplied: "abandoned",
        target: .abandoned),
      "feature-unknown": Self.report("feature-unknown", .abandonment, .featureUnknown),
      "state-invalid": Self.report("state-invalid", .abandonment, .stateInvalid),
      "usage-wrong-target": .outcomeUnknown,
      "usage-no-reason": .outcomeUnknown,
    ]
    for (fixture, expected) in try cases("workflow-abandon", real: real, synthetic: [:]) {
      #expect(try gate(fixture) == expected, "\(fixture.name)")
    }
  }

  @Test("exit 2 is outcomeUnknown whatever standard output holds")
  func exit2() throws {
    let applied = try load("workflow-approve/transition-applied")
    for output in [Data(), applied.standardOutput, Data("text".utf8)] {
      #expect(
        GateResult.interpret(exitCode: 2, standardOutput: output, request: try request(applied))
          == .outcomeUnknown)
    }
  }

  private func expectUnreadable(
    _ path: String, _ rule: String, _ change: (inout [String: Any]) -> Void
  ) throws {
    let fixture = try Fixtures.mutated(try load(path), change)
    #expect(try gate(fixture) == .failed(.unreadable), "\(path): \(rule)")
  }

  @Test("echoes, decision and target must match the request")
  func gateEchoes() throws {
    let applied = "workflow-approve/transition-applied"
    for (key, value) in [
      ("feature_id", "other"), ("approver", "other@example.invalid"), ("decision", "abandonment"),
      ("decision", "future"), ("supplied_target", "tasked"), ("target", "tasked"),
      ("target", "future"), ("from_state", "future"), ("outcome", "future"),
    ] {
      try expectUnreadable(applied, "\(key) = \(value)") { $0[key] = value }
    }
    try expectUnreadable("workflow-abandon/transition-applied", "an approval under abandon") {
      $0["decision"] = "approval"
    }
  }

  @Test("each outcome has exactly the members of the contract table")
  func gateMembers() throws {
    let members: [String: Any] = [
      "from_state": "implemented", "supplied_target": "approved", "target": "approved",
      "reason": "fixture capture", "missing_artifacts": ["tasks.md"],
    ]
    for name in [
      "transition-applied", "transition-invalid", "artifacts-missing", "target-unsupported",
      "feature-unknown", "state-invalid",
    ] {
      let object = try #require(
        try JSONSerialization.jsonObject(
          with: load("workflow-approve/\(name)").standardOutput) as? [String: Any])
      for key in ["feature_id", "approver", "decision", "outcome"] {
        try expectUnreadable("workflow-approve/\(name)", "\(key) missing") { $0[key] = nil }
      }
      for (key, value) in members {
        if object[key] == nil {
          try expectUnreadable("workflow-approve/\(name)", "\(key) present") { $0[key] = value }
          try expectUnreadable("workflow-approve/\(name)", "\(key) null") { $0[key] = NSNull() }
        } else {
          try expectUnreadable("workflow-approve/\(name)", "\(key) missing") { $0[key] = nil }
          try expectUnreadable("workflow-approve/\(name)", "\(key) of another type") { $0[key] = 7 }
        }
      }
    }
    try expectUnreadable("workflow-approve/artifacts-missing", "missing_artifacts empty") {
      $0["missing_artifacts"] = [String]()
    }
    try expectUnreadable("workflow-approve/transition-applied-no-reason", "an unasked reason") {
      $0["reason"] = "r"
    }
  }

  @Test("target_unsupported and artifacts_missing are unreadable under abandon")
  func approveOnlyOutcomes() throws {
    let base = "workflow-abandon/transition-invalid"
    try expectUnreadable(base, "target_unsupported") {
      $0["outcome"] = "target_unsupported"
      $0["from_state"] = nil
      $0["target"] = nil
    }
    try expectUnreadable(base, "artifacts_missing") {
      $0["outcome"] = "artifacts_missing"
      $0["missing_artifacts"] = ["tasks.md"]
    }
  }

  @Test("a gate exit code that disagrees with the outcome is never applied")
  func gateExit() throws {
    var applied = try load("workflow-approve/transition-applied")
    for code: Int32 in [1, 3, 141, -1] {
      applied.exitCode = code
      #expect(try gate(applied) == .failed(.unreadable))
    }
    var invalid = try load("workflow-approve/transition-invalid")
    invalid.exitCode = 0
    #expect(try gate(invalid) == .failed(.unreadable))
  }
}

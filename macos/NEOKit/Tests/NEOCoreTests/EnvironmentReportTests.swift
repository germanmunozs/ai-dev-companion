import Foundation
import Testing

@testable import NEOCore

/// spec 004 data-model.md (*EnvironmentReport*), research E3 and E4 and
/// contracts/ai-dev-next-doctor-consumption.md, against the real ai-dev v0.7.0 doctor fixtures and the
/// synthetic cases.
struct EnvironmentReportTests {
  private func data(_ text: String) -> Data { Data(text.utf8) }

  private func interpret(_ fixture: FixtureCase) -> ReadResult<EnvironmentReport> {
    EnvironmentReport.interpret(exitCode: fixture.exitCode, standardOutput: fixture.standardOutput)
  }

  private func report(_ fixture: FixtureCase) throws -> EnvironmentReport {
    guard case .report(let report) = interpret(fixture) else {
      throw FixtureError(description: "\(fixture.name) did not decode")
    }
    return report
  }

  private func check(_ id: String, _ status: String, name: String? = nil) -> String {
    #"{"id":"\#(id)","name":"\#(name ?? id)","area":"Repository","status":"\#(status)","explanation":"","remediation":""}"#
  }

  private func doctor(_ overall: String, _ checks: [String]) -> Data {
    data(#"{"overall":"\#(overall)","checks":[\#(checks.joined(separator: ","))]}"#)
  }

  @Test("the real cases decode with every check in ai-dev's order")
  func realCases() throws {
    for name in Fixtures.realDoctorCaseNames {
      let fixture = try Fixtures.doctor(name)
      #expect(fixture.argv == ["doctor", "--format", "json"])
      let report = try report(fixture)
      #expect(report.ready == false)
      #expect(
        report.checks.map(\.id) == [
          "git-tool", "speckit-tool", "coding-agent-tool", "git-repository", "speckit-initialized",
          "constitution", "claude-integration", "codex-integration",
        ])
    }
    let codexOnly = try report(try Fixtures.doctor("codex-integration-only"))
    #expect(codexOnly.checks.filter(\.failed).map(\.id) == ["codex-integration"])
    #expect(codexOnly.checks.first?.name == "Git")
  }

  @Test("codex-integration alone failing does not count (SC-004)")
  func codexOnlyDoesNotCount() throws {
    #expect(try report(try Fixtures.doctor("codex-integration-only")).firstCountingFailure == nil)
  }

  @Test("not a repository: the first counting failure in ai-dev's order is git-repository")
  func notARepository() throws {
    let first = try report(try Fixtures.doctor("not-a-repository")).firstCountingFailure
    #expect(first?.id == "git-repository")
    #expect(first?.name == "Current Git Repository")
  }

  @Test("the synthetic cases decode or are rejected as the contract says")
  func syntheticCases() throws {
    let allPass = try report(try Fixtures.syntheticDoctor("all-pass"))
    #expect(allPass.ready)
    #expect(allPass.firstCountingFailure == nil)

    let both = try report(try Fixtures.syntheticDoctor("both-integrations-fail"))
    #expect(both.firstCountingFailure?.id == "claude-integration")
    #expect(both.firstCountingFailure?.name == "Claude Spec Kit Integration")

    let future = try report(try Fixtures.syntheticDoctor("unknown-check-fails"))
    #expect(future.firstCountingFailure?.id == "future-check")
    #expect(future.firstCountingFailure?.name == "Future Check")

    #expect(interpret(try Fixtures.syntheticDoctor("inconsistent")) == .failed(.unreadable))
  }

  @Test("claude-integration alone failing does not count; with codex also failing, it does")
  func integrationRule() {
    let claudeOnly = doctor(
      "not_ready",
      [
        check("git-tool", "pass"), check("claude-integration", "fail"),
        check("codex-integration", "pass"),
      ])
    guard
      case .report(let excused) = EnvironmentReport.interpret(
        exitCode: 1, standardOutput: claudeOnly)
    else {
      Issue.record("claude-only did not decode")
      return
    }
    #expect(excused.firstCountingFailure == nil)

    let withGit = doctor(
      "not_ready",
      [
        check("claude-integration", "fail"), check("codex-integration", "pass"),
        check("git-tool", "fail"),
      ])
    guard
      case .report(let counted) = EnvironmentReport.interpret(exitCode: 1, standardOutput: withGit)
    else {
      Issue.record("with git did not decode")
      return
    }
    #expect(counted.firstCountingFailure?.id == "git-tool")
  }

  @Test("the exit code must agree with overall")
  func exitMismatch() throws {
    let allPass = try Fixtures.syntheticDoctor("all-pass")
    #expect(
      EnvironmentReport.interpret(exitCode: 1, standardOutput: allPass.standardOutput)
        == .failed(.unreadable))
    let codexOnly = try Fixtures.doctor("codex-integration-only")
    #expect(
      EnvironmentReport.interpret(exitCode: 0, standardOutput: codexOnly.standardOutput)
        == .failed(.unreadable))
    #expect(
      EnvironmentReport.interpret(exitCode: 3, standardOutput: codexOnly.standardOutput)
        == .failed(.unreadable))
  }

  @Test("exit 2 is .failed(.exit2)")
  func exit2() {
    #expect(EnvironmentReport.interpret(exitCode: 2, standardOutput: Data()) == .failed(.exit2))
  }

  @Test(
    "malformed reports are unreadable",
    arguments: [
      #"{"overall":"ready","checks":[]}"#,
      #"{"overall":"maybe","checks":[{"area":"Environment","explanation":"","remediation":"","id":"a","name":"A","status":"pass"}]}"#,
      #"{"overall":"ready","checks":[{"area":"Environment","explanation":"","remediation":"","id":"a","name":"A","status":"warn"}]}"#,
      #"{"overall":"ready","checks":[{"area":"Environment","explanation":"","remediation":"","id":"a","status":"pass"}]}"#,
      #"{"overall":"ready","checks":[{"area":"Environment","explanation":"","remediation":"","name":"A","status":"pass"}]}"#,
      #"{"overall":"ready","checks":[{"area":"Environment","explanation":"","remediation":"","id":"a","name":"A"}]}"#,
      #"{"overall":"ready","checks":[{"area":"Environment","explanation":"","remediation":"","id":"a","name":7,"status":"pass"}]}"#,
      #"{"checks":[{"area":"Environment","explanation":"","remediation":"","id":"a","name":"A","status":"pass"}]}"#,
      #"{"overall":"ready","checks":[{"id":"a","name":"A","status":"pass","explanation":"","remediation":""}]}"#,
      #"{"overall":"ready","checks":[{"id":"a","name":"A","status":"pass","area":"X","remediation":""}]}"#,
      #"{"overall":"ready","checks":[{"id":"a","name":"A","status":"pass","area":"X","explanation":""}]}"#,
      #"{"overall":"ready","checks":[{"id":"a","name":"A","status":"pass","area":1,"explanation":"","remediation":""}]}"#,
      #"{"overall":"ready"}"#,
      #"[1]"#,
      "not json",
    ])
  func malformed(text: String) {
    #expect(
      EnvironmentReport.interpret(exitCode: 0, standardOutput: data(text)) == .failed(.unreadable))
  }

  @Test("not_ready with no failing check is unreadable")
  func notReadyWithoutFailure() {
    let text = doctor("not_ready", [check("git-tool", "pass")])
    #expect(EnvironmentReport.interpret(exitCode: 1, standardOutput: text) == .failed(.unreadable))
  }

  @Test("unknown members are ignored")
  func unknownMembers() {
    let text = data(
      #"{"overall":"ready","future":1,"checks":[{"area":"Environment","explanation":"","remediation":"","id":"a","name":"A","status":"pass","extra":{"x":[]}}]}"#
    )
    #expect(
      EnvironmentReport.interpret(exitCode: 0, standardOutput: text)
        == .report(
          EnvironmentReport(
            ready: true, checks: [.init(id: "a", name: "A", area: "Environment", failed: false)])))
  }

  @Test("area, explanation and remediation are kept verbatim (spec 006 FR-015)")
  func texts() throws {
    let checks = try report(Fixtures.syntheticDoctor("unknown-check-fails")).checks
    let last = try #require(checks.last)
    #expect(last.area == "Environment")
    #expect(last.explanation == "A check that a later ai-dev might add failed.")
    #expect(last.remediation == "Follow the later ai-dev's remediation.")
    #expect(checks[3].area == "Repository")
    #expect(checks[3].explanation.isEmpty && checks[3].remediation.isEmpty)
  }

  @Test("a watch environment object decodes without an exit code, with overall checked")
  func watchObject() throws {
    let codexOnly = try Fixtures.doctor("codex-integration-only")
    let fromWatch = try #require(
      EnvironmentReport.validated(environmentObject: codexOnly.standardOutput))
    #expect(fromWatch == (try report(codexOnly)))
    let inconsistent = try Fixtures.syntheticDoctor("inconsistent")
    #expect(EnvironmentReport.validated(environmentObject: inconsistent.standardOutput) == nil)
  }
}

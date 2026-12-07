import Foundation
import Testing

@testable import NEOCore

/// data-model.md (*AIDevVersionReport*, *WorkflowStateReport*), research R9 and R10, against the real
/// fixtures of ai-dev v0.5.2 and the synthetic cases.
struct AIDevReportsTests {
  private func data(_ text: String) -> Data { Data(text.utf8) }

  // MARK: Version

  @Test("the real version report is accepted and supported")
  func realVersion() throws {
    let fixture = try Fixtures.version()
    let report = try #require(AIDevVersionReport.decode(fixture.standardOutput))
    #expect(report.schemaVersion == "ai-dev.version/v1")
    #expect(report.versionText == "v0.5.2")
    #expect(report.version == SemanticVersion("v0.5.2"))
    #expect(
      VersionCheck.evaluate(exitCode: fixture.exitCode, standardOutput: fixture.standardOutput)
        == .supported(SemanticVersion("v0.5.2")!))
  }

  @Test("a version below v0.4.0 is too old, with the version string verbatim")
  func tooOld() throws {
    let fixture = try Fixtures.synthetic("version-too-old")
    #expect(
      VersionCheck.evaluate(exitCode: fixture.exitCode, standardOutput: fixture.standardOutput)
        == .tooOld(found: "v0.3.0"))
  }

  @Test("(devel), plain text, another schema, exit code other than 0: unreadable")
  func unreadableVersions() throws {
    let devel = try Fixtures.synthetic("version-devel")
    #expect(
      VersionCheck.evaluate(exitCode: devel.exitCode, standardOutput: devel.standardOutput)
        == .unreadable)
    let notJSON = try Fixtures.synthetic("not-json")
    #expect(
      VersionCheck.evaluate(exitCode: notJSON.exitCode, standardOutput: notJSON.standardOutput)
        == .unreadable)
    let real = try Fixtures.version()
    #expect(VersionCheck.evaluate(exitCode: 1, standardOutput: real.standardOutput) == .unreadable)
    #expect(
      VersionCheck.evaluate(
        exitCode: 0,
        standardOutput: data(#"{"schema_version":"ai-dev.version/v2","version":"v0.5.2"}"#))
        == .unreadable)
    #expect(
      VersionCheck.evaluate(exitCode: 0, standardOutput: data(#"{"version":"v0.5.2"}"#))
        == .unreadable)
    #expect(VersionCheck.evaluate(exitCode: 0, standardOutput: data("[1,2]")) == .unreadable)
  }

  @Test("other members of the version report are ignored")
  func versionExtraMembers() {
    let text = #"{"schema_version":"ai-dev.version/v1","version":"v0.4.0","future":{"x":[1]}}"#
    #expect(
      VersionCheck.evaluate(exitCode: 0, standardOutput: data(text))
        == .supported(SemanticVersion("v0.4.0")!))
  }

  // MARK: Workflow state

  @Test(
    "every real state case is a valid state_reported report", arguments: Fixtures.stateCaseNames)
  func realStates(name: String) throws {
    let fixture = try Fixtures.workflowState(name)
    let report = try #require(
      WorkflowStateReport.validated(
        exitCode: fixture.exitCode, standardOutput: fixture.standardOutput, requestedID: name))
    #expect(report.featureID == name)
    #expect(report.outcome == .stateReported(WorkflowState(token: name)!))
  }

  @Test("the real feature_unknown and state_invalid cases are valid with exit 1")
  func realNegativeOutcomes() throws {
    let unknown = try Fixtures.workflowState("feature-unknown")
    #expect(
      WorkflowStateReport.validated(
        exitCode: unknown.exitCode, standardOutput: unknown.standardOutput,
        requestedID: "feature-unknown")?.outcome == .featureUnknown)
    let invalid = try Fixtures.workflowState("state-invalid")
    #expect(
      WorkflowStateReport.validated(
        exitCode: invalid.exitCode, standardOutput: invalid.standardOutput,
        requestedID: "state-invalid")?.outcome == .stateInvalid)
  }

  @Test("an id that looks like an option, after --, is a real feature_unknown")
  func realOptionLikeID() throws {
    let fixture = try Fixtures.workflowState("option-like-id")
    #expect(fixture.argv.last == "--help")
    #expect(
      QueryResult.interpret(
        exitCode: fixture.exitCode, standardOutput: fixture.standardOutput, requestedID: "--help")
        == .report(WorkflowStateReport(featureID: "--help", outcome: .featureUnknown)))
  }

  @Test("the real usage failure (exit 2) is ai-dev failed, not a report")
  func realUsageFailure() throws {
    let usage = try Fixtures.workflowState("usage-whitespace-id")
    #expect(
      QueryResult.interpret(
        exitCode: usage.exitCode, standardOutput: usage.standardOutput, requestedID: " ")
        == .failed(exitCode: 2))
  }

  @Test("interpret maps the real cases to reports")
  func interpretReal() throws {
    for name in Fixtures.sc004CaseNames {
      let fixture = try Fixtures.workflowState(name)
      let result = QueryResult.interpret(
        exitCode: fixture.exitCode, standardOutput: fixture.standardOutput, requestedID: name)
      guard case .report(let report) = result else {
        Issue.record("\(name): \(result)")
        continue
      }
      #expect(report.featureID == name)
    }
  }

  @Test("synthetic not-json and state-exit-mismatch are unreadable")
  func syntheticUnreadable() throws {
    let notJSON = try Fixtures.synthetic("not-json")
    #expect(
      QueryResult.interpret(
        exitCode: notJSON.exitCode, standardOutput: notJSON.standardOutput, requestedID: "x")
        == .unreadableOutput)
    let mismatch = try Fixtures.synthetic("state-exit-mismatch")
    #expect(
      QueryResult.interpret(
        exitCode: mismatch.exitCode, standardOutput: mismatch.standardOutput,
        requestedID: "state-exit-mismatch") == .unreadableOutput)
  }

  @Test("a feature_id that differs from the requested one is unreadable")
  func featureIDMismatch() throws {
    let fixture = try Fixtures.workflowState("implemented")
    #expect(
      QueryResult.interpret(
        exitCode: fixture.exitCode, standardOutput: fixture.standardOutput, requestedID: "other")
        == .unreadableOutput)
    let unknown = try Fixtures.workflowState("feature-unknown")
    #expect(
      QueryResult.interpret(
        exitCode: unknown.exitCode, standardOutput: unknown.standardOutput, requestedID: "zzz")
        == .unreadableOutput)
  }

  @Test(
    "outcome and exit code must agree; state must be present and canonical",
    arguments: [
      (#"{"feature_id":"f","outcome":"state_reported","state":"implemented"}"#, Int32(1)),
      (#"{"feature_id":"f","outcome":"feature_unknown"}"#, Int32(0)),
      (#"{"feature_id":"f","outcome":"state_invalid"}"#, Int32(0)),
      (#"{"feature_id":"f","outcome":"state_reported"}"#, Int32(0)),
      (#"{"feature_id":"f","outcome":"state_reported","state":"Implemented"}"#, Int32(0)),
      (#"{"feature_id":"f","outcome":"something_new"}"#, Int32(1)),
      (#"{"outcome":"feature_unknown"}"#, Int32(1)),
      (#"{"feature_id":"f"}"#, Int32(0)),
      (#"{"feature_id":"f","outcome":"feature_unknown"}"#, Int32(3)),
      (#"[{"feature_id":"f","outcome":"feature_unknown"}]"#, Int32(1)),
      (#""text""#, Int32(0)),
      ("", Int32(0)),
    ])
  func inconsistentReports(text: String, exitCode: Int32) {
    #expect(
      QueryResult.interpret(exitCode: exitCode, standardOutput: data(text), requestedID: "f")
        == .unreadableOutput)
  }

  @Test("unknown extra members are ignored")
  func extraMembers() {
    let text =
      #"{"feature_id":"f","state":"tasked","terminal":false,"outcome":"state_reported","next":{"a":1},"z":[]}"#
    #expect(
      QueryResult.interpret(exitCode: 0, standardOutput: data(text), requestedID: "f")
        == .report(WorkflowStateReport(featureID: "f", outcome: .stateReported(.tasked))))
  }

  @Test("the feature id is compared exactly, with no trimming")
  func exactID() {
    let text = #"{"feature_id":"f ","outcome":"feature_unknown"}"#
    #expect(
      QueryResult.interpret(exitCode: 1, standardOutput: data(text), requestedID: "f")
        == .unreadableOutput)
    #expect(
      QueryResult.interpret(exitCode: 1, standardOutput: data(text), requestedID: "f ")
        == .report(WorkflowStateReport(featureID: "f ", outcome: .featureUnknown)))
  }

  // MARK: A state object without an exit code (spec 002, research W2)

  @Test("the implied exit code is 0 for state_reported and 1 for the negative outcomes")
  func impliedExitCode() {
    #expect(WorkflowStateReport.Outcome.stateReported(.draft).impliedExitCode == 0)
    #expect(WorkflowStateReport.Outcome.featureUnknown.impliedExitCode == 1)
    #expect(WorkflowStateReport.Outcome.stateInvalid.impliedExitCode == 1)
  }

  @Test(
    "every spec 001 workflow-state fixture gives the same report without its exit code",
    arguments: Fixtures.sc004CaseNames + ["option-like-id"])
  func sameAsSpec001(name: String) throws {
    let fixture = try Fixtures.workflowState(name)
    let requestedID = try #require(fixture.argv.last)
    let withExit = try #require(
      WorkflowStateReport.validated(
        exitCode: fixture.exitCode, standardOutput: fixture.standardOutput,
        requestedID: requestedID))
    #expect(
      WorkflowStateReport.validated(stateObject: fixture.standardOutput, requestedID: requestedID)
        == withExit)
  }

  @Test(
    "a state object that is not valid for the observed id is rejected",
    arguments: [
      #"{"feature_id":"f","outcome":"state_reported","state":"not-a-state"}"#,
      #"{"feature_id":"f","outcome":"state_reported"}"#,
      #"{"feature_id":"g","outcome":"state_reported","state":"draft"}"#,
      #"{"feature_id":"g","outcome":"feature_unknown"}"#,
      #"{"feature_id":"f","outcome":"feature_unknown","state":"draft"}"#,
      #"{"feature_id":"f","outcome":"something_else"}"#,
      #"{"outcome":"feature_unknown"}"#,
      #"[1]"#,
    ])
  func invalidStateObject(text: String) {
    #expect(WorkflowStateReport.validated(stateObject: data(text), requestedID: "f") == nil)
  }

  @Test("a valid state object gives its outcome")
  func validStateObject() {
    #expect(
      WorkflowStateReport.validated(
        stateObject: data(
          #"{"feature_id":"f","state":"approved","terminal":true,"outcome":"state_reported"}"#),
        requestedID: "f")
        == WorkflowStateReport(featureID: "f", outcome: .stateReported(.approved)))
    #expect(
      WorkflowStateReport.validated(
        stateObject: data(#"{"feature_id":"f","outcome":"state_invalid"}"#), requestedID: "f")
        == WorkflowStateReport(featureID: "f", outcome: .stateInvalid))
  }
}

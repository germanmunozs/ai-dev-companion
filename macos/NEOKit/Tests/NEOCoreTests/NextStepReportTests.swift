import Foundation
import Testing

@testable import NEOCore

/// spec 004 data-model.md (*NextStepReport*, *ReadResult*), research E1 and
/// contracts/ai-dev-next-doctor-consumption.md, against the real ai-dev v0.7.0 fixtures and the
/// synthetic cases.
struct NextStepReportTests {
  private func data(_ text: String) -> Data { Data(text.utf8) }

  private func interpret(_ fixture: FixtureCase, requestedID: String? = nil)
    -> ReadResult<NextStepReport>
  {
    NextStepReport.interpret(
      exitCode: fixture.exitCode, standardOutput: fixture.standardOutput,
      requestedID: requestedID ?? fixture.name)
  }

  @Test(
    "every real step_recommended case decodes with its activity verbatim",
    arguments: [
      ("draft", WorkflowState.draft, "specify"),
      ("specified", .specified, "plan"),
      ("planned", .planned, "tasks"),
      ("tasked", .tasked, "implement"),
      ("implemented", .implemented, "review"),
    ])
  func stepRecommended(name: String, state: WorkflowState, activity: String) throws {
    let fixture = try Fixtures.workflowNext(name)
    #expect(Array(fixture.argv.dropLast()) == ["workflow", "next", "--format", "json", "--"])
    #expect(
      interpret(fixture)
        == .report(
          NextStepReport(
            featureID: name, outcome: .stepRecommended(state: state, activity: activity))))
  }

  @Test("the real terminal, inconsistent, unknown and invalid cases decode")
  func otherOutcomes() throws {
    #expect(
      interpret(try Fixtures.workflowNext("approved"))
        == .report(
          NextStepReport(featureID: "approved", outcome: .workflowTerminal(state: .approved))))
    #expect(
      interpret(try Fixtures.workflowNext("abandoned"))
        == .report(
          NextStepReport(featureID: "abandoned", outcome: .workflowTerminal(state: .abandoned))))
    #expect(
      interpret(try Fixtures.workflowNext("artifacts-inconsistent"))
        == .report(
          NextStepReport(
            featureID: "artifacts-inconsistent",
            outcome: .artifactsInconsistent(state: .planned, missing: ["plan.md"]))))
    #expect(
      interpret(try Fixtures.workflowNext("feature-unknown"))
        == .report(NextStepReport(featureID: "feature-unknown", outcome: .featureUnknown)))
    #expect(
      interpret(try Fixtures.workflowNext("state-invalid"))
        == .report(NextStepReport(featureID: "state-invalid", outcome: .stateInvalid)))
  }

  @Test("the real usage failure (exit 2) is .failed(.exit2)")
  func usage() throws {
    #expect(
      interpret(try Fixtures.workflowNext("usage-whitespace-id"), requestedID: " ")
        == .failed(.exit2))
  }

  @Test("a feature_id other than the requested id is unreadable")
  func otherFeatureID() throws {
    #expect(
      interpret(try Fixtures.workflowNext("planned"), requestedID: "draft") == .failed(.unreadable))
  }

  @Test("an exit code that disagrees with the outcome is unreadable")
  func exitMismatch() throws {
    let planned = try Fixtures.workflowNext("planned")
    for code: Int32 in [1, 3, -1] {
      #expect(
        NextStepReport.interpret(
          exitCode: code, standardOutput: planned.standardOutput, requestedID: "planned")
          == .failed(.unreadable))
    }
    let unknown = try Fixtures.workflowNext("feature-unknown")
    #expect(
      NextStepReport.interpret(
        exitCode: 0, standardOutput: unknown.standardOutput, requestedID: "feature-unknown")
        == .failed(.unreadable))
  }

  @Test(
    "a missing required key is unreadable",
    arguments: [
      #"{"outcome":"step_recommended","current_state":"planned","activity":"tasks","role":"planning"}"#,
      #"{"feature_id":"x","current_state":"planned","activity":"tasks","role":"planning"}"#,
      #"{"feature_id":"x","outcome":"step_recommended","activity":"tasks","role":"planning"}"#,
      #"{"feature_id":"x","outcome":"step_recommended","current_state":"planned","role":"planning"}"#,
      #"{"feature_id":"x","outcome":"step_recommended","current_state":"planned","activity":"tasks"}"#,
      #"{"feature_id":"x","outcome":"workflow_terminal"}"#,
      #"{"feature_id":"x","outcome":"artifacts_inconsistent","current_state":"planned"}"#,
    ])
  func missingKey(text: String) {
    let code: Int32 = text.contains("artifacts_inconsistent") ? 1 : 0
    #expect(
      NextStepReport.interpret(exitCode: code, standardOutput: data(text), requestedID: "x")
        == .failed(.unreadable))
  }

  @Test(
    "a key the contract marks absent is unreadable",
    arguments: [
      (
        #"{"feature_id":"x","outcome":"workflow_terminal","current_state":"approved","activity":"tasks"}"#,
        Int32(0)
      ),
      (
        #"{"feature_id":"x","outcome":"workflow_terminal","current_state":"approved","role":"review"}"#,
        0
      ),
      (
        #"{"feature_id":"x","outcome":"workflow_terminal","current_state":"approved","missing_artifacts":["plan.md"]}"#,
        0
      ),
      (
        #"{"feature_id":"x","outcome":"artifacts_inconsistent","current_state":"planned","missing_artifacts":["plan.md"],"activity":"tasks"}"#,
        1
      ),
      (#"{"feature_id":"x","outcome":"feature_unknown","current_state":"planned"}"#, 1),
      (#"{"feature_id":"x","outcome":"state_invalid","role":"review"}"#, 1),
      (#"{"feature_id":"x","outcome":"feature_unknown","current_state":null}"#, 1),
    ])
  func absentKey(text: String, code: Int32) {
    #expect(
      NextStepReport.interpret(exitCode: code, standardOutput: data(text), requestedID: "x")
        == .failed(.unreadable))
  }

  @Test("the synthetic extra-key case (missing_artifacts with step_recommended) is unreadable")
  func syntheticExtraKey() throws {
    #expect(interpret(try Fixtures.syntheticNext("extra-key")) == .failed(.unreadable))
  }

  @Test("an unknown outcome is unreadable (fail closed)")
  func unknownOutcome() throws {
    #expect(interpret(try Fixtures.syntheticNext("unknown-outcome")) == .failed(.unreadable))
  }

  @Test(
    "missing_artifacts empty, not strings or not an array is unreadable",
    arguments: [
      #"{"feature_id":"x","outcome":"artifacts_inconsistent","current_state":"planned","missing_artifacts":[]}"#,
      #"{"feature_id":"x","outcome":"artifacts_inconsistent","current_state":"planned","missing_artifacts":[1]}"#,
      #"{"feature_id":"x","outcome":"artifacts_inconsistent","current_state":"planned","missing_artifacts":"plan.md"}"#,
    ])
  func badMissingArtifacts(text: String) {
    #expect(
      NextStepReport.interpret(exitCode: 1, standardOutput: data(text), requestedID: "x")
        == .failed(.unreadable))
  }

  @Test(
    "a non-canonical current_state or a non-string value is unreadable",
    arguments: [
      #"{"feature_id":"x","outcome":"step_recommended","current_state":"Planned","activity":"tasks","role":"planning"}"#,
      #"{"feature_id":"x","outcome":"step_recommended","current_state":"planned","activity":7,"role":"planning"}"#,
      #"{"feature_id":"x","outcome":"workflow_terminal","current_state":"done"}"#,
    ])
  func nonCanonicalState(text: String) {
    #expect(
      NextStepReport.interpret(exitCode: 0, standardOutput: data(text), requestedID: "x")
        == .failed(.unreadable))
  }

  @Test("plain text and a JSON array are unreadable")
  func notAnObject() throws {
    let notJSON = try Fixtures.synthetic("not-json")
    #expect(
      NextStepReport.interpret(
        exitCode: 0, standardOutput: notJSON.standardOutput, requestedID: "x")
        == .failed(.unreadable))
    #expect(
      NextStepReport.interpret(exitCode: 0, standardOutput: data("[1]"), requestedID: "x")
        == .failed(.unreadable))
  }

  @Test("unknown keys outside the contract table are ignored")
  func unknownKeys() {
    let text =
      #"{"feature_id":"x","outcome":"step_recommended","current_state":"planned","activity":"tasks","role":"planning","future":{"a":[1]}}"#
    #expect(
      NextStepReport.interpret(exitCode: 0, standardOutput: data(text), requestedID: "x")
        == .report(
          NextStepReport(
            featureID: "x", outcome: .stepRecommended(state: .planned, activity: "tasks"))))
  }

  @Test("a watch next object is validated with the exit code its outcome implies")
  func watchObject() throws {
    let planned = try Fixtures.workflowNext("planned")
    #expect(
      NextStepReport.validated(nextObject: planned.standardOutput, requestedID: "planned")
        == NextStepReport(
          featureID: "planned", outcome: .stepRecommended(state: .planned, activity: "tasks")))
    let inconsistent = try Fixtures.workflowNext("artifacts-inconsistent")
    #expect(
      NextStepReport.validated(
        nextObject: inconsistent.standardOutput, requestedID: "artifacts-inconsistent")?
        .outcome == .artifactsInconsistent(state: .planned, missing: ["plan.md"]))
    #expect(
      NextStepReport.validated(
        nextObject: data(
          #"{"feature_id":"x","outcome":"step_recommended","activity":"review","role":"review"}"#),
        requestedID: "x") == nil)
    #expect(
      NextStepReport.validated(
        nextObject: data(#"{"feature_id":"x","outcome":"future_outcome"}"#), requestedID: "x")
        == nil)
  }
}

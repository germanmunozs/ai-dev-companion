import Testing

@testable import NEOCore

/// data-model.md, *NEOStatus* mapping table, and SC-004.
struct StateEngineTests {
  private func status(_ observation: ObservationResult) -> NEOStatus {
    StateEngine.status(for: observation)
  }

  private func reported(_ id: String, _ state: WorkflowState) -> ObservationResult {
    .queried(
      featureID: id, .report(WorkflowStateReport(featureID: id, outcome: .stateReported(state))))
  }

  @Test("implemented → waiting for review")
  func implemented() {
    #expect(
      status(reported("f", .implemented))
        == NEOStatus(state: .awaitingReview, featureID: "f", workflowState: "implemented"))
  }

  @Test(
    "every other state → idle, with the state verbatim",
    arguments: [
      WorkflowState.draft, .specified, .planned, .tasked, .approved, .abandoned,
    ])
  func idle(state: WorkflowState) {
    #expect(
      status(reported("f", state))
        == NEOStatus(state: .idle, featureID: "f", workflowState: state.token))
  }

  @Test("every unknown reason is reached from its observation step")
  func unknownReasons() {
    let cases: [(ObservationResult, UnknownReason, String?)] = [
      (.nothingChosen, .nothingChosen, nil),
      (.projectFolderMissing, .projectFolderMissing, nil),
      (.aiDevNotFound, .aiDevNotFound, nil),
      (.versionTooOld(found: "v0.3.0"), .aiDevTooOld(found: "v0.3.0"), nil),
      (.versionUnreadable, .aiDevVersionUnreadable, nil),
      (
        .manualAIDevUnusable(path: "/Users/me/my tools/ai-dev\n"),
        .manualAIDevUnusable(path: "/Users/me/my tools/ai-dev\n"), nil
      ),
      (
        .queried(
          featureID: "f", .report(WorkflowStateReport(featureID: "f", outcome: .featureUnknown))),
        .featureUnknown(id: "f"), "f"
      ),
      (
        .queried(
          featureID: "f", .report(WorkflowStateReport(featureID: "f", outcome: .stateInvalid))),
        .stateInvalid(id: "f"), "f"
      ),
      (.queried(featureID: "f", .failed(exitCode: 2)), .aiDevFailed(exitCode: 2), "f"),
      (.queried(featureID: "f", .launchFailed), .aiDevFailed(exitCode: -1), "f"),
      (.queried(featureID: "f", .unreadableOutput), .unreadableOutput, "f"),
      (.queried(featureID: "f", .timedOut), .timedOut, "f"),
    ]
    for (observation, reason, featureID) in cases {
      #expect(
        status(observation) == NEOStatus(state: .unknown, featureID: featureID, reason: reason),
        "\(observation)")
    }
  }

  @Test(
    "SC-004: the nine real cases end to end from the fixture files",
    arguments: Fixtures.sc004CaseNames)
  func endToEnd(name: String) throws {
    let fixture = try Fixtures.workflowState(name)
    let result = QueryResult.interpret(
      exitCode: fixture.exitCode, standardOutput: fixture.standardOutput, requestedID: name)
    let actual = status(.queried(featureID: name, result))
    let expected: NEOStatus =
      switch name {
      case "implemented":
        NEOStatus(state: .awaitingReview, featureID: name, workflowState: "implemented")
      case "feature-unknown":
        NEOStatus(state: .unknown, featureID: name, reason: .featureUnknown(id: name))
      case "state-invalid":
        NEOStatus(state: .unknown, featureID: name, reason: .stateInvalid(id: name))
      default:
        NEOStatus(state: .idle, featureID: name, workflowState: name)
      }
    #expect(actual == expected)
  }

  @Test("an observation target is chosen only with a non-empty path and feature id")
  func target() {
    #expect(ObservationTarget(projectPath: nil, featureID: "f").chosen == nil)
    #expect(ObservationTarget(projectPath: "", featureID: "f").chosen == nil)
    #expect(ObservationTarget(projectPath: "/p", featureID: nil).chosen == nil)
    #expect(ObservationTarget(projectPath: "/p", featureID: "").chosen == nil)
    let chosen = ObservationTarget(projectPath: "/p q", featureID: " f\n").chosen
    #expect(chosen?.projectPath == "/p q")
    // Passed to ai-dev unchanged.
    #expect(chosen?.featureID == " f\n")
  }
}

import NEOCore

/// Runs the decisions a person confirmed and tells the observation service about them (spec 008 research H4
/// to H6). It writes nothing: ai-dev does.
@MainActor
final class DecisionService {
  typealias Run = @Sendable (GateCommand, _ projectPath: String) async -> GateRun

  private let refresher: StatusRefresher
  private let runCommand: Run

  init(refresher: StatusRefresher, run: @escaping Run) {
    self.refresher = refresher
    runCommand = run
  }

  /// Runs the command once. An approval that reached `approved` is celebrated with the next reading.
  func run(_ command: GateCommand, project: String) async -> GateRun {
    let run = await runCommand(command, project)
    if let feature = run.approvedFeature { refresher.recordApproval(of: feature, project: project) }
    return run
  }

  /// Ends after a complete reading that started later.
  func readAgain() async { await refresher.readAgain() }
}

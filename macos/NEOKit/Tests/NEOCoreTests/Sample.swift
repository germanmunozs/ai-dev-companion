import Foundation

@testable import NEOCore

/// Small projects for the session and engine tests (spec 006).
enum Sample {
  static let healthy = EnvironmentReport(
    ready: true, checks: [.init(id: "git-tool", name: "Git", failed: false)])
  static let gitFails = EnvironmentReport(
    ready: false, checks: [.init(id: "git-tool", name: "Git", failed: true)])
  static let codexFails = EnvironmentReport(
    ready: false,
    checks: [
      .init(id: "claude-integration", name: "Claude Spec Kit Integration", failed: false),
      .init(id: "codex-integration", name: "Codex Spec Kit Integration", failed: true),
    ])
  static let setup = SetupReport(
    outcome: .notConfigured, source: .builtIn, agents: [],
    roles: Role.allCases.map { RoleAssignment(role: $0, agentID: "claude-code") }, warnings: [],
    reasons: [])

  /// A feature whose next step fits its state.
  static func feature(_ id: String, _ state: FeatureState) -> ProjectFeature {
    let outcome: NextStepReport.Outcome =
      switch state {
      case .stateReported(let state) where state.isTerminal: .workflowTerminal(state: state)
      case .stateReported(let state): .stepRecommended(state: state, activity: "do \(state.token)")
      case .featureUnknown: .featureUnknown
      case .stateInvalid: .stateInvalid
      }
    return ProjectFeature(
      id: id, state: state, next: NextStepReport(featureID: id, outcome: outcome))
  }

  static func feature(_ id: String, _ state: WorkflowState) -> ProjectFeature {
    feature(id, .stateReported(state))
  }

  static func project(
    _ features: [ProjectFeature], environment: EnvironmentReport = healthy
  ) -> ProjectSnapshot {
    ProjectSnapshot(features: features, setup: setup, environment: environment)!
  }
}

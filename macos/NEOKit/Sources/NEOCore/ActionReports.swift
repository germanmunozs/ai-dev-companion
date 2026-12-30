import Foundation

// The reports of ai-dev's state-changing commands (spec 005 contracts/adapter-consumption.md). This file
// only reads them: `GateCommand` builds `approve` and `abandon`, and nothing builds `agent run` yet (ANP-24).

// MARK: - agent run

/// The final report of `agent run --format json <agent> [instruction]`. ai-dev gives it no
/// `schema_version`.
public struct AgentRunResult: Sendable, Equatable {
  public enum Outcome: String, Sendable, Equatable {
    case agentSucceeded = "agent_succeeded"
    case agentFailed = "agent_failed"
    /// ai-dev could not run the agent, or could not finish the run.
    case executionFailed = "execution_failed"

    /// The exit code ai-dev gives with this outcome.
    public var impliedExitCode: Int32 { self == .agentSucceeded ? 0 : 1 }
  }

  /// As supplied, verbatim.
  public var agentID: String
  public var outcome: Outcome
  /// ai-dev's text, verbatim: never empty for a failure, possibly empty for a success.
  public var explanation: String

  public init(agentID: String, outcome: Outcome, explanation: String) {
    self.agentID = agentID
    self.outcome = outcome
    self.explanation = explanation
  }

  /// Interprets a completed run: exit 2 → `.exit2`; any broken rule of the contract → `.unreadable`.
  /// Unknown members are ignored.
  public static func interpret(exitCode: Int32, standardOutput: Data, requestedAgentID: String)
    -> ReadResult<AgentRunResult>
  {
    if exitCode == 2 { return .failed(.exit2) }
    guard let object = jsonObject(standardOutput),
      object["agent_id"] as? String == requestedAgentID,
      let outcome = (object["outcome"] as? String).flatMap(Outcome.init(rawValue:)),
      outcome.impliedExitCode == exitCode,
      let explanation = object["explanation"] as? String,
      outcome == .agentSucceeded || !explanation.isEmpty
    else { return .failed(.unreadable) }
    return .report(
      AgentRunResult(agentID: requestedAgentID, outcome: outcome, explanation: explanation))
  }
}

// MARK: - workflow approve and abandon

/// What a human decision asked for: the request a gate report must answer.
public struct GateRequest: Sendable, Equatable {
  public enum Verb: Sendable, Equatable {
    case approve, abandon
  }

  public var verb: Verb
  public var featureID: String
  public var suppliedTarget: String
  public var approver: String
  public var reason: String?

  public init(
    verb: Verb, featureID: String, suppliedTarget: String, approver: String, reason: String?
  ) {
    self.verb = verb
    self.featureID = featureID
    self.suppliedTarget = suppliedTarget
    self.approver = approver
    self.reason = reason
  }
}

/// The report of `workflow approve` or `workflow abandon`. ai-dev gives it no `schema_version`. Texts are
/// ai-dev's, verbatim.
public struct GateReport: Sendable, Equatable {
  public enum Decision: String, Sendable, Equatable {
    case approval, abandonment
  }

  public enum Outcome: String, Sendable, Equatable {
    case transitionApplied = "transition_applied"
    case transitionInvalid = "transition_invalid"
    case stateConflict = "state_conflict"
    case persistenceFailed = "persistence_failed"
    case artifactsMissing = "artifacts_missing"
    case targetUnsupported = "target_unsupported"
    case featureUnknown = "feature_unknown"
    case stateInvalid = "state_invalid"

    /// The exit code ai-dev gives with this outcome.
    public var impliedExitCode: Int32 { self == .transitionApplied ? 0 : 1 }
  }

  public var featureID: String
  public var outcome: Outcome
  public var decision: Decision
  public var approver: String
  /// `fromState` and `target` are nil for `targetUnsupported`, `featureUnknown` and `stateInvalid`.
  public var fromState: WorkflowState?
  /// Nil for `featureUnknown` and `stateInvalid`.
  public var suppliedTarget: String?
  public var target: WorkflowState?
  /// Set for `transitionApplied` exactly when the request had a reason.
  public var reason: String?
  /// Non-empty for `artifactsMissing` only.
  public var missingArtifacts: [String]

  public init(
    featureID: String, outcome: Outcome, decision: Decision, approver: String,
    fromState: WorkflowState? = nil, suppliedTarget: String? = nil, target: WorkflowState? = nil,
    reason: String? = nil, missingArtifacts: [String] = []
  ) {
    self.featureID = featureID
    self.outcome = outcome
    self.decision = decision
    self.approver = approver
    self.fromState = fromState
    self.suppliedTarget = suppliedTarget
    self.target = target
    self.reason = reason
    self.missingArtifacts = missingArtifacts
  }

  /// The members whose presence depends on the outcome.
  private enum Key: String, CaseIterable {
    case fromState = "from_state"
    case suppliedTarget = "supplied_target"
    case target, reason
    case missingArtifacts = "missing_artifacts"
  }

  private static func requiredKeys(_ outcome: Outcome, hasReason: Bool) -> Set<Key> {
    switch outcome {
    case .transitionApplied:
      hasReason
        ? [.fromState, .suppliedTarget, .target, .reason] : [.fromState, .suppliedTarget, .target]
    case .transitionInvalid, .stateConflict, .persistenceFailed:
      [.fromState, .suppliedTarget, .target]
    case .artifactsMissing: [.fromState, .suppliedTarget, .target, .missingArtifacts]
    case .targetUnsupported: [.suppliedTarget]
    case .featureUnknown, .stateInvalid: []
    }
  }

  /// The report when it holds every rule of the contract and answers `request`; nil otherwise.
  fileprivate static func validated(exitCode: Int32, standardOutput: Data, request: GateRequest)
    -> GateReport?
  {
    let decision: Decision = request.verb == .approve ? .approval : .abandonment
    guard let object = jsonObject(standardOutput),
      object["feature_id"] as? String == request.featureID,
      object["approver"] as? String == request.approver,
      object["decision"] as? String == decision.rawValue,
      let outcome = (object["outcome"] as? String).flatMap(Outcome.init(rawValue:)),
      outcome.impliedExitCode == exitCode
    else { return nil }
    // ai-dev reports these two for an approval only.
    if decision == .abandonment, outcome == .targetUnsupported || outcome == .artifactsMissing {
      return nil
    }
    let required = requiredKeys(outcome, hasReason: request.reason != nil)
    for key in Key.allCases where (object[key.rawValue] != nil) != required.contains(key) {
      return nil
    }

    func text(_ key: Key) -> String? { object[key.rawValue] as? String }
    var report = GateReport(
      featureID: request.featureID, outcome: outcome, decision: decision,
      approver: request.approver)
    if required.contains(.suppliedTarget) {
      guard text(.suppliedTarget) == request.suppliedTarget else { return nil }
      report.suppliedTarget = request.suppliedTarget
    }
    if required.contains(.fromState) {
      guard let state = text(.fromState).flatMap(WorkflowState.init(token:)) else { return nil }
      report.fromState = state
    }
    if required.contains(.target) {
      // ai-dev matches targets exactly, so the target is the supplied one.
      guard text(.target) == request.suppliedTarget,
        let state = WorkflowState(token: request.suppliedTarget)
      else { return nil }
      report.target = state
    }
    if required.contains(.reason) {
      guard let reason = text(.reason) else { return nil }
      report.reason = reason
    }
    if required.contains(.missingArtifacts) {
      guard let missing = object[Key.missingArtifacts.rawValue] as? [String], !missing.isEmpty
      else {
        return nil
      }
      report.missingArtifacts = missing
    }
    return report
  }
}

/// What is known after `workflow approve` or `workflow abandon` ended.
///
/// Only `.report` says whether the decision was applied. After `.outcomeUnknown` and `.failed`, NEO must
/// read the state again with `workflow state`, and claim neither "applied" nor "not applied".
public enum GateResult: Sendable, Equatable {
  case report(GateReport)
  /// Exit 2: a usage error, or a decision that was committed but whose report failed (research F7).
  case outcomeUnknown
  case failed(ReadFailure)

  /// Interprets a completed run. Exit 2 is `.outcomeUnknown` whatever `standardOutput` holds; any broken
  /// rule of the contract is `.failed(.unreadable)`. Unknown members are ignored.
  public static func interpret(exitCode: Int32, standardOutput: Data, request: GateRequest)
    -> GateResult
  {
    if exitCode == 2 { return .outcomeUnknown }
    guard
      let report = GateReport.validated(
        exitCode: exitCode, standardOutput: standardOutput, request: request)
    else { return .failed(.unreadable) }
    return .report(report)
  }
}

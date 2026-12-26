/// How an agent run launched from NEO stands (spec 004 data-model.md, *AgentRunStatus*). The app
/// passes `.none` until ANP-24.
public enum AgentRunStatus: Sendable, Equatable {
  case none
  case running
  case ended(outcome: AgentRunOutcome, at: ContinuousClock.Instant)
}

/// The outcome of `ai-dev agent run`.
public enum AgentRunOutcome: Sendable, Equatable {
  /// `agent_succeeded`.
  case succeeded
  /// `agent_failed`.
  case failed
  /// `execution_failed`.
  case executionFailed
}

/// The last human approval ai-dev recorded, of any feature of the project.
public struct RecordedApproval: Sendable, Equatable {
  public var feature: String
  public var at: ContinuousClock.Instant

  public init(feature: String, at: ContinuousClock.Instant) {
    self.feature = feature
    self.at = at
  }
}

/// Everything the pure state engine decides from (spec 006 data-model.md, *EngineInputs*). The engine holds no clock: `now` comes in.
public struct EngineInputs: Sendable, Equatable {
  public var observation: ObservationResult
  /// The feature the user chose; nil when none.
  public var chosenFeature: String?
  public var approval: RecordedApproval?
  public var agentRun: AgentRunStatus
  public var now: ContinuousClock.Instant

  public init(
    observation: ObservationResult,
    chosenFeature: String? = nil,
    approval: RecordedApproval? = nil,
    agentRun: AgentRunStatus = .none,
    now: ContinuousClock.Instant
  ) {
    self.observation = observation
    self.chosenFeature = chosenFeature
    self.approval = approval
    self.agentRun = agentRun
    self.now = now
  }
}

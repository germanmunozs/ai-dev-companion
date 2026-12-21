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

/// Everything the pure state engine decides from (spec 004 data-model.md, *EngineInputs*; research
/// E7). The engine holds no clock: `now` comes in.
public struct EngineInputs: Sendable, Equatable {
  public var observation: ObservationResult
  /// The last recorded human approval for this target.
  public var approvedAt: ContinuousClock.Instant?
  public var agentRun: AgentRunStatus
  public var now: ContinuousClock.Instant

  public init(
    observation: ObservationResult,
    approvedAt: ContinuousClock.Instant? = nil,
    agentRun: AgentRunStatus = .none,
    now: ContinuousClock.Instant
  ) {
    self.observation = observation
    self.approvedAt = approvedAt
    self.agentRun = agentRun
    self.now = now
  }
}

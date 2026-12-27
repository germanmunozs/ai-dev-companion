/// Finds the agent runs that fail, once each (spec 007 data-model.md, *AgentRunWatch*; research N10).
/// The app does not use it until ANP-24.
public struct AgentRunWatch: Sendable, Equatable {
  /// When the last failed run ended: it tells one run from another.
  private var lastFailure: ContinuousClock.Instant?

  public init() {}

  /// Whether this status is a failure not seen before.
  public mutating func observe(_ status: AgentRunStatus) -> Bool {
    guard case .ended(let outcome, let instant) = status, outcome != .succeeded,
      instant != lastFailure
    else { return false }
    lastFailure = instant
    return true
  }
}

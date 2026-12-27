import Testing

@testable import NEOCore

/// Spec 007 data-model.md (*AgentRunWatch*), FR-005.
struct AgentRunWatchTests {
  private let start = ContinuousClock.now

  private func observe(_ statuses: [AgentRunStatus]) -> [Bool] {
    var watch = AgentRunWatch()
    return statuses.map { watch.observe($0) }
  }

  private func ended(_ outcome: AgentRunOutcome, after seconds: Int = 0) -> AgentRunStatus {
    .ended(outcome: outcome, at: start + .seconds(seconds))
  }

  @Test(arguments: [AgentRunOutcome.failed, .executionFailed])
  func aFailedRunIsNewOnce(_ outcome: AgentRunOutcome) {
    #expect(
      observe([.none, .running, ended(outcome), ended(outcome)]) == [false, false, true, false])
  }

  @Test func nothingElseIsAFailure() {
    #expect(observe([.none, .running, ended(.succeeded), .none]) == [false, false, false, false])
  }

  @Test func eachFailedRunIsNew() {
    #expect(
      observe([ended(.failed), .running, ended(.failed, after: 1)]) == [true, false, true])
    // The start of the second run was not seen.
    #expect(observe([ended(.failed), ended(.executionFailed, after: 1)]) == [true, true])
  }

  @Test func theSameRunSeenAgainLaterIsNotNew() {
    #expect(observe([ended(.failed), .none, ended(.failed)]) == [true, false, false])
  }
}

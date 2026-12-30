import Testing

@testable import NEOCore

/// spec 008 data-model.md, *ApprovalLog*, and research H6 (FR-016). The result of a command and the live
/// updates give the same approval in any order, so the log does not ask where one comes from.
struct ApprovalLogTests {
  private let start = ContinuousClock.now

  @Test("the same approval counts once, and keeps its first instant")
  func once() {
    var log = ApprovalLog()
    log.record("001-login", at: start)
    log.record("001-login", at: start + .seconds(3))
    log.record("001-login", at: start + .seconds(59))
    #expect(log.last == RecordedApproval(feature: "001-login", at: start))
  }

  @Test("after 60 s the same feature counts again")
  func again() {
    var log = ApprovalLog()
    log.record("001-login", at: start)
    log.record("001-login", at: start + .seconds(60))
    #expect(log.last == RecordedApproval(feature: "001-login", at: start + .seconds(60)))
  }

  @Test("another feature counts at once, also one whose accent is written in another way")
  func anotherFeature() {
    var log = ApprovalLog()
    log.record("caf\u{E9}", at: start)
    log.record("cafe\u{301}", at: start + .seconds(1))
    #expect(log.last?.at == start + .seconds(1))
    log.record("002-pago", at: start + .seconds(2))
    #expect(log.last == RecordedApproval(feature: "002-pago", at: start + .seconds(2)))
  }

  @Test("a change of project empties it")
  func reset() {
    var log = ApprovalLog()
    log.record("001-login", at: start)
    log.reset()
    #expect(log.last == nil)
    log.record("001-login", at: start + .seconds(1))
    #expect(log.last?.at == start + .seconds(1))
  }
}

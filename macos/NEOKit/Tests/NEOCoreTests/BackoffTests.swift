import Testing

@testable import NEOCore

/// Spec 002 data-model.md (*Backoff*), research W5.
struct BackoffTests {
  @Test("the defaults are 1 s, 300 s and 60 s")
  func defaults() {
    let backoff = Backoff()
    #expect(backoff.initial == .seconds(1))
    #expect(backoff.maximum == .seconds(300))
    #expect(backoff.resetAfter == .seconds(60))
    #expect(backoff.failures == 0)
  }

  @Test("consecutive failures double the delay up to 300 s")
  func doubling() {
    var backoff = Backoff()
    let delays = (0..<11).map { _ in backoff.nextDelay(ranFor: .zero) }
    #expect(delays == [1, 2, 4, 8, 16, 32, 64, 128, 256, 300, 300].map { Duration.seconds($0) })
    #expect(backoff.failures == 11)
  }

  @Test("a session of 60 s or more resets the delay; 59.9 s does not")
  func reset() {
    var backoff = Backoff()
    _ = backoff.nextDelay(ranFor: .zero)
    _ = backoff.nextDelay(ranFor: .zero)
    _ = backoff.nextDelay(ranFor: .zero)
    #expect(backoff.failures == 3)
    #expect(backoff.nextDelay(ranFor: .milliseconds(59_900)) == .seconds(8))
    #expect(backoff.failures == 4)
    #expect(backoff.nextDelay(ranFor: .seconds(60)) == .seconds(1))
    #expect(backoff.failures == 1)
    #expect(backoff.nextDelay(ranFor: .seconds(600)) == .seconds(1))
    #expect(backoff.nextDelay(ranFor: .zero) == .seconds(2))
  }

  @Test("injected values in milliseconds work the same way")
  func injected() {
    var backoff = Backoff(
      initial: .milliseconds(50), maximum: .milliseconds(150), resetAfter: .milliseconds(500))
    #expect(backoff.nextDelay(ranFor: .zero) == .milliseconds(50))
    #expect(backoff.nextDelay(ranFor: .zero) == .milliseconds(100))
    #expect(backoff.nextDelay(ranFor: .zero) == .milliseconds(150))
    #expect(backoff.nextDelay(ranFor: .zero) == .milliseconds(150))
    #expect(backoff.nextDelay(ranFor: .milliseconds(500)) == .milliseconds(50))
  }

  @Test("reset() clears the failures")
  func explicitReset() {
    var backoff = Backoff()
    _ = backoff.nextDelay(ranFor: .zero)
    backoff.reset()
    #expect(backoff.failures == 0)
    #expect(backoff.nextDelay(ranFor: .zero) == .seconds(1))
  }
}

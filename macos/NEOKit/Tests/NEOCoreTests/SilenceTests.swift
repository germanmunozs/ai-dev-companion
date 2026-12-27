import Foundation
import Testing

@testable import NEOCore

/// Spec 007 data-model.md (*Silence*), research N7.
struct SilenceTests {
  private let now = Date(timeIntervalSince1970: 1_800_000_000)

  @Test("it exists only while now < until <= now + 1 h")
  func limits() {
    for (seconds, exists) in [
      (-3600, false), (-1, false), (0, false), (0.001, true), (1800, true), (3600, true),
      (3600.001, false), (7200, false), (.infinity, false), (-.infinity, false), (.nan, false),
    ] as [(Double, Bool)] {
      let until = now.addingTimeInterval(seconds)
      #expect((Silence(until: until, now: now) != nil) == exists, "\(seconds)")
    }
    #expect(Silence(until: .distantFuture, now: now) == nil)
    #expect(Silence(until: now + 60, now: now)?.until == now + 60)
  }

  @Test("a new one lasts one hour, and ends if the clock goes back")
  func starting() {
    let silence = Silence(startingAt: now)
    #expect(silence.until == now + 3600)
    #expect(Silence(until: silence.until, now: now) == silence)
    #expect(Silence(until: silence.until, now: now + 3599) == silence)
    #expect(Silence(until: silence.until, now: now + 3600) == nil)
    #expect(Silence(until: silence.until, now: now - 1) == nil)
  }
}

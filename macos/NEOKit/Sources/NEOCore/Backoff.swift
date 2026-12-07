/// The delay before restarting a failed live process (spec 002 data-model.md, *Backoff*; research W5):
/// `initial`, doubled per consecutive failure, at most `maximum`; a session that ran `resetAfter`
/// without failing starts again from `initial`.
public struct Backoff: Sendable, Equatable {
  public let initial: Duration
  public let maximum: Duration
  public let resetAfter: Duration
  /// Consecutive failures counted so far.
  public private(set) var failures = 0

  public init(
    initial: Duration = .seconds(1), maximum: Duration = .seconds(300),
    resetAfter: Duration = .seconds(60)
  ) {
    self.initial = initial
    self.maximum = maximum
    self.resetAfter = resetAfter
  }

  /// The delay after a session that ran for `ranFor` and then failed.
  public mutating func nextDelay(ranFor: Duration) -> Duration {
    if ranFor >= resetAfter { failures = 0 }
    var delay = initial
    for _ in 0..<failures where delay < maximum {
      delay *= 2
    }
    failures += 1
    return min(delay, maximum)
  }

  public mutating func reset() {
    failures = 0
  }
}

import Foundation

/// A quiet hour of notifications (spec 007 data-model.md, *Silence*). It has no timer: whoever needs it
/// asks again with the current time.
public struct Silence: Sendable, Equatable {
  public static let duration: TimeInterval = 3600

  public let until: Date

  public init(startingAt now: Date) {
    until = now.addingTimeInterval(Self.duration)
  }

  /// Nil unless `now < until <= now + 1 h`: a wrong clock or a damaged value never silences for longer.
  public init?(until: Date, now: Date) {
    guard now < until, until <= now.addingTimeInterval(Self.duration) else { return nil }
    self.until = until
  }
}

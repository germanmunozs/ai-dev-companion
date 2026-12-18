import Foundation

/// FR-009, research R5: only one NEO runs. Of several instances, the one launched first stays; at the
/// same instant, the one with the lower process identifier stays. A missing launch date counts as the
/// latest, so exactly one instance survives.
enum SingleInstance {
  struct Instance: Sendable, Equatable {
    var launchDate: Date?
    var processIdentifier: pid_t
  }

  /// Whether `own` must quit because another instance in `others` takes precedence. Entries with
  /// `own`'s process identifier are ignored, so `others` may include `own`.
  static func shouldQuit(own: Instance, others: [Instance]) -> Bool {
    others.contains { other in
      other.processIdentifier != own.processIdentifier && takesPrecedence(other, over: own)
    }
  }

  private static func takesPrecedence(_ first: Instance, over second: Instance) -> Bool {
    let firstDate = first.launchDate ?? .distantFuture
    let secondDate = second.launchDate ?? .distantFuture
    if firstDate != secondDate {
      return firstDate < secondDate
    }
    return first.processIdentifier < second.processIdentifier
  }
}

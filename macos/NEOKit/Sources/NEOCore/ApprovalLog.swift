/// The last approval ai-dev recorded in the current project. NEO can learn of the same one twice, from the
/// command it ran and from the live updates, in any order: it counts once (spec 008 research H6, FR-016).
public struct ApprovalLog: Sendable, Equatable {
  /// `approved` is final, so the same feature again within this time is the same approval.
  static let sameApproval: Duration = .seconds(60)

  public private(set) var last: RecordedApproval?

  public init() {}

  public mutating func record(_ feature: String, at instant: ContinuousClock.Instant) {
    if let last, last.feature.utf8.elementsEqual(feature.utf8),
      instant - last.at < Self.sameApproval
    {
      return
    }
    last = RecordedApproval(feature: feature, at: instant)
  }

  /// For a change of project.
  public mutating func reset() { last = nil }
}

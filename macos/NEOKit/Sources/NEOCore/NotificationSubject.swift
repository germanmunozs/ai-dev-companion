/// What a notification is about (spec 007 data-model.md, *NotificationSubject*). It travels inside the
/// notification and comes back with the click.
public enum NotificationSubject: Sendable, Equatable {
  /// Features that started waiting for a review, at least one, in ai-dev's order.
  case reviews(project: String, features: [String])
  case agentRunFailed(project: String)

  private enum Key {
    static let kind = "kind"
    static let project = "project"
    static let features = "features"
  }

  private enum Kind: String {
    case reviews
    case agentRunFailed
  }

  /// The absolute path of the project.
  public var project: String {
    switch self {
    case .reviews(let project, _), .agentRunFailed(let project): project
    }
  }

  /// Only values that a property list can hold.
  public var userInfo: [String: any Sendable] {
    switch self {
    case .reviews(let project, let features):
      [Key.kind: Kind.reviews.rawValue, Key.project: project, Key.features: features]
    case .agentRunFailed(let project):
      [Key.kind: Kind.agentRunFailed.rawValue, Key.project: project]
    }
  }

  /// Nil for anything incomplete or of another type.
  public init?(userInfo: [AnyHashable: Any]) {
    guard let kind = (userInfo[Key.kind] as? String).flatMap(Kind.init),
      let project = userInfo[Key.project] as? String
    else { return nil }
    switch kind {
    case .reviews:
      guard let features = userInfo[Key.features] as? [String], !features.isEmpty else {
        return nil
      }
      self = .reviews(project: project, features: features)
    case .agentRunFailed:
      self = .agentRunFailed(project: project)
    }
  }
}

/// What NEO observes, from its preferences (data-model.md, *ObservationTarget*).
public struct ObservationTarget: Sendable, Equatable {
  public var projectPath: String?
  public var featureID: String?

  public init(projectPath: String?, featureID: String?) {
    self.projectPath = projectPath
    self.featureID = featureID
  }

  /// Both values when chosen: an empty or missing value means nothing is chosen. The feature id is
  /// passed to ai-dev unchanged.
  public var chosen: (projectPath: String, featureID: String)? {
    guard let projectPath, !projectPath.isEmpty, let featureID, !featureID.isEmpty else {
      return nil
    }
    return (projectPath, featureID)
  }
}

/// What one refresh learned; the first failing step ends the refresh (data-model.md, *Observation*).
/// Named `ObservationResult` because a type named `Observation` hides Swift's `Observation` module,
/// which the `@Observable` macro expands into.
public enum ObservationResult: Sendable, Equatable {
  // Target
  case nothingChosen
  case projectFolderMissing
  // Locate
  case aiDevNotFound
  /// The ai-dev path set by hand is missing, not a regular file or not executable (spec 002 FR-014).
  case manualAIDevUnusable(path: String)
  // Version
  case versionUnreadable
  case versionTooOld(found: String)
  // Query
  case queried(featureID: String, QueryResult)
}

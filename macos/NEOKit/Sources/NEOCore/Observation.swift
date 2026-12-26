/// What NEO observes, from its preferences (data-model.md, *ObservationTarget*).
public struct ObservationTarget: Sendable, Equatable {
  public var projectPath: String?
  public var featureID: String?

  public init(projectPath: String?, featureID: String?) {
    self.projectPath = projectPath
    self.featureID = featureID
  }

  /// The project's path when one is chosen; missing or empty means none. Only the project decides
  /// what is observed (spec 006 research P3).
  public var chosenProject: String? {
    guard let projectPath, !projectPath.isEmpty else { return nil }
    return projectPath
  }

  /// The chosen feature's id, as stored; missing or empty means none.
  public var chosenFeature: String? {
    guard let featureID, !featureID.isEmpty else { return nil }
    return featureID
  }
}

/// What one refresh learned; the first failing step ends the refresh (data-model.md, *Observation*).
/// Named `ObservationResult` because a type named `Observation` hides Swift's `Observation` module,
/// which the `@Observable` macro expands into.
public enum ObservationResult: Sendable, Equatable {
  // Target
  /// No project is chosen.
  case nothingChosen
  case projectFolderMissing
  // Locate
  case aiDevNotFound
  /// The ai-dev path set by hand is missing, not a regular file or not executable (spec 002 FR-014).
  case manualAIDevUnusable(path: String)
  // Version
  case versionUnreadable
  case versionTooOld(found: String)
  // Read
  /// The whole project, from a poll or a live event (spec 006 research P1).
  case project(ProjectSnapshot)
  /// The read gave nothing NEO can trust.
  case projectFailed(ReadFailure)
  /// ai-dev answered that it cannot read the project; `detail` is its text, verbatim.
  case projectUnreadable(detail: String?)
}

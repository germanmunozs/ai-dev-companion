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
  case queried(featureID: String, FeatureReads)
}

/// What NEO read about the chosen feature (spec 004 data-model.md, *FeatureReads*). A poll and the
/// live path both produce it.
public struct FeatureReads: Sendable, Equatable {
  /// The workflow state read (spec 001).
  public var state: QueryResult
  /// `workflow next` or the watch `next`; nil when not read, because the state read failed.
  public var next: ReadResult<NextStepReport>?
  /// `doctor` or the watch `environment`; nil when not read.
  public var environment: ReadResult<EnvironmentReport>?

  public init(
    state: QueryResult,
    next: ReadResult<NextStepReport>? = nil,
    environment: ReadResult<EnvironmentReport>? = nil
  ) {
    self.state = state
    self.next = next
    self.environment = environment
  }
}

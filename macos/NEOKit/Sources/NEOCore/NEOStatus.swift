/// NEO's state as the prototype knows it: a subset of the nine states of `CLAUDE.md` §5. The other six
/// arrive with the state engine of ANP-21.
public enum NEOState: Sendable, Equatable {
  /// The observed feature is `implemented` and waits for a human review.
  case awaitingReview
  /// The observed feature is in any other workflow state; nothing needs attention.
  case idle
  /// The state cannot be read; the status carries an `UnknownReason`.
  case unknown
}

/// Why NEO's state is `unknown` (data-model.md, *UnknownReason*). The user-facing texts live in the app
/// target; this module holds no user-facing text.
public enum UnknownReason: Sendable, Equatable {
  /// No project or no feature has been chosen.
  case nothingChosen
  /// The chosen project folder does not exist or is not a directory.
  case projectFolderMissing
  /// No ai-dev executable was found.
  case aiDevNotFound
  /// The ai-dev path set by hand cannot be used; `path` is the stored path verbatim (spec 002 FR-014).
  case manualAIDevUnusable(path: String)
  /// ai-dev is older than v0.4.0; `found` is ai-dev's `version` string verbatim.
  case aiDevTooOld(found: String)
  /// The version report is missing, invalid or unparseable, or the version run failed or timed out.
  case aiDevVersionUnreadable
  /// ai-dev reported `feature_unknown` for the feature `id`.
  case featureUnknown(id: String)
  /// ai-dev reported `state_invalid` for the feature `id`.
  case stateInvalid(id: String)
  /// ai-dev exited with code 2, or the query failed to start (`-1`).
  case aiDevFailed(exitCode: Int32)
  /// The output is undecodable, inconsistent with the exit code, over the size cap, or came with any
  /// other exit code.
  case unreadableOutput
  /// ai-dev did not answer within the timeout.
  case timedOut
}

/// What NEO shows: the output of the state engine.
public struct NEOStatus: Sendable, Equatable {
  public var state: NEOState
  /// The observed feature's id, when one is known.
  public var featureID: String?
  /// ai-dev's workflow state token, shown verbatim.
  public var workflowState: String?
  /// Set only when `state` is `unknown`.
  public var reason: UnknownReason?

  public init(
    state: NEOState,
    featureID: String? = nil,
    workflowState: String? = nil,
    reason: UnknownReason? = nil
  ) {
    self.state = state
    self.featureID = featureID
    self.workflowState = workflowState
    self.reason = reason
  }

  /// The status before anything has been chosen or read.
  public static let initial = NEOStatus(state: .unknown, reason: .nothingChosen)
}

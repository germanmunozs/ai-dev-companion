/// NEO's nine states of `CLAUDE.md` §5, in priority order, plus Desconocida (spec 004 data-model.md,
/// *NEOState*; contracts/state-map.md).
public enum NEOState: Sendable, Equatable, CaseIterable {
  /// Preocupada: an agent run failed (engine only until ANP-24).
  case worried
  /// Esperando revisión: a feature of the project is `implemented` and waits for a human review.
  case awaitingReview
  /// Sugerente: the next step is the user's; the status carries the activity.
  case suggesting
  /// Trabajando: an agent run is in progress (engine only until ANP-24).
  case working
  /// Indispuesta: a doctor check that counts fails; the status carries its name.
  case unwell
  /// Satisfecha: an agent run succeeded less than 10 s ago (engine only until ANP-24).
  case satisfied
  /// Celebración: a human approval was recorded less than 10 s ago.
  case celebrating
  /// Reposo: nothing needs attention.
  case idle
  /// Desconocida: the state cannot be read; the status carries an `UnknownReason`.
  case unknown
}

/// ai-dev text that explains a state, shown verbatim through `PlainText` (spec 004 data-model.md,
/// *StateDetail*).
public enum StateDetail: Sendable, Equatable {
  /// The activity `workflow next` recommends.
  case suggesting(activity: String)
  /// The name of the first doctor check that counts.
  case unwell(checkName: String)
}

/// Why NEO's state is `unknown` (data-model.md, *UnknownReason*). The user-facing texts live in the app
/// target; this module holds no user-facing text.
public enum UnknownReason: Sendable, Equatable {
  /// No project has been chosen.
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
  /// ai-dev exited with code 2, or the read failed to start (`-1`).
  case aiDevFailed(exitCode: Int32)
  /// The output is undecodable, inconsistent with the exit code, over the size cap, or came with any
  /// other exit code.
  case unreadableOutput
  /// ai-dev did not answer within the timeout.
  case timedOut
  /// ai-dev answered that it cannot read the project; `detail` is its text, verbatim.
  case projectUnreadable(detail: String?)
}

/// What NEO shows: the output of the state engine.
public struct NEOStatus: Sendable, Equatable {
  public var state: NEOState
  /// The feature the status is about; nil for the project's own states.
  public var featureID: String?
  /// That feature's workflow state token, shown verbatim.
  public var workflowState: String?
  /// Set only when `state` is `unknown`.
  public var reason: UnknownReason?
  /// Set for Sugerente and Indispuesta.
  public var detail: StateDetail?
  /// How many more features share the state (Esperando revisión, and an unreadable feature).
  public var others: Int
  /// When an active moment ends, even if a higher state hides it; nil when none is active.
  public var changesAt: ContinuousClock.Instant?

  public init(
    state: NEOState,
    featureID: String? = nil,
    workflowState: String? = nil,
    reason: UnknownReason? = nil,
    detail: StateDetail? = nil,
    others: Int = 0,
    changesAt: ContinuousClock.Instant? = nil
  ) {
    self.state = state
    self.featureID = featureID
    self.workflowState = workflowState
    self.reason = reason
    self.detail = detail
    self.others = others
    self.changesAt = changesAt
  }

  /// The status before anything has been chosen or read.
  public static let initial = NEOStatus(state: .unknown, reason: .nothingChosen)
}

/// What one event means for the observed feature (spec 002 data-model.md, *LiveSession*).
public enum LiveStep: Sendable, Equatable {
  /// The observed feature's state, to publish with the session's `next` and `environment`.
  /// `recordedApproval` is true only for a `workflow_state_changed` of the observed feature to
  /// `approved` whose `human_gate` decision is `approval` (CLAUDE.md §3 rule 4, spec 004 research E8).
  case state(FeatureState, recordedApproval: Bool = false)
  /// Nothing to publish.
  case nothing
  /// `watch_stopped`, with ai-dev's `detail` and `remedy` verbatim.
  case ended(StopReason, String?, String?)
  /// The first event is not a `snapshot` or `watch_stopped` with `seq` 1, a `seq` gap or repeat other
  /// than a newer `snapshot`, or an event after the end.
  case protocolError
}

/// The pure state machine of one `ai-dev watch` session for one feature id (spec 002 research W4,
/// contracts/ai-dev-watch-consumption.md *Sequence rules*).
public struct LiveSession: Sendable, Equatable {
  public enum Phase: Sendable, Equatable {
    case awaitingFirst
    case live
    /// After `resync_required`: only a `snapshot` with a greater `seq` or a `watch_stopped` counts.
    case awaitingSnapshot
    case ended
  }

  public let featureID: String
  /// The greatest `seq` seen; nil before the first event.
  public private(set) var lastSeq: Int?
  public private(set) var phase: Phase = .awaitingFirst
  /// The observed feature's last state; nil before the first snapshot.
  public private(set) var state: FeatureState?
  /// The observed feature's next step; nil before the first snapshot and while the feature is unknown
  /// to the watch (spec 004 research E5).
  public private(set) var next: NextStepReport?
  /// The project's environment; nil before the first snapshot.
  public private(set) var environment: EnvironmentReport?

  public init(featureID: String) {
    self.featureID = featureID
  }

  public mutating func apply(_ event: WatchEvent) -> LiveStep {
    switch phase {
    case .ended:
      return .protocolError
    case .awaitingFirst:
      guard event.seq == 1 else { return end(.protocolError) }
      lastSeq = 1
      switch event.kind {
      case .snapshot(let features, let environment):
        phase = .live
        return adopt(features, environment)
      case .watchStopped(let reason, let detail, let remedy):
        return end(.ended(reason, detail, remedy))
      default:
        return end(.protocolError)
      }
    case .awaitingSnapshot:
      if case .watchStopped(let reason, let detail, let remedy) = event.kind {
        return end(.ended(reason, detail, remedy))
      }
      let seen = lastSeq ?? 0
      lastSeq = max(seen, event.seq)
      guard case .snapshot(let features, let environment) = event.kind, event.seq > seen else {
        return .nothing
      }
      phase = .live
      return adopt(features, environment)
    case .live:
      if case .watchStopped(let reason, let detail, let remedy) = event.kind {
        return end(.ended(reason, detail, remedy))
      }
      guard let lastSeq, event.seq == lastSeq + 1 else {
        // A snapshot after a gap is a full state: apply it. Any other gap, or a repeat, ends the session:
        // ai-dev does not know NEO missed an event and may never send another snapshot, so NEO restarts
        // and reads the state at once (code review G9, owner's decision of 2026-12-07).
        if case .snapshot(let features, let environment) = event.kind, event.seq > (lastSeq ?? 0) {
          self.lastSeq = event.seq
          return adopt(features, environment)
        }
        return end(.protocolError)
      }
      self.lastSeq = event.seq
      switch event.kind {
      case .snapshot(let features, let environment):
        return adopt(features, environment)
      case .workflowStateChanged(let feature, let newState, let humanGate):
        guard feature == featureID else { return .nothing }
        state = newState
        let approval = newState == .stateReported(.approved) && humanGate == .approval
        return .state(newState, recordedApproval: approval)
      case .featureAdded(let feature, let added):
        guard feature == featureID else { return .nothing }
        next = added.next
        return publish(added.state)
      case .featureRemoved(let feature):
        guard feature == featureID else { return .nothing }
        next = nil
        return publish(.featureUnknown)
      case .nextStepChanged(let feature, let newNext):
        guard feature == featureID, let state else { return .nothing }
        next = newNext
        return .state(state)
      case .environmentChanged(let newEnvironment):
        // The environment is the project's, so it matters whatever feature is observed.
        environment = newEnvironment
        return .state(state ?? .featureUnknown)
      case .resyncRequired:
        phase = .awaitingSnapshot
        return .nothing
      case .heartbeat, .other, .watchStopped:
        return .nothing
      }
    }
  }

  /// A full snapshot: the observed feature's state and next step (or unknown and none), and the
  /// environment.
  private mutating func adopt(_ features: [String: WatchFeature], _ environment: EnvironmentReport)
    -> LiveStep
  {
    self.environment = environment
    let feature = features[featureID]
    next = feature?.next
    return publish(feature?.state ?? .featureUnknown)
  }

  private mutating func publish(_ newState: FeatureState) -> LiveStep {
    state = newState
    return .state(newState)
  }

  private mutating func end(_ step: LiveStep) -> LiveStep {
    phase = .ended
    return step
  }
}

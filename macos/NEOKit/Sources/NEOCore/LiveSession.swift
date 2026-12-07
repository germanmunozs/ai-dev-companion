/// What one event means for the observed feature (spec 002 data-model.md, *LiveSession*).
public enum LiveStep: Sendable, Equatable {
  /// The observed feature's state, to publish.
  case state(FeatureState)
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
      case .snapshot(let features):
        phase = .live
        return .state(features[featureID] ?? .featureUnknown)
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
      guard case .snapshot(let features) = event.kind, event.seq > seen else { return .nothing }
      phase = .live
      return .state(features[featureID] ?? .featureUnknown)
    case .live:
      if case .watchStopped(let reason, let detail, let remedy) = event.kind {
        return end(.ended(reason, detail, remedy))
      }
      guard let lastSeq, event.seq == lastSeq + 1 else {
        // A snapshot after a gap is a full state: apply it. Any other gap, or a repeat, ends the session:
        // ai-dev does not know NEO missed an event and may never send another snapshot, so NEO restarts
        // and reads the state at once (code review G9, owner's decision of 2026-12-07).
        if case .snapshot(let features) = event.kind, event.seq > (lastSeq ?? 0) {
          self.lastSeq = event.seq
          return .state(features[featureID] ?? .featureUnknown)
        }
        return end(.protocolError)
      }
      self.lastSeq = event.seq
      switch event.kind {
      case .snapshot(let features):
        return .state(features[featureID] ?? .featureUnknown)
      case .workflowStateChanged(let feature, let state), .featureAdded(let feature, let state):
        return feature == featureID ? .state(state) : .nothing
      case .featureRemoved(let feature):
        return feature == featureID ? .state(.featureUnknown) : .nothing
      case .resyncRequired:
        phase = .awaitingSnapshot
        return .nothing
      case .heartbeat, .other, .watchStopped:
        return .nothing
      }
    }
  }

  private mutating func end(_ step: LiveStep) -> LiveStep {
    phase = .ended
    return step
  }
}

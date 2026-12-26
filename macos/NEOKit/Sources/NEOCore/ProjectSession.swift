/// What one event means for the project (spec 006 data-model.md, *ProjectSession*).
public enum ProjectStep: Sendable, Equatable {
  /// The project after the event. `approvedFeature` is set only for a `workflow_state_changed` to
  /// `approved` whose `human_gate` decision is `approval` (CLAUDE.md §3 rule 4).
  case changed(ProjectSnapshot, approvedFeature: String? = nil)
  /// Nothing to publish.
  case nothing
  /// `watch_stopped`, with ai-dev's `detail` and `remedy` verbatim.
  case ended(StopReason, String?, String?)
  /// The first event is not a `snapshot` or `watch_stopped` with `seq` 1, a `seq` gap or repeat other
  /// than a newer `snapshot`, a change of a feature the project does not have, or an event after the
  /// end.
  case protocolError
}

/// The pure state machine of one `ai-dev watch` session for a whole project (spec 002 research W4 and
/// contracts/ai-dev-watch-consumption.md *Sequence rules*; spec 006 data-model.md).
public struct ProjectSession: Sendable, Equatable {
  public enum Phase: Sendable, Equatable {
    case awaitingFirst
    case live
    /// After `resync_required`: only a `snapshot` with a greater `seq` or a `watch_stopped` counts.
    case awaitingSnapshot
    case ended
  }

  /// The greatest `seq` seen; nil before the first event.
  public private(set) var lastSeq: Int?
  public private(set) var phase: Phase = .awaitingFirst
  /// The project as of the last event; nil before the first snapshot.
  public private(set) var project: ProjectSnapshot?

  public init() {}

  public mutating func apply(_ event: WatchEvent) -> ProjectStep {
    switch phase {
    case .ended:
      return .protocolError
    case .awaitingFirst:
      guard event.seq == 1 else { return end(.protocolError) }
      lastSeq = 1
      switch event.kind {
      case .snapshot(let snapshot):
        phase = .live
        return adopt(snapshot)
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
      guard case .snapshot(let snapshot) = event.kind, event.seq > seen else {
        return .nothing
      }
      phase = .live
      return adopt(snapshot)
    case .live:
      if case .watchStopped(let reason, let detail, let remedy) = event.kind {
        return end(.ended(reason, detail, remedy))
      }
      guard let lastSeq, event.seq == lastSeq + 1 else {
        // A snapshot after a gap is a full state: apply it. Any other gap, or a repeat, ends the session:
        // ai-dev does not know NEO missed an event and may never send another snapshot, so NEO restarts
        // and reads the state at once (code review G9, owner's decision of 2026-12-07).
        if case .snapshot(let snapshot) = event.kind, event.seq > (lastSeq ?? 0) {
          self.lastSeq = event.seq
          return adopt(snapshot)
        }
        return end(.protocolError)
      }
      self.lastSeq = event.seq
      switch event.kind {
      case .snapshot(let snapshot):
        return adopt(snapshot)
      case .workflowStateChanged(let feature, let state, let humanGate):
        let approved = state == .stateReported(.approved) && humanGate == .approval
        return change(feature, approvedFeature: approved ? feature : nil) { $0.state = state }
      case .nextStepChanged(let feature, let next):
        return change(feature) { $0.next = next }
      case .artifactsChanged(let feature, let artifacts):
        return change(feature) { $0.artifacts = artifacts }
      case .featureAdded(let feature):
        return update { $0.insert(feature) }
      case .featureRemoved(let feature):
        return update { $0.remove(feature) }
      case .agentsConfigChanged(let setup):
        return update { $0.setup = setup }
      case .environmentChanged(let environment):
        return update { $0.environment = environment }
      case .resyncRequired:
        phase = .awaitingSnapshot
        return .nothing
      case .heartbeat, .other, .watchStopped:
        return .nothing
      }
    }
  }

  private mutating func adopt(_ snapshot: ProjectSnapshot) -> ProjectStep {
    project = snapshot
    return .changed(snapshot)
  }

  private mutating func update(_ transform: (inout ProjectSnapshot) -> Void) -> ProjectStep {
    guard var project else { return end(.protocolError) }
    transform(&project)
    return adopt(project)
  }

  /// Changes one feature. An id the project does not have means that what NEO holds is not what
  /// ai-dev holds, so the session ends and NEO reads everything again.
  private mutating func change(
    _ id: String, approvedFeature: String? = nil, _ transform: (inout ProjectFeature) -> Void
  ) -> ProjectStep {
    guard var project, project.change(id, transform) else { return end(.protocolError) }
    self.project = project
    return .changed(project, approvedFeature: approvedFeature)
  }

  private mutating func end(_ step: ProjectStep) -> ProjectStep {
    phase = .ended
    return step
  }
}

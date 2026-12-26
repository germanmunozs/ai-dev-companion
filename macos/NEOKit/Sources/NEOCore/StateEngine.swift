/// The pure state engine: the priority map of spec 006 contracts/state-map.md, for a whole project. It
/// holds no clock; `inputs.now` comes from the caller.
public enum StateEngine {
  /// How long a moment (Satisfecha, Celebración) lasts.
  public static let momentDuration: Duration = .seconds(10)

  /// The workflow states in which the next step is the user's (spec 004, "Next step is the user's").
  private static let suggestingStates: Set<WorkflowState> = [.draft, .specified, .planned, .tasked]

  public static func status(for inputs: EngineInputs) -> NEOStatus {
    var status = decide(inputs)
    status.changesAt = changesAt(inputs)
    return status
  }

  /// The rules of the contract in order; the first that matches decides.
  private static func decide(_ inputs: EngineInputs) -> NEOStatus {
    let project: ProjectSnapshot
    switch inputs.observation {
    case .project(let read): project = read
    case .nothingChosen: return unknown(.nothingChosen)
    case .projectFolderMissing: return unknown(.projectFolderMissing)
    case .aiDevNotFound: return unknown(.aiDevNotFound)
    case .manualAIDevUnusable(let path): return unknown(.manualAIDevUnusable(path: path))
    case .versionUnreadable: return unknown(.aiDevVersionUnreadable)
    case .versionTooOld(let found): return unknown(.aiDevTooOld(found: found))
    case .projectUnreadable(let detail): return unknown(.projectUnreadable(detail: detail))
    case .projectFailed(.exit2): return unknown(.aiDevFailed(exitCode: 2))
    case .projectFailed(.launchFailed): return unknown(.aiDevFailed(exitCode: -1))
    case .projectFailed(.unreadable): return unknown(.unreadableOutput)
    case .projectFailed(.timedOut): return unknown(.timedOut)
    }
    let chosen = inputs.chosenFeature.flatMap(project.feature)

    /// A state about the chosen feature, or about the project when there is none.
    func shown(_ state: NEOState, _ detail: StateDetail? = nil) -> NEOStatus {
      NEOStatus(
        state: state, featureID: chosen?.id ?? inputs.chosenFeature,
        workflowState: chosen.flatMap(token), detail: detail)
    }

    if case .ended(let outcome, _) = inputs.agentRun, outcome != .succeeded {
      return shown(.worried)
    }
    let waiting = project.features.filter { $0.state == .stateReported(.implemented) }
    if let named = named(waiting, chosen: chosen) {
      return NEOStatus(
        state: .awaitingReview, featureID: named.id, workflowState: token(named),
        others: waiting.count - 1)
    }
    if let status = unreadable(project, chosen: chosen, chosenID: inputs.chosenFeature) {
      return status
    }
    if let chosen, case .stateReported(let state) = chosen.state,
      suggestingStates.contains(state),
      case .stepRecommended(let nextState, let activity) = chosen.next.outcome, nextState == state
    {
      return shown(.suggesting, .suggesting(activity: activity))
    }
    if inputs.agentRun == .running { return shown(.working) }
    if let failing = project.environment.firstCountingFailure {
      return NEOStatus(state: .unwell, detail: .unwell(checkName: failing.name))
    }
    if let end = satisfactionEnd(inputs), inputs.now < end { return shown(.satisfied) }
    if let end = celebrationEnd(inputs), inputs.now < end,
      let approved = inputs.approval.flatMap({ project.feature($0.feature) })
    {
      return NEOStatus(
        state: .celebrating, featureID: approved.id, workflowState: token(approved))
    }
    return shown(.idle)
  }

  /// Rule 4: a feature ai-dev cannot read, or a chosen one the project does not have.
  private static func unreadable(
    _ project: ProjectSnapshot, chosen: ProjectFeature?, chosenID: String?
  ) -> NEOStatus? {
    let features = project.features.filter(\.isUnreadable)
    if let chosenID, chosen == nil {
      return NEOStatus(
        state: .unknown, featureID: chosenID, reason: .featureUnknown(id: chosenID),
        others: features.count)
    }
    guard let named = named(features, chosen: chosen) else { return nil }
    return NEOStatus(
      state: .unknown, featureID: named.id,
      reason: named.state == .stateInvalid
        ? .stateInvalid(id: named.id) : .featureUnknown(id: named.id),
      others: features.count - 1)
  }

  /// The chosen feature if it is one of `features`, otherwise the first.
  private static func named(_ features: [ProjectFeature], chosen: ProjectFeature?)
    -> ProjectFeature?
  {
    if let chosen, features.contains(chosen) { return chosen }
    return features.first
  }

  private static func token(_ feature: ProjectFeature) -> String? {
    guard case .stateReported(let state) = feature.state else { return nil }
    return state.token
  }

  private static func satisfactionEnd(_ inputs: EngineInputs) -> ContinuousClock.Instant? {
    guard case .ended(.succeeded, let at) = inputs.agentRun else { return nil }
    return at + momentDuration
  }

  /// Nil once the approved feature has left the project.
  private static func celebrationEnd(_ inputs: EngineInputs) -> ContinuousClock.Instant? {
    guard let approval = inputs.approval else { return nil }
    if case .project(let project) = inputs.observation, project.feature(approval.feature) == nil {
      return nil
    }
    return approval.at + momentDuration
  }

  /// The earliest end of an active moment, whichever state wins; nil when none is active.
  private static func changesAt(_ inputs: EngineInputs) -> ContinuousClock.Instant? {
    [satisfactionEnd(inputs), celebrationEnd(inputs)]
      .compactMap { $0 }
      .filter { inputs.now < $0 }
      .min()
  }

  private static func unknown(_ reason: UnknownReason) -> NEOStatus {
    NEOStatus(state: .unknown, reason: reason)
  }
}

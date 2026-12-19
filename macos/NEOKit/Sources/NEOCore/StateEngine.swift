/// The pure state engine: the priority map of spec 004 contracts/state-map.md. It holds no clock;
/// `inputs.now` comes from the caller (research E7).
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

  /// The rules of contracts/state-map.md in order; the first that matches decides.
  private static func decide(_ inputs: EngineInputs) -> NEOStatus {
    let id: String
    let reads: FeatureReads
    switch inputs.observation {
    case .nothingChosen:
      return unknown(.nothingChosen)
    case .projectFolderMissing:
      return unknown(.projectFolderMissing)
    case .aiDevNotFound:
      return unknown(.aiDevNotFound)
    case .manualAIDevUnusable(let path):
      return unknown(.manualAIDevUnusable(path: path))
    case .versionUnreadable:
      return unknown(.aiDevVersionUnreadable)
    case .versionTooOld(let found):
      return unknown(.aiDevTooOld(found: found))
    case .queried(let featureID, let featureReads):
      id = featureID
      reads = featureReads
    }

    // §1 Desconocida: the workflow state read first, then the next step, then the environment.
    let state: WorkflowState
    switch reads.state {
    case .report(let report):
      switch report.outcome {
      case .stateReported(let reported):
        state = reported
      case .featureUnknown:
        return unknown(.featureUnknown(id: id), featureID: id)
      case .stateInvalid:
        return unknown(.stateInvalid(id: id), featureID: id)
      }
    case .failed(let exitCode):
      return unknown(.aiDevFailed(exitCode: exitCode), featureID: id)
    case .launchFailed:
      return unknown(.aiDevFailed(exitCode: -1), featureID: id)
    case .unreadableOutput:
      return unknown(.unreadableOutput, featureID: id)
    case .timedOut:
      return unknown(.timedOut, featureID: id)
    }
    if case .failed = reads.next {
      return unknown(.nextStepUnreadable, featureID: id)
    }
    if case .failed = reads.environment {
      return unknown(.environmentUnreadable, featureID: id)
    }

    // §2 The map.
    func shown(_ neoState: NEOState, _ detail: StateDetail? = nil) -> NEOStatus {
      NEOStatus(state: neoState, featureID: id, workflowState: state.token, detail: detail)
    }
    if case .ended(.failed, _) = inputs.agentRun { return shown(.worried) }
    if case .ended(.executionFailed, _) = inputs.agentRun { return shown(.worried) }
    if state == .implemented { return shown(.awaitingReview) }
    if case .report(let next) = reads.next,
      case .stepRecommended(let nextState, let activity) = next.outcome,
      nextState == state, suggestingStates.contains(state)
    {
      return shown(.suggesting, .suggesting(activity: activity))
    }
    if inputs.agentRun == .running { return shown(.working) }
    if case .report(let environment) = reads.environment,
      let failing = environment.firstCountingFailure
    {
      return shown(.unwell, .unwell(checkName: failing.name))
    }
    if let end = satisfactionEnd(inputs), inputs.now < end { return shown(.satisfied) }
    if let end = celebrationEnd(inputs), inputs.now < end { return shown(.celebrating) }
    return shown(.idle)
  }

  private static func satisfactionEnd(_ inputs: EngineInputs) -> ContinuousClock.Instant? {
    guard case .ended(.succeeded, let at) = inputs.agentRun else { return nil }
    return at + momentDuration
  }

  private static func celebrationEnd(_ inputs: EngineInputs) -> ContinuousClock.Instant? {
    inputs.approvedAt.map { $0 + momentDuration }
  }

  /// The earliest end of an active moment, whichever state wins; nil when none is active.
  private static func changesAt(_ inputs: EngineInputs) -> ContinuousClock.Instant? {
    [satisfactionEnd(inputs), celebrationEnd(inputs)]
      .compactMap { $0 }
      .filter { inputs.now < $0 }
      .min()
  }

  private static func unknown(_ reason: UnknownReason, featureID: String? = nil) -> NEOStatus {
    NEOStatus(state: .unknown, featureID: featureID, reason: reason)
  }
}

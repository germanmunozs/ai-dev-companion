/// The pure state engine of the prototype (data-model.md, *NEOStatus*).
public enum StateEngine {
  public static func status(for observation: ObservationResult) -> NEOStatus {
    switch observation {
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
    case .queried(let id, let result):
      switch result {
      case .report(let report):
        switch report.outcome {
        case .stateReported(.implemented):
          return NEOStatus(state: .awaitingReview, featureID: id, workflowState: "implemented")
        case .stateReported(let state):
          return NEOStatus(state: .idle, featureID: id, workflowState: state.token)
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
    }
  }

  private static func unknown(_ reason: UnknownReason, featureID: String? = nil) -> NEOStatus {
    NEOStatus(state: .unknown, featureID: featureID, reason: reason)
  }
}

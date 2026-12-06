import Foundation
import NEOCore

/// NEO's status as text (contracts/ui-surface.md, *Status text*; data-model.md, *UnknownReason*;
/// FR-024). Values from ai-dev or the user pass through `PlainText.singleLine` and are inserted
/// verbatim, never translated.
struct StatusText {
  /// Menu titles are cut to this many characters (research R13).
  static let menuLimit = 60

  let bundle: Bundle

  init(bundle: Bundle = .main) {
    self.bundle = bundle
  }

  /// The full text: the VoiceOver value. Never cut.
  func full(_ status: NEOStatus) -> String {
    let id = PlainText.singleLine(status.featureID ?? "")
    switch status.state {
    case .awaitingReview:
      return format("status.awaitingReview", id)
    case .idle:
      return format("status.idle", id, PlainText.singleLine(status.workflowState ?? ""))
    case .unknown:
      return reason(status.reason ?? .nothingChosen)
    }
  }

  /// The menu's first item: the full text cut to 60 characters with "…".
  func menu(_ status: NEOStatus) -> String {
    PlainText.truncated(full(status), to: Self.menuLimit)
  }

  private func reason(_ reason: UnknownReason) -> String {
    switch reason {
    case .nothingChosen: localized("reason.nothingChosen")
    case .projectFolderMissing: localized("reason.projectFolderMissing")
    case .aiDevNotFound: localized("reason.aiDevNotFound")
    case .aiDevTooOld(let found): format("reason.aiDevTooOld", PlainText.singleLine(found))
    case .aiDevVersionUnreadable: localized("reason.aiDevVersionUnreadable")
    case .featureUnknown(let id): format("reason.featureUnknown", PlainText.singleLine(id))
    case .stateInvalid(let id): format("reason.stateInvalid", PlainText.singleLine(id))
    case .aiDevFailed(let exitCode): format("reason.aiDevFailed", String(exitCode))
    case .unreadableOutput: localized("reason.unreadableOutput")
    case .timedOut: localized("reason.timedOut")
    }
  }

  func localized(_ key: String) -> String {
    bundle.localizedString(forKey: key, value: nil, table: "Localizable")
  }

  /// Every argument is a `String` inserted with `%@`, so no value is ever read as a format.
  private func format(_ key: String, _ arguments: String...) -> String {
    String(format: localized(key), arguments: arguments.map { $0 as NSString })
  }
}

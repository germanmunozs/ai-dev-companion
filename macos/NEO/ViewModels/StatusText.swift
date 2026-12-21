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
    case .suggesting:
      let activity: String
      if case .suggesting(let value) = status.detail { activity = value } else { activity = "" }
      return format("status.suggesting", id, PlainText.singleLine(activity))
    case .celebrating:
      return format("status.celebrating", id)
    // The app cannot reach the agent states until ANP-24 (spec 004 FR-008); their texts exist so the
    // engine's whole map has one.
    case .worried:
      return format("status.worried", id)
    case .working:
      return format("status.working", id)
    case .satisfied:
      return format("status.satisfied", id)
    case .unwell:
      let name: String
      if case .unwell(let value) = status.detail { name = value } else { name = "" }
      return format("status.unwell", id, PlainText.singleLine(name))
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
    case .manualAIDevUnusable(let path):
      format("reason.manualAIDevUnusable", PlainText.singleLine(path))
    case .aiDevTooOld(let found): format("reason.aiDevTooOld", PlainText.singleLine(found))
    case .aiDevVersionUnreadable: localized("reason.aiDevVersionUnreadable")
    case .featureUnknown(let id): format("reason.featureUnknown", PlainText.singleLine(id))
    case .stateInvalid(let id): format("reason.stateInvalid", PlainText.singleLine(id))
    case .aiDevFailed(let exitCode): format("reason.aiDevFailed", String(exitCode))
    case .unreadableOutput: localized("reason.unreadableOutput")
    case .timedOut: localized("reason.timedOut")
    case .nextStepUnreadable: localized("reason.nextStepUnreadable")
    case .environmentUnreadable: localized("reason.environmentUnreadable")
    }
  }

  /// The least of ai-dev's text kept in the menu's mode line.
  static let menuDetailMinimum = 20

  /// The update mode line (spec 002 contracts/ui-surface.md, *Update mode line*). ai-dev's `detail`
  /// and `remedy` are inserted verbatim after `PlainText.singleLine`, and omitted when absent.
  func mode(_ mode: UpdateMode) -> String {
    self.mode(mode, detailLimit: nil)
  }

  /// The mode line for the menu: NEO's own text is never cut (M17, owner's option A, 2026-12-07); only
  /// ai-dev's inserted text is cut so the line fits 60 characters, keeping at least 20 of it.
  func menuMode(_ mode: UpdateMode) -> String {
    let fixed = format("mode.unavailable", "").count
    return self.mode(mode, detailLimit: max(Self.menuLimit - fixed, Self.menuDetailMinimum))
  }

  private func mode(_ mode: UpdateMode, detailLimit: Int?) -> String {
    switch mode {
    case .live: return localized("mode.live")
    case .starting: return localized("mode.starting")
    case .restarting: return localized("mode.restarting")
    case .unavailable(let detail, let remedy):
      let parts = [detail, remedy].compactMap { $0 }.map(PlainText.singleLine)
        .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
      return parts.isEmpty
        ? localized("mode.unavailableBare")
        : format(
          "mode.unavailable",
          detailLimit.map { PlainText.truncated(parts.joined(separator: " "), to: $0) }
            ?? parts.joined(separator: " "))
    case .unsupported: return localized("mode.unsupported")
    case .notRetried: return localized("mode.notRetried")
    case .off: return localized("mode.off")
    }
  }

  /// The ai-dev line of the menu (spec 002 contracts/ui-surface.md, FR-015). The path is cut in the
  /// middle to 60 characters; path and version are plain text, inserted verbatim.
  func aiDevLine(_ inUse: AIDevInUse?) -> String {
    guard let inUse else { return localized("aidev.notFound") }
    let path = PlainText.truncatedMiddle(PlainText.singleLine(inUse.path), to: Self.menuLimit)
    guard inUse.usable else { return format("aidev.manualUnusable", path) }
    let version = inUse.version.map(PlainText.singleLine) ?? localized("aidev.versionUnknown")
    switch inUse.source {
    case .automatic: return format("aidev.automatic", path, version)
    case .manual: return format("aidev.manual", path, version)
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

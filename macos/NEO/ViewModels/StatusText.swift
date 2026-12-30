import Foundation
import NEOCore

/// NEO's status as text (contracts/ui-surface.md, *Status text*; data-model.md, *UnknownReason*;
/// FR-024). Values from ai-dev or the user pass through `PlainText.singleLine` and are inserted
/// verbatim, never translated.
struct StatusText {
  /// Menu titles are cut to this many characters (research R13).
  static let menuLimit = 60

  let bundle: Bundle
  /// How times are written; tests fix both.
  let locale: Locale
  let timeZone: TimeZone

  init(
    bundle: Bundle = .main, locale: Locale = .autoupdatingCurrent,
    timeZone: TimeZone = .autoupdatingCurrent
  ) {
    self.bundle = bundle
    self.locale = locale
    self.timeZone = timeZone
  }

  /// The full text: the VoiceOver value. Never cut.
  func full(_ status: NEOStatus) -> String {
    let id = PlainText.singleLine(status.featureID ?? "")
    switch status.state {
    case .awaitingReview:
      return andMore(format("status.awaitingReview", id), status.others)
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
      // The environment is the project's: no feature is named (spec 006).
      return format("status.unwell", PlainText.singleLine(name))
    case .idle:
      if status.featureID == nil { return localized("status.idleProject") }
      return format("status.idle", id, PlainText.singleLine(status.workflowState ?? ""))
    case .unknown:
      return andMore(reason(status.reason ?? .nothingChosen), status.others)
    }
  }

  /// The menu's first item: the full text cut to 60 characters with "…".
  func menu(_ status: NEOStatus) -> String {
    PlainText.truncated(full(status), to: Self.menuLimit)
  }

  func reason(_ reason: UnknownReason) -> String {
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
    case .projectUnreadable(let detail): projectUnreadable(detail)
    }
  }

  private func projectUnreadable(_ detail: String?) -> String {
    let detail = PlainText.singleLine(detail ?? "").trimmingCharacters(in: .whitespaces)
    return detail.isEmpty
      ? localized("reason.projectUnreadable") : format("reason.projectUnreadableDetail", detail)
  }

  /// `text`, plus how many more features share the state (spec 006 FR-005).
  private func andMore(_ text: String, _ others: Int) -> String {
    others > 0 ? format("status.andMore", text, String(others)) : text
  }

  /// Characters of a feature's id kept in a notification.
  static let notificationIDLimit = 60

  struct NotificationText: Equatable {
    var title: String
    var body: String
  }

  /// A notification's text (spec 007 contracts/ui-surface.md, research N8). What is expected is in the
  /// title, so a long id never hides it.
  func notification(_ subject: NotificationSubject) -> NotificationText {
    switch subject {
    case .reviews(_, let features):
      let first = PlainText.truncatedMiddle(
        PlainText.singleLine(features.first ?? ""), to: Self.notificationIDLimit)
      return NotificationText(
        title: localized("notification.review"),
        body: features.count > 1
          ? format("notification.several", first, String(features.count - 1)) : first)
    case .agentRunFailed:
      return NotificationText(
        title: localized("notification.agentRunFailed"),
        body: localized("notification.agentRunFailed.body"))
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

  func notificationsSilenced(until date: Date) -> String {
    // `Date.FormatStyle` writes "9:00" where the region writes "09:00".
    let time = DateFormatter()
    time.locale = locale
    time.timeZone = timeZone
    time.dateStyle = .none
    time.timeStyle = .short
    return format("menu.notificationsSilenced", time.string(from: date))
  }

  /// Every argument is a `String` inserted with `%@`, so no value is ever read as a format.
  func changeShortcut(_ shortcut: String) -> String { format("menu.changeShortcut", shortcut) }
  func shortcutRefused(_ shortcut: String) -> String { format("dialog.shortcut.refused", shortcut) }

  func format(_ key: String, _ arguments: String...) -> String {
    String(format: localized(key), arguments: arguments.map { $0 as NSString })
  }
}

/// The texts of a decision (spec 008 contracts/ui-surface.md). Every value from ai-dev or the project passes
/// through `PlainText`.
extension StatusText {
  func change(_ from: WorkflowState, _ to: WorkflowState) -> String {
    "\(name(from)) → \(name(to))"
  }

  func name(_ outcome: GateReport.Outcome) -> String {
    "\(localized("gate.\(outcome.rawValue)")) (\(outcome.rawValue))"
  }

  struct ResultText: Equatable {
    var title: String
    var lines: [String]
  }

  func result(_ verdict: GateRun.Verdict) -> ResultText {
    switch verdict {
    case .applied(let report):
      return ResultText(title: localized("decision.applied"), lines: change(report))
    case .notApplied(let report):
      return ResultText(
        title: localized("decision.notApplied"),
        lines: [name(report.outcome)] + change(report)
          + report.missingArtifacts.map {
            "\(localized("panel.missingArtifact")): \(PlainText.singleLine($0))"
          })
    case .unknown:
      return ResultText(
        title: localized("decision.unknown"), lines: [localized("decision.unknown.body")])
    case .notRun:
      return ResultText(
        title: localized("decision.notRun"), lines: [localized("decision.notRun.body")])
    }
  }

  /// The states ai-dev reports, when it does.
  private func change(_ report: GateReport) -> [String] {
    guard let from = report.fromState, let to = report.target else { return [] }
    return [change(from, to)]
  }
}

import Foundation
import NEOCore
import Observation

/// One line of NEO's menu (spec 003 research M5).
enum MenuEntry: Equatable {
  case item(MenuItem)
  case separator
}

/// A menu item: plain text, enabled exactly when it has an intent.
struct MenuItem: Equatable {
  var title: String
  var intent: MenuIntent?
  var isEnabled: Bool { intent != nil }
}

/// Everything the menu can do. Nothing approves or abandons a feature (FR-014; CLAUDE.md rule 3).
enum MenuIntent: Equatable, CaseIterable {
  case openPanel
  case refresh
  case chooseProject
  case chooseFeature
  case setApprover
  case turnOnNotifications
  case turnOffNotifications
  case silenceNotifications
  case resumeNotifications
  case setShortcut
  case removeShortcut
  case setAIDevPath
  case useAutomaticSearch
  case openInstallPage
  case quit
}

/// NEO's menu as data, and the actions it offers (spec 003 US3 and US4, ANP-41 and ANP-42; spec 001
/// research R6, contracts/ui-surface.md *Menu*). The entries are built each time the menu opens.
@MainActor
@Observable
final class MenuViewModel {
  /// ai-dev's installation page (spec 002 Q3, FR-016): built only from this literal, never from ai-dev
  /// or project text. Opened in the default browser on the user's click; NEO itself sends nothing.
  static let installPage = URL(
    string: "https://github.com/germanmunozs/ai-dev#installation-and-requirements")!

  /// Whether the menu offers "Install or Update ai-dev…": ai-dev is missing, too old, its version
  /// cannot be read, the manual path cannot be used, or it has no live updates.
  static func offersInstall(status: NEOStatus, mode: UpdateMode) -> Bool {
    if mode == .unsupported { return true }
    guard status.state == .unknown else { return false }
    switch status.reason {
    case .aiDevNotFound, .aiDevTooOld, .aiDevVersionUnreadable, .manualAIDevUnusable: return true
    default: return false
    }
  }

  @ObservationIgnored private let service: any ObservationService
  @ObservationIgnored private let preferences: any ObservationPreferences
  @ObservationIgnored private let dialogs: any TargetDialogPresenting
  @ObservationIgnored private let effects: any AppEffects
  @ObservationIgnored private let panel: any PanelCommands
  @ObservationIgnored private let shortcut: ShortcutViewModel
  @ObservationIgnored private let approver: any ApproverPresenting
  @ObservationIgnored private let notifications: NotificationsViewModel
  @ObservationIgnored private let text: StatusText

  init(
    service: any ObservationService, preferences: any ObservationPreferences,
    dialogs: any TargetDialogPresenting, effects: any AppEffects,
    panel: any PanelCommands, shortcut: ShortcutViewModel,
    approver: any ApproverPresenting, notifications: NotificationsViewModel,
    text: StatusText = StatusText()
  ) {
    self.service = service
    self.preferences = preferences
    self.dialogs = dialogs
    self.effects = effects
    self.panel = panel
    self.shortcut = shortcut
    self.approver = approver
    self.notifications = notifications
    self.text = text
  }

  /// Call it before showing the menu.
  func menuWillOpen() { notifications.menuWillOpen() }

  /// What can change while the menu is open: macOS answers a moment after it opens.
  var notificationSituation: NotificationsViewModel.Situation { notifications.situation }

  /// The menu, in v0.1.0's order, with "Open Panel" after the status and the panel's shortcut before
  /// ai-dev's path (spec 006), the approver after the feature (spec 008), and then the notifications
  /// (spec 007). Titles are plain strings: project text can never become markup (FR-020).
  var entries: [MenuEntry] {
    let snapshot = service.snapshot
    var entries: [MenuEntry] = []
    func add(_ title: String, _ intent: MenuIntent? = nil) {
      entries.append(.item(MenuItem(title: title, intent: intent)))
    }

    add(text.menu(snapshot.status))
    add(text.localized("menu.openPanel"), .openPanel)
    add(text.localized("menu.refreshNow"), .refresh)
    entries.append(.separator)
    add(text.localized("menu.chooseProject"), .chooseProject)
    let projectLine =
      if let projectPath = snapshot.target.projectPath, !projectPath.isEmpty {
        PlainText.truncated(PlainText.singleLine(projectPath), to: StatusText.menuLimit)
      } else {
        text.localized("menu.noProject")
      }
    add(projectLine)
    add(text.localized("menu.feature"), .chooseFeature)
    // Without the value: git would run each time the menu opens (spec 008 research H8).
    add(
      text.localized("menu.approver"),
      snapshot.target.chosenProject == nil ? nil : .setApprover)
    entries.append(.separator)
    switch notifications.situation {
    case .off: add(text.localized("menu.turnOnNotifications"), .turnOnNotifications)
    case .asking: add(text.localized("menu.notificationsAsking"))
    case .blocked: add(text.localized("menu.notificationsBlocked"))
    case .on: add(text.localized("menu.silenceNotifications"), .silenceNotifications)
    case .silenced(let until):
      add(text.notificationsSilenced(until: until))
      add(text.localized("menu.resumeNotifications"), .resumeNotifications)
    }
    if notifications.isWanted {
      add(text.localized("menu.turnOffNotifications"), .turnOffNotifications)
    }
    entries.append(.separator)
    // Spec 002 FR-015: which ai-dev NEO uses and how it learns about changes now.
    add(text.aiDevLine(snapshot.inUse))
    add(text.menuMode(snapshot.mode))
    if let current = shortcut.current {
      add(text.changeShortcut(current.display), .setShortcut)
      add(text.localized("menu.removeShortcut"), .removeShortcut)
      if !shortcut.isWorking { add(text.localized("menu.shortcutNotWorking")) }
    } else {
      add(text.localized("menu.setShortcut"), .setShortcut)
    }
    add(text.localized("menu.setAIDevPath"), .setAIDevPath)
    if preferences.manualAIDevPath != nil {
      add(text.localized("menu.useAutomaticSearch"), .useAutomaticSearch)
    }
    if Self.offersInstall(status: snapshot.status, mode: snapshot.mode) {
      add(text.localized("menu.installAIDev"), .openInstallPage)
    }
    entries.append(.separator)
    add(text.localized("menu.quit"), .quit)
    return entries
  }

  /// Runs an intent with the same calls v0.1.0 made (data-model, *What each intent does*). A
  /// cancelled dialog calls nothing. Any future state-changing action asks for confirmation here
  /// (CLAUDE.md rule 3), never in a view.
  func perform(_ intent: MenuIntent) {
    switch intent {
    case .openPanel:
      panel.open()
    case .refresh:
      service.requestRefresh()
      panel.refreshGuide()
    case .chooseProject:
      let target = preferences.target
      guard let path = dialogs.chooseProject(current: target.projectPath) else { return }
      service.updateTarget(projectPath: path, featureID: target.featureID ?? "")
    case .chooseFeature:
      let target = preferences.target
      guard let featureID = dialogs.chooseFeature(current: target.featureID ?? "") else { return }
      service.updateTarget(projectPath: target.projectPath ?? "", featureID: featureID)
    case .setApprover:
      _ = approver.open(onClose: {})
    case .turnOnNotifications:
      notifications.turnOn()
    case .turnOffNotifications:
      notifications.turnOff()
    case .silenceNotifications:
      notifications.silenceForOneHour()
    case .resumeNotifications:
      notifications.resume()
    case .setShortcut:
      shortcut.change()
    case .removeShortcut:
      shortcut.remove()
    case .setAIDevPath:
      guard let path = dialogs.chooseAIDev(current: preferences.manualAIDevPath) else { return }
      service.updateAIDevPath(path)
    case .useAutomaticSearch:
      service.updateAIDevPath(nil)
    case .openInstallPage:
      effects.open(Self.installPage)
    case .quit:
      effects.quit()
    }
  }
}

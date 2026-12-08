import AppKit
import NEOCore

/// NEO's menu (research R6, FR-021, contracts/ui-surface.md *Menu*), rebuilt each time it opens.
@MainActor
enum StatusMenu {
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

  /// Builds the menu without showing it. Each action is a closure, so tests can build and trigger it.
  static func makeMenu(
    for status: NEOStatus,
    projectPath: String?,
    mode: UpdateMode = .off,
    inUse: AIDevInUse? = nil,
    manualAIDevPathSet: Bool = false,
    bundle: Bundle = .main,
    onRefresh: @escaping @MainActor () -> Void = {},
    onChooseProject: @escaping @MainActor () -> Void = {},
    onChooseFeature: @escaping @MainActor () -> Void = {},
    onSetAIDevPath: @escaping @MainActor () -> Void = {},
    onUseAutomaticSearch: @escaping @MainActor () -> Void = {},
    onQuit: @escaping @MainActor () -> Void = {},
    openURL: @escaping @MainActor (URL) -> Void = { NSWorkspace.shared.open($0) }
  ) -> NSMenu {
    let text = StatusText(bundle: bundle)
    let menu = NSMenu()
    menu.autoenablesItems = false

    // Plain string titles: project text can never become markup (FR-020).
    menu.addItem(disabled(text.menu(status)))
    menu.addItem(ClosureMenuItem(title: text.localized("menu.refreshNow"), handler: onRefresh))
    menu.addItem(.separator())
    menu.addItem(
      ClosureMenuItem(title: text.localized("menu.chooseProject"), handler: onChooseProject))
    let projectLine =
      if let projectPath, !projectPath.isEmpty {
        PlainText.truncated(PlainText.singleLine(projectPath), to: StatusText.menuLimit)
      } else {
        text.localized("menu.noProject")
      }
    menu.addItem(disabled(projectLine))
    menu.addItem(ClosureMenuItem(title: text.localized("menu.feature"), handler: onChooseFeature))
    menu.addItem(.separator())
    // Spec 002 FR-015: which ai-dev NEO uses and how it learns about changes now.
    menu.addItem(disabled(text.aiDevLine(inUse)))
    menu.addItem(disabled(text.menuMode(mode)))
    menu.addItem(
      ClosureMenuItem(title: text.localized("menu.setAIDevPath"), handler: onSetAIDevPath))
    if manualAIDevPathSet {
      menu.addItem(
        ClosureMenuItem(
          title: text.localized("menu.useAutomaticSearch"), handler: onUseAutomaticSearch))
    }
    if offersInstall(status: status, mode: mode) {
      menu.addItem(
        ClosureMenuItem(title: text.localized("menu.installAIDev")) { openURL(installPage) })
    }
    menu.addItem(.separator())
    menu.addItem(ClosureMenuItem(title: text.localized("menu.quit"), handler: onQuit))
    return menu
  }

  private static func disabled(_ title: String) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
    item.isEnabled = false
    return item
  }
}

/// A menu item that runs a closure; it is its own target, so the menu keeps it alive.
final class ClosureMenuItem: NSMenuItem {
  private let handler: @MainActor () -> Void

  init(title: String, handler: @escaping @MainActor () -> Void) {
    self.handler = handler
    super.init(title: title, action: #selector(runHandler), keyEquivalent: "")
    target = self
    isEnabled = true
  }

  @available(*, unavailable)
  required init(coder: NSCoder) {
    fatalError("not used")
  }

  @MainActor @objc private func runHandler() {
    handler()
  }
}

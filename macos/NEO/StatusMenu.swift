import AppKit
import NEOCore

/// NEO's menu (research R6, FR-021, contracts/ui-surface.md *Menu*), rebuilt each time it opens. This
/// story adds the status line and "Refresh Now"; US4 adds the rest.
@MainActor
enum StatusMenu {
  /// Builds the menu without showing it. `projectPath` is for the project line of US4.
  static func makeMenu(
    for status: NEOStatus,
    projectPath: String?,
    bundle: Bundle = .main,
    onRefresh: @escaping @MainActor () -> Void = {}
  ) -> NSMenu {
    let text = StatusText(bundle: bundle)
    let menu = NSMenu()
    menu.autoenablesItems = false

    // Plain string titles: project text can never become markup (FR-020).
    let statusItem = NSMenuItem(title: text.menu(status), action: nil, keyEquivalent: "")
    statusItem.isEnabled = false
    menu.addItem(statusItem)

    let refresh = ClosureMenuItem(
      title: text.localized("menu.refreshNow"), handler: onRefresh)
    menu.addItem(refresh)
    return menu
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

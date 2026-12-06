import AppKit
import NEOCore

/// NEO's menu (research R6, FR-021, contracts/ui-surface.md *Menu*), rebuilt each time it opens.
@MainActor
enum StatusMenu {
  /// Builds the menu without showing it. Each action is a closure, so tests can build and trigger it.
  static func makeMenu(
    for status: NEOStatus,
    projectPath: String?,
    bundle: Bundle = .main,
    onRefresh: @escaping @MainActor () -> Void = {},
    onChooseProject: @escaping @MainActor () -> Void = {},
    onChooseFeature: @escaping @MainActor () -> Void = {},
    onQuit: @escaping @MainActor () -> Void = {}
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

import AppKit
import NEOCore

/// Renders NEO's menu from `MenuViewModel.entries` (research R6, FR-021, contracts/ui-surface.md
/// *Menu*; spec 003 research M5). The rules live in the ViewModel; this only builds `NSMenuItem`s.
@MainActor
enum StatusMenu {
  /// Builds the menu without showing it. Choosing an item calls `perform` with its intent.
  static func makeMenu(
    entries: [MenuEntry], perform: @escaping @MainActor (MenuIntent) -> Void
  ) -> NSMenu {
    let menu = NSMenu()
    menu.autoenablesItems = false
    fill(menu, entries: entries, perform: perform)
    return menu
  }

  fileprivate static func fill(
    _ menu: NSMenu, entries: [MenuEntry], perform: @escaping @MainActor (MenuIntent) -> Void
  ) {
    for entry in entries {
      switch entry {
      case .separator:
        menu.addItem(.separator())
      case .item(let item):
        // Plain string titles: project text can never become markup (FR-020).
        if let intent = item.intent {
          menu.addItem(ClosureMenuItem(title: item.title) { perform(intent) })
        } else {
          menu.addItem(disabled(item.title))
        }
      }
    }
  }

  private static func disabled(_ title: String) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
    item.isEnabled = false
    return item
  }
}

/// NEO's menu while it is open. It follows macOS's permission, which is known a moment after the menu opens
/// (spec 007 FR-016). Nothing else changes it: items must not move under the pointer.
@MainActor
final class OpenMenu {
  let menu: NSMenu
  private var shown: NotificationsViewModel.Situation
  private var loop: ObservationLoop?

  init(_ viewModel: MenuViewModel, perform: @escaping @MainActor (MenuIntent) -> Void) {
    shown = viewModel.notificationSituation
    menu = StatusMenu.makeMenu(entries: viewModel.entries, perform: perform)
    loop = observeChanges(
      self, read: { _ in viewModel.notificationSituation },
      onChange: { open, situation in
        guard situation != open.shown else { return }
        open.shown = situation
        open.menu.removeAllItems()
        StatusMenu.fill(open.menu, entries: viewModel.entries, perform: perform)
      })
  }

  func close() { loop?.cancel() }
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

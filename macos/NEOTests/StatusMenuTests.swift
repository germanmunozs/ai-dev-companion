import AppKit
import NEOCore
import Testing

@testable import NEO

/// Research R6, FR-021, contracts/ui-surface.md (*Menu*). Spec 003: `StatusMenu` only renders
/// `MenuViewModel.entries`; the menu's rules are tested in `MenuViewModelTests`.
@MainActor
struct StatusMenuTests {
  /// Renders the fixture's entries, recording each performed intent.
  private func render(_ fixture: MenuFixture) -> (NSMenu, () -> [MenuIntent]) {
    var performed: [MenuIntent] = []
    let menu = StatusMenu.makeMenu(entries: fixture.entries) { performed.append($0) }
    return (menu, { performed })
  }

  /// The titles of the non-separator items.
  private func titles(_ menu: NSMenu) -> [String] {
    menu.items.filter { !$0.isSeparatorItem }.map(\.title)
  }

  @Test("the menu does not enable items automatically")
  func noAutoEnable() {
    #expect(!render(MenuFixture()).0.autoenablesItems)
  }

  @Test("the full menu in English and Spanish, ignoring separators")
  func fullMenu() {
    let status = NEOStatus(state: .idle, featureID: "004-login", workflowState: "draft")
    let english = render(
      MenuFixture(status: status, projectPath: "/Users/me/app", bundle: TestBundles.english)
    ).0
    #expect(
      titles(english) == [
        "004-login is draft — nothing to do", "Open Panel", "Refresh Now", "Choose Project…",
        "/Users/me/app",
        "Feature…", "Approver…", "Turn On Notifications", "ai-dev: not found", "Live updates: off",
        "Set Panel Shortcut…",
        "Set ai-dev Path…", "Quit NEO",
      ])
    let spanish = render(
      MenuFixture(status: status, projectPath: "/Users/me/app", bundle: TestBundles.spanish)
    ).0
    #expect(
      titles(spanish) == [
        "004-login está en draft: nada que hacer", "Abrir panel", "Actualizar ahora",
        "Elegir proyecto…",
        "/Users/me/app", "Feature…", "Aprobador…", "Activar notificaciones",
        "ai-dev: no encontrado",
        "Actualización en vivo: desactivada",
        "Fijar atajo del panel…", "Fijar ruta de ai-dev…", "Salir de NEO",
      ])
  }

  @Test("choosing each rendered item performs its intent")
  func performsIntents() {
    let (menu, performed) = render(MenuFixture(projectPath: "/p", manualAIDevPath: "/a"))
    for (index, item) in menu.items.enumerated() where !item.isSeparatorItem {
      if item.isEnabled {
        #expect(item.action != nil, "\(item.title)")
        #expect(item.target != nil, "\(item.title)")
        menu.performActionForItem(at: index)
      } else {
        #expect(item.action == nil, "\(item.title)")
      }
    }
    #expect(
      performed() == [
        .openPanel, .refresh, .chooseProject, .chooseFeature, .setApprover, .turnOnNotifications,
        .setShortcut,
        .setAIDevPath,
        .useAutomaticSearch, .quit,
      ])
  }

  @Test("titles, order, enabled flags and separators match the entries")
  func matchesEntries() {
    let fixture = MenuFixture(
      status: NEOStatus(state: .unknown, reason: .aiDevNotFound), projectPath: "/p",
      manualAIDevPath: "/a", bundle: TestBundles.spanish)
    let menu = render(fixture).0
    #expect(menu.items.count == fixture.entries.count)
    for (rendered, entry) in zip(menu.items, fixture.entries) {
      switch entry {
      case .separator:
        #expect(rendered.isSeparatorItem)
      case .item(let item):
        #expect(!rendered.isSeparatorItem)
        #expect(rendered.title == item.title)
        #expect(rendered.isEnabled == item.isEnabled)
        #expect(rendered.attributedTitle == nil, "plain titles only (FR-020)")
      }
    }
  }

  @Test("an open menu follows the permission, and nothing else (spec 007 FR-016)")
  func followsThePermission() async {
    let fixture = MenuFixture(
      status: NEOStatus(state: .idle, featureID: "a", workflowState: "draft"),
      notificationsEnabled: true)
    #expect(await eventually { fixture.center.calls.contains("permission") })
    let open = OpenMenu(fixture.viewModel) { _ in }
    let menu = open.menu
    let before = titles(menu)
    // A new status does not move the items under the pointer.
    fixture.service.publish(NEOStatus(state: .unknown, reason: .aiDevNotFound))
    for _ in 0..<50 { await Task.yield() }
    #expect(titles(menu) == before)
    fixture.center.current = .denied
    fixture.viewModel.menuWillOpen()
    #expect(await eventually { titles(menu).contains { $0.hasPrefix("macOS is blocking") } })
    #expect(!menu.autoenablesItems)
    // Closed, it is not followed any more.
    open.close()
    let last = titles(menu)
    fixture.center.current = .allowed
    fixture.viewModel.menuWillOpen()
    #expect(await eventually { fixture.notifications.situation == .on })
    for _ in 0..<50 { await Task.yield() }
    #expect(titles(menu) == last)
  }
}

import AppKit
import NEOCore
import Testing

@testable import NEO

/// Research R6, FR-021, contracts/ui-surface.md (*Menu*): the first two items.
@MainActor
struct StatusMenuTests {
  @Test("the first item is the status text, disabled, cut to 60 characters")
  func statusItem() {
    let id = String(repeating: "y", count: 70)
    let status = NEOStatus(state: .awaitingReview, featureID: id, workflowState: "implemented")
    let menu = StatusMenu.makeMenu(for: status, projectPath: nil, bundle: TestBundles.english)
    let first = menu.items[0]
    #expect(first.title.count == 60)
    #expect(first.title.hasSuffix("…"))
    #expect(!first.isEnabled)
    #expect(first.action == nil)
  }

  @Test("the second item is Refresh Now / Actualizar ahora, enabled, with an action")
  func refreshItem() {
    var refreshed = 0
    for (bundle, title) in [
      (TestBundles.english, "Refresh Now"), (TestBundles.spanish, "Actualizar ahora"),
    ] {
      let menu = StatusMenu.makeMenu(
        for: .initial, projectPath: nil, bundle: bundle, onRefresh: { refreshed += 1 })
      let item = menu.items[1]
      #expect(item.title == title)
      #expect(item.isEnabled)
      #expect(item.action != nil)
      #expect(item.target != nil)
      menu.performActionForItem(at: 1)
    }
    #expect(refreshed == 2)
  }

  @Test("the menu does not enable items automatically")
  func noAutoEnable() {
    #expect(!StatusMenu.makeMenu(for: .initial, projectPath: nil).autoenablesItems)
  }

  @Test("ids in the status line appear verbatim after sanitization")
  func sanitized() {
    let status = NEOStatus(
      state: .unknown, featureID: "a\nb", reason: .featureUnknown(id: "a\nb\u{202E}c"))
    let menu = StatusMenu.makeMenu(for: status, projectPath: nil, bundle: TestBundles.spanish)
    #expect(menu.items[0].title == "a b c no existe en este proyecto")
  }

  /// The titles of the non-separator items.
  private func titles(_ menu: NSMenu) -> [String] {
    menu.items.filter { !$0.isSeparatorItem }.map(\.title)
  }

  @Test("the full menu in English and Spanish, ignoring separators")
  func fullMenu() {
    let status = NEOStatus(state: .idle, featureID: "004-login", workflowState: "draft")
    let english = StatusMenu.makeMenu(
      for: status, projectPath: "/Users/me/app", bundle: TestBundles.english)
    #expect(
      titles(english) == [
        "004-login is draft — nothing to do", "Refresh Now", "Choose Project…", "/Users/me/app",
        "Feature…", "Quit NEO",
      ])
    let spanish = StatusMenu.makeMenu(
      for: status, projectPath: "/Users/me/app", bundle: TestBundles.spanish)
    #expect(
      titles(spanish) == [
        "004-login está en draft: nada que hacer", "Actualizar ahora", "Elegir proyecto…",
        "/Users/me/app", "Feature…", "Salir de NEO",
      ])
  }

  @Test("without a project the project line reads No project chosen / Ningún proyecto elegido")
  func noProject() {
    for (bundle, line) in [
      (TestBundles.english, "No project chosen"), (TestBundles.spanish, "Ningún proyecto elegido"),
    ] {
      for path in [nil, ""] as [String?] {
        #expect(
          titles(StatusMenu.makeMenu(for: .initial, projectPath: path, bundle: bundle))[3] == line)
      }
    }
  }

  @Test("the project line is plain text, truncated, and disabled")
  func projectLine() {
    let path = "/Users/me/" + String(repeating: "p", count: 80) + "\n\u{202E}x"
    let menu = StatusMenu.makeMenu(for: .initial, projectPath: path, bundle: TestBundles.english)
    let line = menu.items.filter { !$0.isSeparatorItem }[3]
    #expect(line.title.count == 60)
    #expect(line.title.hasSuffix("…"))
    #expect(!line.title.contains("\n") && !line.title.contains("\u{202E}"))
    #expect(!line.isEnabled)
  }

  @Test("every enabled item has an action, and each runs its own handler")
  func actions() {
    var calls: [String] = []
    let menu = StatusMenu.makeMenu(
      for: .initial, projectPath: "/p", bundle: TestBundles.english,
      onRefresh: { calls.append("refresh") },
      onChooseProject: { calls.append("project") },
      onChooseFeature: { calls.append("feature") },
      onQuit: { calls.append("quit") })
    for (index, item) in menu.items.enumerated() where item.isEnabled && !item.isSeparatorItem {
      #expect(item.action != nil, "\(item.title)")
      #expect(item.target != nil, "\(item.title)")
      menu.performActionForItem(at: index)
    }
    #expect(calls == ["refresh", "project", "feature", "quit"])
  }
}

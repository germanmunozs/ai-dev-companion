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
}

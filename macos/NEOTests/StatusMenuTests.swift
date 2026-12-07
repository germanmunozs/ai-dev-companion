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
        "Feature…", "ai-dev: not found", "Live updates: off", "Set ai-dev Path…", "Quit NEO",
      ])
    let spanish = StatusMenu.makeMenu(
      for: status, projectPath: "/Users/me/app", bundle: TestBundles.spanish)
    #expect(
      titles(spanish) == [
        "004-login está en draft: nada que hacer", "Actualizar ahora", "Elegir proyecto…",
        "/Users/me/app", "Feature…", "ai-dev: no encontrado", "Actualización en vivo: desactivada",
        "Fijar ruta de ai-dev…", "Salir de NEO",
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
      for: .initial, projectPath: "/p", manualAIDevPathSet: true, bundle: TestBundles.english,
      onRefresh: { calls.append("refresh") },
      onChooseProject: { calls.append("project") },
      onChooseFeature: { calls.append("feature") },
      onSetAIDevPath: { calls.append("setPath") },
      onUseAutomaticSearch: { calls.append("automatic") },
      onQuit: { calls.append("quit") })
    for (index, item) in menu.items.enumerated() where item.isEnabled && !item.isSeparatorItem {
      #expect(item.action != nil, "\(item.title)")
      #expect(item.target != nil, "\(item.title)")
      menu.performActionForItem(at: index)
    }
    #expect(calls == ["refresh", "project", "feature", "setPath", "automatic", "quit"])
  }

  @Test(
    "the ai-dev and mode lines are disabled, between Feature… and Quit NEO, separated from both")
  func modeLine() {
    for (bundle, title) in [
      (TestBundles.english, "Live updates: on"),
      (TestBundles.spanish, "Actualización en vivo: activa"),
    ] {
      let menu = StatusMenu.makeMenu(for: .initial, projectPath: nil, mode: .live, bundle: bundle)
      let items = menu.items
      guard let index = items.firstIndex(where: { $0.title == title }) else {
        Issue.record("no mode line \(title)")
        continue
      }
      #expect(!items[index].isEnabled)
      #expect(items[index].action == nil)
      // The ai-dev line comes first, after the separator that follows Feature….
      #expect(items[index - 1].title.hasPrefix("ai-dev: "))
      #expect(!items[index - 1].isEnabled)
      #expect(items[index - 2].isSeparatorItem)
      #expect(items[index - 3].action != nil)
      // Then Set ai-dev Path…, a separator and Quit NEO.
      #expect(items[index + 1].action != nil)
      #expect(items[index + 2].isSeparatorItem)
      #expect(items[index + 3] === items.last)
    }
  }

  @Test(
    "a long unavailable detail is cut so the line fits 60 characters; the fixed text stays whole")
  func modeLineTruncated() {
    let detail = String(repeating: "d", count: 100)
    let english = StatusMenu.makeMenu(
      for: .initial, projectPath: nil, mode: .unavailable(detail: detail, remedy: nil),
      bundle: TestBundles.english)
    // The fixed text is 47 characters, so fitting 60 would leave ai-dev 13: it keeps the minimum of 20.
    #expect(
      english.items.filter { !$0.isSeparatorItem }[6].title
        == "Live updates unavailable: \(String(repeating: "d", count: 19))…; checking every 30 s")
    // A short detail fits whole.
    let short = StatusMenu.makeMenu(
      for: .initial, projectPath: nil, mode: .unavailable(detail: "limit", remedy: "raise it"),
      bundle: TestBundles.english)
    #expect(
      short.items.filter { !$0.isSeparatorItem }[6].title
        == "Live updates unavailable: limit raise it; checking every 30 s")
    // In Spanish the fixed text alone is 57 characters: ai-dev's text keeps 20 as well.
    let spanish = StatusMenu.makeMenu(
      for: .initial, projectPath: nil, mode: .unavailable(detail: detail, remedy: nil),
      bundle: TestBundles.spanish)
    let spanishLine = spanish.items.filter { !$0.isSeparatorItem }[6]
    #expect(
      spanishLine.title
        == "Actualización en vivo no disponible: \(String(repeating: "d", count: 19))…; consulta cada 30 s"
    )
  }

  @Test("fixed mode lines are never cut, even over 60 characters (M17, owner's option A)")
  func modeLineWhole() {
    for (mode, title) in [
      (
        UpdateMode.notRetried(.rejected),
        "Actualización en vivo detenida para esta feature; consulta cada 30 s"
      ),
      (.unsupported, "Este ai-dev no tiene actualización en vivo; consulta cada 30 s"),
    ] {
      let menu = StatusMenu.makeMenu(
        for: .initial, projectPath: nil, mode: mode, bundle: TestBundles.spanish)
      #expect(menu.items.filter { !$0.isSeparatorItem }[6].title == title)
    }
  }

  // MARK: Manual ai-dev path (spec 002 contracts/ui-surface.md, *Menu*)

  @Test("the ai-dev line shows the ai-dev in use, disabled")
  func aiDevLine() {
    let inUse = AIDevInUse(
      path: "/opt/tools/ai-dev", version: "v0.5.2", source: .manual(path: "/opt/tools/ai-dev"),
      usable: true)
    let menu = StatusMenu.makeMenu(
      for: .initial, projectPath: nil, inUse: inUse, bundle: TestBundles.spanish)
    let line = menu.items.filter { !$0.isSeparatorItem }[5]
    #expect(line.title == "ai-dev: /opt/tools/ai-dev (v0.5.2, fijado a mano)")
    #expect(!line.isEnabled)
    #expect(line.action == nil)
  }

  @Test("Set ai-dev Path… is always there; Use Automatic Search only with a manual path, in order")
  func manualItems() {
    for (bundle, setPath, automatic, quit) in [
      (TestBundles.english, "Set ai-dev Path…", "Use Automatic Search", "Quit NEO"),
      (TestBundles.spanish, "Fijar ruta de ai-dev…", "Usar búsqueda automática", "Salir de NEO"),
    ] {
      let automaticMenu = titles(
        StatusMenu.makeMenu(for: .initial, projectPath: nil, bundle: bundle))
      #expect(Array(automaticMenu.suffix(2)) == [setPath, quit])
      #expect(!automaticMenu.contains(automatic))
      let manualMenu = StatusMenu.makeMenu(
        for: .initial, projectPath: nil, manualAIDevPathSet: true, bundle: bundle)
      #expect(Array(titles(manualMenu).suffix(3)) == [setPath, automatic, quit])
      let items = manualMenu.items
      let index = items.firstIndex { $0.title == automatic }!
      #expect(items[index].isEnabled && items[index].action != nil)
      #expect(items[index + 1].isSeparatorItem)
    }
  }

  // MARK: Install or Update ai-dev… (spec 002 US4, FR-016, contracts/ui-surface.md)

  private static let installTitles = ["Install or Update ai-dev…", "Instalar o actualizar ai-dev…"]

  private func unknown(_ reason: UnknownReason) -> NEOStatus {
    NEOStatus(state: .unknown, reason: reason)
  }

  @Test("the install item appears for not found, too old, unreadable and unusable manual path")
  func installShownForReasons() {
    for reason: UnknownReason in [
      .aiDevNotFound, .aiDevTooOld(found: "v0.3.0"), .aiDevVersionUnreadable,
      .manualAIDevUnusable(path: "/opt/tools/ai-dev"),
    ] {
      for (bundle, title) in zip([TestBundles.english, TestBundles.spanish], Self.installTitles) {
        let items = titles(
          StatusMenu.makeMenu(for: unknown(reason), projectPath: nil, bundle: bundle))
        #expect(items.contains(title), "\(reason)")
        // Last item of the ai-dev group, before Quit NEO.
        #expect(items[items.count - 2] == title, "\(reason)")
      }
    }
  }

  @Test("for unsupported, the install item and the no-live-updates line appear")
  func installShownForUnsupported() {
    let status = NEOStatus(state: .idle, featureID: "f", workflowState: "draft")
    let english = titles(
      StatusMenu.makeMenu(
        for: status, projectPath: nil, mode: .unsupported, bundle: TestBundles.english))
    #expect(english.contains("Install or Update ai-dev…"))
    #expect(english.contains("This ai-dev has no live updates; checking every 30 s"))
  }

  @Test("the install item is absent for every other reason and mode")
  func installAbsent() {
    let statuses: [NEOStatus] = [
      .initial, unknown(.projectFolderMissing), unknown(.featureUnknown(id: "f")),
      unknown(.stateInvalid(id: "f")), unknown(.aiDevFailed(exitCode: 2)),
      unknown(.unreadableOutput), unknown(.timedOut),
      NEOStatus(state: .awaitingReview, featureID: "f", workflowState: "implemented"),
      NEOStatus(state: .idle, featureID: "f", workflowState: "draft"),
    ]
    let modes: [UpdateMode] = [
      .off, .starting, .live, .restarting(attempt: 1), .unavailable(detail: nil, remedy: nil),
      .notRetried(.projectGone), .notRetried(.rejected),
    ]
    for status in statuses {
      for mode in modes {
        for bundle in [TestBundles.english, TestBundles.spanish] {
          let items = titles(
            StatusMenu.makeMenu(for: status, projectPath: nil, mode: mode, bundle: bundle))
          #expect(!items.contains { Self.installTitles.contains($0) }, "\(status) \(mode)")
        }
      }
    }
  }

  @Test("choosing it passes exactly the fixed installation page to the opener")
  func installOpensFixedPage() {
    var opened: [URL] = []
    let menu = StatusMenu.makeMenu(
      for: unknown(.aiDevNotFound), projectPath: nil, bundle: TestBundles.english,
      openURL: { opened.append($0) })
    let index = menu.items.firstIndex { $0.title == "Install or Update ai-dev…" }!
    #expect(menu.items[index].isEnabled && menu.items[index].action != nil)
    menu.performActionForItem(at: index)
    #expect(
      opened.map(\.absoluteString)
        == ["https://github.com/germanmunozs/ai-dev#installation-and-requirements"])
    #expect(StatusMenu.installPage.absoluteString == opened.first?.absoluteString)
  }
}

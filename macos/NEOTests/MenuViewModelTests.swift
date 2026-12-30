import Foundation
import NEOCore
import Testing

@testable import NEO

/// Spec 003 US3 and US4 (ANP-41, ANP-42), FR-010 to FR-018, research M5 and M6: the menu is data, and
/// each action is an intent. The rules below moved here from `StatusMenuTests` with their names
/// (plan, *Test Inventory*); they assert on `entries` instead of an `NSMenu`.
@MainActor
struct MenuViewModelTests {
  private func unknown(_ reason: UnknownReason) -> NEOStatus {
    NEOStatus(state: .unknown, reason: reason)
  }

  private func item(_ entry: MenuEntry) -> MenuItem? {
    if case .item(let item) = entry { item } else { nil }
  }

  // MARK: Moved from StatusMenuTests

  @Test("the first item is the status text, disabled, cut to 60 characters")
  func statusItem() {
    let id = String(repeating: "y", count: 70)
    let status = NEOStatus(state: .awaitingReview, featureID: id, workflowState: "implemented")
    let first = MenuFixture(status: status).items[0]
    #expect(first.title.count == 60)
    #expect(first.title.hasSuffix("…"))
    #expect(!first.isEnabled)
    #expect(first.intent == nil)
  }

  @Test("the third item is Refresh Now / Actualizar ahora, enabled, with an action")
  func refreshItem() {
    for (bundle, title) in [
      (TestBundles.english, "Refresh Now"), (TestBundles.spanish, "Actualizar ahora"),
    ] {
      let entry = MenuFixture(bundle: bundle).entries[2]
      #expect(entry == .item(MenuItem(title: title, intent: .refresh)))
      #expect(item(entry)?.isEnabled == true)
    }
  }

  @Test("ids in the status line appear verbatim after sanitization")
  func sanitized() {
    let status = NEOStatus(
      state: .unknown, featureID: "a\nb", reason: .featureUnknown(id: "a\nb\u{202E}c"))
    #expect(
      MenuFixture(status: status, bundle: TestBundles.spanish).titles[0]
        == "a b c no existe en este proyecto")
  }

  @Test("without a project the project line reads No project chosen / Ningún proyecto elegido")
  func noProject() {
    for (bundle, line) in [
      (TestBundles.english, "No project chosen"), (TestBundles.spanish, "Ningún proyecto elegido"),
    ] {
      for path in [nil, ""] as [String?] {
        #expect(MenuFixture(projectPath: path, bundle: bundle).titles[4] == line)
      }
    }
  }

  @Test("the project line is plain text, truncated, and disabled")
  func projectLine() {
    let path = "/Users/me/" + String(repeating: "p", count: 80) + "\n\u{202E}x"
    let line = MenuFixture(projectPath: path).items[4]
    #expect(line.title.count == 60)
    #expect(line.title.hasSuffix("…"))
    #expect(!line.title.contains("\n") && !line.title.contains("\u{202E}"))
    #expect(!line.isEnabled)
    #expect(line.intent == nil)
  }

  @Test(
    "the ai-dev and mode lines are disabled, between the notifications and Quit NEO, separated from both"
  )
  func modeLine() {
    for (bundle, title) in [
      (TestBundles.english, "Live updates: on"),
      (TestBundles.spanish, "Actualización en vivo: activa"),
    ] {
      let entries = MenuFixture(mode: .live, bundle: bundle).entries
      guard let index = entries.firstIndex(where: { item($0)?.title == title }) else {
        Issue.record("no mode line \(title)")
        continue
      }
      #expect(item(entries[index])?.isEnabled == false)
      #expect(item(entries[index])?.intent == nil)
      // The ai-dev line comes first, after the separator that follows the notifications.
      #expect(item(entries[index - 1])?.title.hasPrefix("ai-dev: ") == true)
      #expect(item(entries[index - 1])?.isEnabled == false)
      #expect(entries[index - 2] == .separator)
      #expect(item(entries[index - 3])?.intent == .turnOnNotifications)
      // Then the panel's shortcut, Set ai-dev Path…, a separator and Quit NEO.
      #expect(item(entries[index + 1])?.intent == .setShortcut)
      #expect(item(entries[index + 2])?.intent == .setAIDevPath)
      #expect(entries[index + 3] == .separator)
      #expect(index + 4 == entries.count - 1)
    }
  }

  @Test(
    "a long unavailable detail is cut so the line fits 60 characters; the fixed text stays whole")
  func modeLineTruncated() {
    let detail = String(repeating: "d", count: 100)
    // The fixed text is 47 characters, so fitting 60 would leave ai-dev 13: it keeps the minimum of 20.
    #expect(
      MenuFixture(mode: .unavailable(detail: detail, remedy: nil)).titles[9]
        == "Live updates unavailable: \(String(repeating: "d", count: 19))…; checking every 30 s")
    // A short detail fits whole.
    #expect(
      MenuFixture(mode: .unavailable(detail: "limit", remedy: "raise it")).titles[9]
        == "Live updates unavailable: limit raise it; checking every 30 s")
    // In Spanish the fixed text alone is 57 characters: ai-dev's text keeps 20 as well.
    #expect(
      MenuFixture(mode: .unavailable(detail: detail, remedy: nil), bundle: TestBundles.spanish)
        .titles[9]
        == "Actualización en vivo no disponible: \(String(repeating: "d", count: 19))…; consulta cada 30 s"
    )
  }

  @Test("fixed mode lines are never cut, even over 60 characters (M17, owner's option A)")
  func modeLineWhole() {
    for (mode, title) in [
      (
        UpdateMode.notRetried(.rejected),
        "Actualización en vivo detenida para este proyecto; consulta cada 30 s"
      ),
      (.unsupported, "Este ai-dev no tiene actualización en vivo; consulta cada 30 s"),
    ] {
      #expect(MenuFixture(mode: mode, bundle: TestBundles.spanish).titles[9] == title)
    }
  }

  @Test("the ai-dev line shows the ai-dev in use, disabled")
  func aiDevLine() {
    let inUse = AIDevInUse(
      path: "/opt/tools/ai-dev", version: "v0.5.2", source: .manual(path: "/opt/tools/ai-dev"),
      usable: true)
    let line = MenuFixture(inUse: inUse, bundle: TestBundles.spanish).items[8]
    #expect(line.title == "ai-dev: /opt/tools/ai-dev (v0.5.2, fijado a mano)")
    #expect(!line.isEnabled)
    #expect(line.intent == nil)
  }

  @Test("Set ai-dev Path… is always there; Use Automatic Search only with a manual path, in order")
  func manualItems() {
    for (bundle, setPath, automatic, quit) in [
      (TestBundles.english, "Set ai-dev Path…", "Use Automatic Search", "Quit NEO"),
      (TestBundles.spanish, "Fijar ruta de ai-dev…", "Usar búsqueda automática", "Salir de NEO"),
    ] {
      let automaticMenu = MenuFixture(bundle: bundle).titles
      #expect(Array(automaticMenu.suffix(2)) == [setPath, quit])
      #expect(!automaticMenu.contains(automatic))
      let manual = MenuFixture(manualAIDevPath: "/opt/tools/ai-dev", bundle: bundle)
      #expect(Array(manual.titles.suffix(3)) == [setPath, automatic, quit])
      let entries = manual.entries
      let index = entries.firstIndex { item($0)?.title == automatic }!
      #expect(item(entries[index])?.isEnabled == true)
      #expect(item(entries[index])?.intent == .useAutomaticSearch)
      #expect(entries[index + 1] == .separator)
    }
  }

  private static let installTitles = ["Install or Update ai-dev…", "Instalar o actualizar ai-dev…"]

  @Test("the install item appears for not found, too old, unreadable and unusable manual path")
  func installShownForReasons() {
    for reason: UnknownReason in [
      .aiDevNotFound, .aiDevTooOld(found: "v0.3.0"), .aiDevVersionUnreadable,
      .manualAIDevUnusable(path: "/opt/tools/ai-dev"),
    ] {
      for (bundle, title) in zip([TestBundles.english, TestBundles.spanish], Self.installTitles) {
        let items = MenuFixture(status: unknown(reason), bundle: bundle).titles
        #expect(items.contains(title), "\(reason)")
        // Last item of the ai-dev group, before Quit NEO.
        #expect(items[items.count - 2] == title, "\(reason)")
      }
    }
  }

  @Test("for unsupported, the install item and the no-live-updates line appear")
  func installShownForUnsupported() {
    let status = NEOStatus(state: .idle, featureID: "f", workflowState: "draft")
    let english = MenuFixture(status: status, mode: .unsupported).titles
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
          let items = MenuFixture(status: status, mode: mode, bundle: bundle).titles
          #expect(!items.contains { Self.installTitles.contains($0) }, "\(status) \(mode)")
        }
      }
    }
  }

  @Test("choosing it passes exactly the fixed installation page to the opener")
  func installOpensFixedPage() {
    let fixture = MenuFixture(status: unknown(.aiDevNotFound))
    let install = fixture.items.first { $0.title == "Install or Update ai-dev…" }
    #expect(install?.isEnabled == true)
    #expect(install?.intent == .openInstallPage)
    fixture.viewModel.perform(.openInstallPage)
    #expect(
      fixture.effects.opened.map(\.absoluteString)
        == ["https://github.com/germanmunozs/ai-dev#installation-and-requirements"])
    #expect(
      MenuViewModel.installPage.absoluteString == fixture.effects.opened.first?.absoluteString)
  }

  // MARK: The menu as data (FR-010 to FR-014)

  @Test("the entries in English and Spanish, with separators, in v0.1.0's order")
  func entryOrder() {
    for (bundle, titles) in [
      (
        TestBundles.english,
        [
          "ai-dev was not found", "Open Panel", "Refresh Now", "Choose Project…", "/Users/me/app",
          "Feature…", "Approver…", "Turn On Notifications",
          "ai-dev: not found", "Live updates: off", "Set Panel Shortcut…", "Set ai-dev Path…",
          "Use Automatic Search",
          "Install or Update ai-dev…", "Quit NEO",
        ]
      ),
      (
        TestBundles.spanish,
        [
          "No se encontró ai-dev", "Abrir panel", "Actualizar ahora", "Elegir proyecto…",
          "/Users/me/app",
          "Feature…", "Aprobador…", "Activar notificaciones", "ai-dev: no encontrado",
          "Actualización en vivo: desactivada",
          "Fijar atajo del panel…",
          "Fijar ruta de ai-dev…", "Usar búsqueda automática", "Instalar o actualizar ai-dev…",
          "Salir de NEO",
        ]
      ),
    ] {
      let entries = MenuFixture(
        status: unknown(.aiDevNotFound), projectPath: "/Users/me/app",
        manualAIDevPath: "/opt/tools/ai-dev", bundle: bundle
      ).entries
      let intents: [MenuIntent?] = [
        nil, .openPanel, .refresh, .chooseProject, nil, .chooseFeature, .setApprover,
        .turnOnNotifications, nil, nil, .setShortcut,
        .setAIDevPath,
        .useAutomaticSearch, .openInstallPage, .quit,
      ]
      var expected = zip(titles, intents).map { MenuEntry.item(MenuItem(title: $0, intent: $1)) }
      // The data-model table: separators after Refresh Now, after Approver…, after the notifications and before Quit NEO.
      expected.insert(.separator, at: 14)
      expected.insert(.separator, at: 8)
      expected.insert(.separator, at: 7)
      expected.insert(.separator, at: 3)
      #expect(entries == expected)
      #expect(entries.count == 19)
    }
  }

  @Test("every enabled item has an intent and every disabled one has none")
  func enabledMeansIntent() {
    let fixtures = [
      MenuFixture(),
      MenuFixture(
        status: unknown(.aiDevNotFound), projectPath: "/p", mode: .unsupported,
        manualAIDevPath: "/opt/tools/ai-dev"),
      MenuFixture(mode: .live, bundle: TestBundles.spanish),
    ]
    for fixture in fixtures {
      for item in fixture.items {
        #expect(item.isEnabled == (item.intent != nil), "\(item.title)")
      }
      // Only the status, project, ai-dev and mode lines are disabled, and the approver without a project.
      let withoutProject = fixture.service.snapshot.target.chosenProject == nil
      #expect(fixture.items.filter { !$0.isEnabled }.count == (withoutProject ? 5 : 4))
    }
  }

  @Test("every enabled item has an intent, and each intent makes its own call")
  func eachIntentItsCall() {
    let fixture = MenuFixture(
      status: unknown(.aiDevNotFound), projectPath: "/p", featureID: "f",
      manualAIDevPath: "/opt/tools/ai-dev")
    fixture.dialogs.projectAnswer = "/q"
    fixture.dialogs.featureAnswer = "g"
    fixture.dialogs.aiDevAnswer = "/opt/other/ai-dev"
    let intents = fixture.items.compactMap(\.intent)
    #expect(
      intents == [
        .openPanel, .refresh, .chooseProject, .chooseFeature, .setApprover, .turnOnNotifications,
        .setShortcut, .setAIDevPath, .useAutomaticSearch, .openInstallPage, .quit,
      ])
    for intent in intents {
      fixture.viewModel.perform(intent)
    }
    #expect(
      fixture.service.calls == [
        "requestRefresh", "updateTarget /q|f", "updateTarget /p|g",
        "updateAIDevPath /opt/other/ai-dev", "updateAIDevPath nil",
      ])
    #expect(
      fixture.dialogs.calls == [
        "chooseProject /p", "chooseFeature f", "chooseAIDev /opt/tools/ai-dev",
      ])
    #expect(fixture.effects.opened == [MenuViewModel.installPage])
    #expect(fixture.effects.quits == 1)
    #expect(fixture.panel.calls == ["open", "refreshGuide"])
    #expect(fixture.approver.opens == 1)
  }

  @Test("Approver… is after Feature…, without its value, and needs a project (spec 008 FR-021)")
  func approverItem() {
    for (bundle, title) in [
      (TestBundles.english, "Approver…"), (TestBundles.spanish, "Aprobador…"),
    ] {
      for path in [nil, "", "/p"] as [String?] {
        let fixture = MenuFixture(projectPath: path, bundle: bundle)
        let entries = fixture.entries
        let index = entries.firstIndex { item($0)?.intent == .chooseFeature }! + 1
        #expect(
          entries[index]
            == .item(MenuItem(title: title, intent: path == "/p" ? .setApprover : nil)))
        #expect(entries[index + 1] == .separator)
        // Opening the menu opens nothing, so git is not run.
        fixture.viewModel.menuWillOpen()
        #expect(fixture.approver.opens == 0)
      }
    }
  }

  @Test("MenuIntent has exactly the fifteen intents; none approves or abandons")
  func closedIntents() {
    #expect(
      MenuIntent.allCases == [
        .openPanel, .refresh, .chooseProject, .chooseFeature, .setApprover, .turnOnNotifications,
        .turnOffNotifications, .silenceNotifications, .resumeNotifications, .setShortcut,
        .removeShortcut,
        .setAIDevPath, .useAutomaticSearch, .openInstallPage, .quit,
      ])
    for intent in MenuIntent.allCases {
      // The approver is a preference; setting it decides nothing.
      let name = String(describing: intent).lowercased().replacing("approver", with: "")
      #expect(!name.contains("approve") && !name.contains("abandon"), "\(name)")
    }
  }

  // MARK: Intents (FR-015 to FR-018; data-model, *What each intent does*)

  @Test("Open Panel / Abrir panel is the second item and only opens the panel (spec 006 FR-010)")
  func openPanelIntent() {
    for (bundle, title) in [
      (TestBundles.english, "Open Panel"), (TestBundles.spanish, "Abrir panel"),
    ] {
      let fixture = MenuFixture(bundle: bundle)
      #expect(fixture.entries[1] == .item(MenuItem(title: title, intent: .openPanel)))
      fixture.viewModel.perform(.openPanel)
      #expect(fixture.panel.calls == ["open"])
      #expect(fixture.service.calls.isEmpty)
    }
  }

  @Test("refresh requests one refresh, and the guide again (spec 006 research P5)")
  func refreshIntent() {
    let fixture = MenuFixture()
    fixture.viewModel.perform(.refresh)
    #expect(fixture.service.calls == ["requestRefresh"])
    #expect(fixture.panel.calls == ["refreshGuide"])
    #expect(fixture.dialogs.calls.isEmpty)
  }

  @Test("chooseProject keeps the current feature id; a cancelled dialog calls nothing")
  func chooseProjectIntent() {
    let fixture = MenuFixture(projectPath: "/Users/me/app", featureID: " 004 ")
    fixture.viewModel.perform(.chooseProject)
    #expect(fixture.dialogs.calls == ["chooseProject /Users/me/app"])
    #expect(fixture.service.calls.isEmpty)
    fixture.dialogs.projectAnswer = "/Users/me/other app"
    fixture.viewModel.perform(.chooseProject)
    #expect(fixture.service.calls == ["updateTarget /Users/me/other app| 004 "])
    // No feature chosen yet: the feature id is "".
    let empty = MenuFixture()
    empty.dialogs.projectAnswer = "/p"
    empty.viewModel.perform(.chooseProject)
    #expect(empty.dialogs.calls == ["chooseProject nil"])
    #expect(empty.service.calls == ["updateTarget /p|"])
  }

  @Test("chooseFeature keeps the text exactly as typed; a cancelled dialog calls nothing")
  func chooseFeatureIntent() {
    let fixture = MenuFixture(projectPath: "/p", featureID: "f")
    fixture.viewModel.perform(.chooseFeature)
    #expect(fixture.dialogs.calls == ["chooseFeature f"])
    #expect(fixture.service.calls.isEmpty)
    fixture.dialogs.featureAnswer = "  it's\nnew  "
    fixture.viewModel.perform(.chooseFeature)
    #expect(fixture.service.calls == ["updateTarget /p|  it's\nnew  "])
    // No project chosen yet: the project path is "".
    let empty = MenuFixture()
    empty.dialogs.featureAnswer = "g"
    empty.viewModel.perform(.chooseFeature)
    #expect(empty.dialogs.calls == ["chooseFeature "])
    #expect(empty.service.calls == ["updateTarget |g"])
  }

  @Test("setAIDevPath starts from the manual path; a cancelled dialog calls nothing")
  func setAIDevPathIntent() {
    let fixture = MenuFixture(manualAIDevPath: "/opt/tools/ai-dev")
    fixture.viewModel.perform(.setAIDevPath)
    #expect(fixture.dialogs.calls == ["chooseAIDev /opt/tools/ai-dev"])
    #expect(fixture.service.calls.isEmpty)
    fixture.dialogs.aiDevAnswer = "/Users/me/my tools/ai-dev"
    fixture.viewModel.perform(.setAIDevPath)
    #expect(fixture.service.calls == ["updateAIDevPath /Users/me/my tools/ai-dev"])
    let automatic = MenuFixture()
    automatic.viewModel.perform(.setAIDevPath)
    #expect(automatic.dialogs.calls == ["chooseAIDev nil"])
  }

  @Test("useAutomaticSearch clears the manual path")
  func useAutomaticSearchIntent() {
    let fixture = MenuFixture(manualAIDevPath: "/opt/tools/ai-dev")
    fixture.viewModel.perform(.useAutomaticSearch)
    #expect(fixture.service.calls == ["updateAIDevPath nil"])
  }

  @Test("openInstallPage opens exactly the fixed page")
  func openInstallPageIntent() {
    let fixture = MenuFixture()
    fixture.viewModel.perform(.openInstallPage)
    #expect(fixture.effects.opened == [MenuViewModel.installPage])
    #expect(fixture.service.calls.isEmpty)
  }

  @Test("quit quits once")
  func quitIntent() {
    let fixture = MenuFixture()
    fixture.viewModel.perform(.quit)
    #expect(fixture.effects.quits == 1)
    #expect(fixture.effects.opened.isEmpty)
    #expect(fixture.service.calls.isEmpty)
  }

  // MARK: Notifications (spec 007 contracts/ui-surface.md, *Menu*)

  /// The entries between the separator after Approver… and the next one.
  private func notificationGroup(_ fixture: MenuFixture) -> [MenuItem] {
    let entries = fixture.entries
    let start = entries.firstIndex { item($0)?.intent == .chooseFeature }! + 2
    #expect(entries[start] == .separator)
    return entries[(start + 1)...].prefix { $0 != .separator }.compactMap(item)
  }

  @Test("the notifications group, in every situation, in English and Spanish (FR-014, FR-016)")
  func notificationSituations() async {
    for (bundle, on, off, waiting, blocked) in [
      (
        TestBundles.english, "Turn On Notifications", "Turn Off Notifications",
        "Waiting for macOS's permission…",
        "macOS is blocking NEO's notifications. Allow them in System Settings → Notifications → NEO"
      ),
      (
        TestBundles.spanish, "Activar notificaciones", "Desactivar notificaciones",
        "Esperando el permiso de macOS…",
        "macOS bloquea las notificaciones de NEO. Permítelas en Ajustes del Sistema → Notificaciones → NEO"
      ),
    ] {
      let fixture = MenuFixture(bundle: bundle)
      let turnOff = MenuItem(title: off, intent: .turnOffNotifications)
      fixture.center.current = .notAsked
      #expect(notificationGroup(fixture) == [MenuItem(title: on, intent: .turnOnNotifications)])
      fixture.center.hold()
      fixture.viewModel.perform(.turnOnNotifications)
      #expect(notificationGroup(fixture) == [MenuItem(title: waiting, intent: nil), turnOff])
      fixture.center.release()
      let silence = MenuItem(
        title: bundle == TestBundles.english
          ? "Silence Notifications for 1 Hour" : "Silenciar notificaciones 1 hora",
        intent: .silenceNotifications)
      #expect(await eventually { self.notificationGroup(fixture) == [silence, turnOff] })
      fixture.center.current = .denied
      fixture.viewModel.menuWillOpen()
      #expect(
        await eventually {
          self.notificationGroup(fixture) == [MenuItem(title: blocked, intent: nil), turnOff]
        })
      fixture.viewModel.perform(.turnOffNotifications)
      #expect(notificationGroup(fixture) == [MenuItem(title: on, intent: .turnOnNotifications)])
    }
  }

  @Test("silenced, the menu says until when, as the language and the region write it (FR-017)")
  func silencedMenu() {
    // The clock of the tests is 08:00 GMT, so the silence ends at 09:00.
    for (bundle, locale, until, resume, off) in [
      (
        TestBundles.english, "en_GB", "Notifications silenced until 09:00",
        "Resume Notifications", "Turn Off Notifications"
      ),
      (
        TestBundles.english, "en_US", "Notifications silenced until 9:00\u{202F}AM",
        "Resume Notifications", "Turn Off Notifications"
      ),
      (
        TestBundles.spanish, "es_ES", "Notificaciones silenciadas (fin: 9:00)",
        "Reanudar notificaciones", "Desactivar notificaciones"
      ),
    ] {
      let fixture = MenuFixture(
        notificationsEnabled: true, bundle: bundle, locale: Locale(identifier: locale))
      fixture.viewModel.perform(.silenceNotifications)
      #expect(
        notificationGroup(fixture) == [
          MenuItem(title: until, intent: nil),
          MenuItem(title: resume, intent: .resumeNotifications),
          MenuItem(title: off, intent: .turnOffNotifications),
        ])
      fixture.viewModel.perform(.resumeNotifications)
      #expect(fixture.notifications.situation == .on)
      #expect(notificationGroup(fixture).first?.intent == .silenceNotifications)
    }
  }
}

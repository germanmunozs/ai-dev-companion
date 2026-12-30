import AppKit
import Foundation
import NEOCore
import Testing

@testable import NEO

/// Spec 006 US5, FR-019 and FR-020: one optional global shortcut that only opens or closes the panel.
@MainActor
struct ShortcutViewModelTests {
  private let first = PanelShortcut(keyCode: 45, modifiers: [.control, .option], keyLabel: "N")!
  private let second = PanelShortcut(keyCode: 46, modifiers: .command, keyLabel: "M")!

  @Test("there is none at first, and nothing is registered")
  func noneAtFirst() {
    let rig = ShortcutRig()
    rig.shortcut.restore()
    #expect(rig.shortcut.current == nil)
    #expect(rig.hotKey.calls.isEmpty)
  }

  @Test("setting one registers and stores it; another replaces it; removing leaves none")
  func setAndRemove() {
    let rig = ShortcutRig()
    #expect(rig.shortcut.set(first))
    #expect(rig.shortcut.current == first && rig.shortcut.isWorking)
    #expect(rig.preferences.panelShortcut == first)
    #expect(rig.shortcut.set(second))
    #expect(rig.preferences.panelShortcut == second)
    rig.shortcut.remove()
    #expect(rig.shortcut.current == nil && rig.preferences.panelShortcut == nil)
    #expect(rig.hotKey.calls == ["register ⌃⌥N", "register ⌘M", "unregister"])
  }

  @Test("a refused one is reported and the previous one stays, stored and working (FR-020)")
  func refused() {
    let rig = ShortcutRig()
    rig.shortcut.set(first)
    rig.hotKey.refused = [second]
    #expect(!rig.shortcut.set(second))
    #expect(rig.shortcut.current == first && rig.shortcut.isWorking)
    #expect(rig.preferences.panelShortcut == first)
    #expect(!rig.hotKey.calls.contains("unregister"))
  }

  @Test("at launch the stored one is registered; if refused it stays stored, marked as not working")
  func restore() {
    let rig = ShortcutRig(stored: first)
    rig.shortcut.restore()
    #expect(rig.shortcut.current == first && rig.shortcut.isWorking)
    let taken = ShortcutRig(stored: first)
    taken.hotKey.refused = [first]
    taken.shortcut.restore()
    #expect(taken.shortcut.current == first && !taken.shortcut.isWorking)
    #expect(taken.preferences.panelShortcut == first)
    // It can be tried again, or replaced.
    taken.hotKey.refused = []
    #expect(taken.shortcut.set(first))
    #expect(taken.shortcut.isWorking)
  }

  @Test("the dialog hides the panel, starts from the current one, and may try several")
  func change() {
    let rig = ShortcutRig(stored: first)
    rig.shortcut.restore()
    rig.panelRig.panel.open()
    rig.hotKey.refused = [second]
    var visible: [Bool] = []
    var answers: [Bool] = []
    let third = PanelShortcut(keyCode: 47, modifiers: .option, keyLabel: ".")!
    rig.dialog.body = { current, use in
      #expect(current == first)
      visible.append(rig.panelRig.panel.isVisible)
      // The shortcut does nothing while a dialog is open.
      rig.panelRig.panel.toggle()
      #expect(rig.panelRig.panel.isOpen)
      answers = [use(second), use(third)]
    }
    rig.shortcut.change()
    #expect(visible == [false] && answers == [false, true])
    #expect(rig.shortcut.current == third)
    #expect(rig.panelRig.panel.isVisible)
    // Cancelled: nothing changes.
    rig.dialog.body = { _, _ in }
    rig.shortcut.change()
    #expect(rig.shortcut.current == third)
  }

  @Test("the preference keeps it, and a value that breaks a rule counts as none")
  func settings() throws {
    let suite = "neo.tests.shortcut.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let settings = ShortcutSettings(defaults: defaults)
    #expect(settings.panelShortcut == nil)
    settings.setPanelShortcut(first)
    #expect(ShortcutSettings(defaults: defaults).panelShortcut == first)
    let good: [String: Any] = ["keyCode": 45, "modifiers": 1, "keyLabel": "N"]
    defaults.set(good, forKey: "panel.shortcut")
    #expect(settings.panelShortcut?.keyLabel == "N")
    for (key, value) in [
      ("keyCode", -1), ("keyCode", "45"), ("keyCode", 1 << 40), ("modifiers", 0),
      ("modifiers", -1), ("modifiers", 4096), ("keyLabel", ""), ("keyLabel", 7),
    ] as [(String, Any)] {
      var bad = good
      bad[key] = value
      defaults.set(bad, forKey: "panel.shortcut")
      #expect(settings.panelShortcut == nil, "\(key) \(value)")
      bad[key] = nil
      defaults.set(bad, forKey: "panel.shortcut")
      #expect(settings.panelShortcut == nil, "no \(key)")
    }
    defaults.set("x", forKey: "panel.shortcut")
    #expect(settings.panelShortcut == nil)
    settings.setPanelShortcut(nil)
    #expect(defaults.object(forKey: "panel.shortcut") == nil)
  }

  // MARK: The menu (contracts/ui-surface.md, *Menu*)

  @Test("the menu offers to set one, to change or remove it, and says when it does not work")
  func menu() {
    for (bundle, set, change, remove, broken) in [
      (
        TestBundles.english, "Set Panel Shortcut…", "Change Panel Shortcut (⌃⌥N)…",
        "Remove Panel Shortcut", "The panel shortcut is not working: another app uses it"
      ),
      (
        TestBundles.spanish, "Fijar atajo del panel…", "Cambiar atajo del panel (⌃⌥N)…",
        "Quitar atajo del panel", "El atajo del panel no funciona: otra app lo usa"
      ),
    ] {
      let fixture = MenuFixture(bundle: bundle)
      func around() -> [MenuItem] {
        let items = fixture.items
        let end = items.firstIndex { $0.intent == .setAIDevPath }!
        return Array(items[10..<end])
      }
      #expect(around() == [MenuItem(title: set, intent: .setShortcut)])
      fixture.shortcut.shortcut.set(first)
      let both = [
        MenuItem(title: change, intent: .setShortcut),
        MenuItem(title: remove, intent: .removeShortcut),
      ]
      #expect(around() == both)
      fixture.shortcut.hotKey.refused = [first]
      fixture.shortcut.shortcut.restore()
      #expect(around() == both + [MenuItem(title: broken, intent: nil)])
    }
  }

  @Test("the menu's items open the dialog and remove the shortcut")
  func menuIntents() {
    let fixture = MenuFixture()
    fixture.shortcut.dialog.body = { _, use in _ = use(first) }
    fixture.viewModel.perform(.setShortcut)
    #expect(fixture.shortcut.shortcut.current == first)
    fixture.viewModel.perform(.removeShortcut)
    #expect(fixture.shortcut.shortcut.current == nil)
    #expect(fixture.service.calls.isEmpty)
  }

  // MARK: Recording (AppKit)

  private func press(_ code: UInt16, _ characters: String, _ flags: NSEvent.ModifierFlags) throws
    -> NSEvent
  {
    try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
        context: nil, characters: characters, charactersIgnoringModifiers: characters,
        isARepeat: false, keyCode: code))
  }

  @Test("the field records a combination, and leaves keys without a needed modifier to the dialog")
  func recorder() throws {
    let field = ShortcutField(shortcut: nil, text: StatusText(bundle: TestBundles.english))
    var changes = 0
    field.onChange = { changes += 1 }
    #expect(field.shortcut == nil)
    #expect(!field.record(try press(36, "\r", [])))
    #expect(!field.record(try press(53, "\u{1B}", [])))
    #expect(!field.record(try press(45, "N", .shift)))
    #expect(field.shortcut == nil && changes == 0)
    #expect(field.record(try press(80, "\u{F716}", [.control, .option, .function])))
    #expect(field.shortcut?.display == "⌃⌥F19")
    #expect(field.shortcut?.keyCode == 80)
    #expect(field.record(try press(49, " ", .option)))
    #expect(field.shortcut?.display == "⌥Space")
    #expect(field.record(try press(123, "\u{F702}", [.command, .numericPad, .function])))
    #expect(field.shortcut?.display == "⌘←")
    #expect(changes == 3)
    let value = field.accessibilityValue() as? String
    #expect(value == "⌘←")
    #expect(field.accessibilityLabel()?.isEmpty == false)
  }
}

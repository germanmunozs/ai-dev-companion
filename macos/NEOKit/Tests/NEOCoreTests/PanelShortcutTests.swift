import Testing

@testable import NEOCore

/// Spec 006 FR-019 and data-model.md (*PanelShortcut*).
struct PanelShortcutTests {
  @Test("it needs at least one of Command, Control or Option")
  func modifiers() {
    for modifiers: PanelShortcut.Modifiers in [
      .command, .control, .option, [.option, .shift], [.command, .control, .option, .shift],
    ] {
      #expect(PanelShortcut(keyCode: 45, modifiers: modifiers, keyLabel: "N") != nil)
    }
    #expect(PanelShortcut(keyCode: 45, modifiers: [], keyLabel: "N") == nil)
    #expect(PanelShortcut(keyCode: 45, modifiers: .shift, keyLabel: "N") == nil)
    // A bit that is not a modifier: a stored value nobody here wrote.
    #expect(
      PanelShortcut(keyCode: 45, modifiers: .init(rawValue: 1 << 9 | 1), keyLabel: "N") == nil)
  }

  @Test("the label is one plain, short line and not empty; the key code is a key's")
  func label() {
    #expect(PanelShortcut(keyCode: 45, modifiers: .command, keyLabel: "") == nil)
    #expect(PanelShortcut(keyCode: 45, modifiers: .command, keyLabel: " \n") == nil)
    #expect(
      PanelShortcut(keyCode: 45, modifiers: .command, keyLabel: String(repeating: "N", count: 21))
        == nil)
    #expect(
      PanelShortcut(keyCode: 45, modifiers: .command, keyLabel: "a\n\u{202E}b")?.keyLabel == "a b")
    #expect(PanelShortcut(keyCode: 0x80, modifiers: .command, keyLabel: "N") == nil)
  }

  @Test("it is shown in macOS's order: Control, Option, Shift, Command, key")
  func display() {
    let all = PanelShortcut(
      keyCode: 45, modifiers: [.command, .shift, .option, .control], keyLabel: "N")
    #expect(all?.display == "⌃⌥⇧⌘N")
    #expect(PanelShortcut(keyCode: 45, modifiers: .option, keyLabel: "N")?.display == "⌥N")
  }

  @Test("the same keys are the same combination, whatever the label")
  func sameKeys() throws {
    let one = try #require(PanelShortcut(keyCode: 45, modifiers: .option, keyLabel: "N"))
    let other = try #require(PanelShortcut(keyCode: 45, modifiers: .option, keyLabel: "Ñ"))
    let shifted = try #require(
      PanelShortcut(keyCode: 45, modifiers: [.option, .shift], keyLabel: "N"))
    #expect(one.hasSameKeys(as: other))
    #expect(!one.hasSameKeys(as: shifted))
  }
}

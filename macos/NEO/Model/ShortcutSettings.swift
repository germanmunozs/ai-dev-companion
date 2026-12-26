import Foundation
import NEOCore

/// Where the panel's shortcut is kept (spec 006 data-model.md, *Preferences*).
protocol ShortcutPreferences: Sendable {
  /// Nil when none is set.
  var panelShortcut: PanelShortcut? { get }
  func setPanelShortcut(_ shortcut: PanelShortcut?)
}

/// The shortcut in NEO's own preferences (CLAUDE.md rule 7). A stored value that breaks a rule of
/// `PanelShortcut` counts as none.
struct ShortcutSettings: ShortcutPreferences, @unchecked Sendable {
  static let key = "panel.shortcut"

  /// `UserDefaults` is thread-safe; tests pass an isolated suite.
  let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  var panelShortcut: PanelShortcut? {
    guard let stored = defaults.dictionary(forKey: Self.key),
      let keyCode = (stored["keyCode"] as? Int).flatMap(UInt32.init(exactly:)),
      let modifiers = stored["modifiers"] as? Int, modifiers > 0,
      let label = stored["keyLabel"] as? String
    else { return nil }
    return PanelShortcut(
      keyCode: keyCode, modifiers: .init(rawValue: modifiers), keyLabel: label)
  }

  func setPanelShortcut(_ shortcut: PanelShortcut?) {
    guard let shortcut else {
      defaults.removeObject(forKey: Self.key)
      return
    }
    defaults.set(
      [
        "keyCode": Int(shortcut.keyCode), "modifiers": shortcut.modifiers.rawValue,
        "keyLabel": shortcut.keyLabel,
      ] as [String: Any], forKey: Self.key)
  }
}

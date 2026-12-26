import NEOCore
import Observation

/// The optional global shortcut (spec 006 US5, FR-019, FR-020). The hot key it registers only sends
/// `toggle` to the panel; the composition root connects them.
@MainActor
@Observable
final class ShortcutViewModel {
  @ObservationIgnored private let preferences: any ShortcutPreferences
  @ObservationIgnored private let hotKey: any PanelHotKeyRegistering
  @ObservationIgnored private let dialog: any ShortcutDialogPresenting
  @ObservationIgnored private let panel: PanelViewModel

  private(set) var current: PanelShortcut?
  /// False when the system refused the stored one at launch.
  private(set) var isWorking = false

  init(
    preferences: any ShortcutPreferences, hotKey: any PanelHotKeyRegistering,
    dialog: any ShortcutDialogPresenting, panel: PanelViewModel
  ) {
    self.preferences = preferences
    self.hotKey = hotKey
    self.dialog = dialog
    self.panel = panel
  }

  /// At launch. One that is refused stays stored: the app that has it may be gone next time.
  func restore() {
    current = preferences.panelShortcut
    isWorking = current.map(hotKey.register) ?? false
  }

  /// False when the system refuses it; the previous one then stays as it was.
  @discardableResult
  func set(_ shortcut: PanelShortcut) -> Bool {
    guard hotKey.register(shortcut) else { return false }
    preferences.setPanelShortcut(shortcut)
    current = shortcut
    isWorking = true
    return true
  }

  func remove() {
    hotKey.unregister()
    preferences.setPanelShortcut(nil)
    current = nil
    isWorking = false
  }

  /// Shows the dialog, with the panel hidden and the shortcut doing nothing meanwhile.
  func change() {
    panel.whileDialogIsOpen {
      dialog.recordShortcut(current: current) { set($0) }
    }
  }
}

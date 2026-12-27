import AppKit

/// The panel's window (spec 006 research P6): it can have the keyboard while the other app stays active,
/// and that app's window gets it back when the panel closes.
final class PanelWindow: OverlayPanel {
  /// Receives the panel's keys before any view; returns whether it used them.
  var onKey: ((PanelKey) -> Bool)?
  /// False when a click on a notification opened the panel: NEO is active then, and when that ends the
  /// user has gone to another app (spec 007 research N2).
  var takesKeyboardAgain = true
  private var waitsForDialogEnd = false

  override init() {
    super.init()
    hasShadow = true
  }

  override var canBecomeKey: Bool { true }

  /// Shows the window with the keyboard. After one of NEO's dialogs NEO is still the active app for a
  /// moment, and macOS takes the keyboard away when that ends: then it is taken once more.
  func takeKeyboard() {
    makeKeyAndOrderFront(nil)
    guard takesKeyboardAgain, NSApplication.shared.isActive, !waitsForDialogEnd else { return }
    waitsForDialogEnd = true
    NotificationCenter.default.addObserver(
      self, selector: #selector(appResignedActive),
      name: NSApplication.didResignActiveNotification, object: nil)
  }

  override func orderOut(_ sender: Any?) {
    stopWaiting()
    super.orderOut(sender)
  }

  @objc private func appResignedActive() {
    stopWaiting()
    if isVisible { makeKey() }
  }

  private func stopWaiting() {
    guard waitsForDialogEnd else { return }
    waitsForDialogEnd = false
    NotificationCenter.default.removeObserver(
      self, name: NSApplication.didResignActiveNotification, object: nil)
  }

  static func key(for event: NSEvent) -> PanelKey? {
    let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
    if flags == .command {
      // Key codes of 1 to 4: on some layouts those keys type a digit only with Shift.
      switch event.keyCode {
      case 18: return .tab(.now)
      case 19: return .tab(.features)
      case 20: return .tab(.agents)
      case 21: return .tab(.environment)
      // What the key gives with Command: on a Russian or Greek keyboard it types C only then.
      default: return event.characters?.lowercased() == "c" ? .copy : nil
      }
    }
    if flags == .shift { return event.keyCode == 48 ? .previousRow : nil }
    guard flags.isEmpty else { return nil }
    switch event.keyCode {
    case 53: return .escape
    case 123: return .previousTab
    case 124: return .nextTab
    case 125: return .down
    case 126: return .up
    case 48: return .nextRow
    case 115: return .first
    case 119: return .last
    case 36, 76, 49: return .activate
    default: return nil
    }
  }

  override func sendEvent(_ event: NSEvent) {
    if event.type == .keyDown, let key = Self.key(for: event), onKey?(key) == true { return }
    super.sendEvent(event)
  }

  /// NEO has no Edit menu, which is what gives ⌘C to selected text in other apps.
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if super.performKeyEquivalent(with: event) { return true }
    guard event.type == .keyDown, let key = Self.key(for: event) else { return false }
    if key == .copy {
      // Text selected with the pointer comes before the highlighted command.
      let before = NSPasteboard.general.changeCount
      firstResponder?.tryToPerform(#selector(NSText.copy(_:)), with: self)
      if NSPasteboard.general.changeCount != before { return true }
    }
    return onKey?(key) ?? false
  }
}

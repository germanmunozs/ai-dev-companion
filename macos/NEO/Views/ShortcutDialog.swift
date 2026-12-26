import AppKit
import NEOCore

/// The dialog that records the panel's shortcut (spec 006 contracts/ui-surface.md, *Shortcut dialog*).
@MainActor
struct ShortcutDialog: ShortcutDialogPresenting {
  private let text = StatusText()

  func recordShortcut(current: PanelShortcut?, use: (PanelShortcut) -> Bool) {
    let alert = NSAlert()
    alert.messageText = text.localized("dialog.shortcut.title")
    alert.informativeText = text.localized("dialog.shortcut.message")
    let accept = alert.addButton(withTitle: text.localized("dialog.ok"))
    alert.addButton(withTitle: text.localized("dialog.cancel"))
    let field = ShortcutField(shortcut: current, text: text)
    accept.isEnabled = current != nil
    field.onChange = { accept.isEnabled = true }
    alert.accessoryView = field
    alert.window.initialFirstResponder = field
    TargetDialogs.whileActive {
      while alert.runModal() == .alertFirstButtonReturn {
        guard let shortcut = field.shortcut, !use(shortcut) else { return }
        // Refused: say so and let the user try another one.
        alert.alertStyle = .critical
        alert.informativeText = text.shortcutRefused(shortcut.display)
        alert.layout()
      }
    }
  }
}

/// Shows the combination pressed. It listens only to NEO's own key events, so it needs no permission.
final class ShortcutField: NSView {
  private(set) var shortcut: PanelShortcut?
  var onChange: () -> Void = {}
  private let text: StatusText
  private let label = NSTextField(labelWithString: "")

  init(shortcut: PanelShortcut?, text: StatusText) {
    self.shortcut = shortcut
    self.text = text
    super.init(frame: NSRect(x: 0, y: 0, width: 260, height: 32))
    label.alignment = .center
    label.font = .systemFont(ofSize: 16)
    label.frame = NSRect(x: 4, y: 5, width: 252, height: 22)
    label.setAccessibilityElement(false)
    addSubview(label)
    setAccessibilityElement(true)
    setAccessibilityRole(.textField)
    setAccessibilityLabel(text.localized("dialog.shortcut.field"))
    show()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("not used")
  }

  private func show() {
    label.stringValue = shortcut?.display ?? text.localized("dialog.shortcut.placeholder")
    label.textColor = shortcut == nil ? .secondaryLabelColor : .labelColor
    setAccessibilityValue(label.stringValue)
  }

  // MARK: Focus

  override var acceptsFirstResponder: Bool { true }
  override var focusRingMaskBounds: NSRect { bounds }
  override func drawFocusRingMask() { box.fill() }
  override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(self) }

  private var box: NSBezierPath { NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6) }

  override func draw(_ dirtyRect: NSRect) {
    NSColor.textBackgroundColor.setFill()
    box.fill()
    NSColor.separatorColor.setStroke()
    box.stroke()
  }

  // MARK: Keys

  override func keyDown(with event: NSEvent) {
    if !record(event) { super.keyDown(with: event) }
  }

  /// Combinations with Command arrive here, before the dialog's buttons.
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if event.type == .keyDown, window?.firstResponder === self, record(event) { return true }
    return super.performKeyEquivalent(with: event)
  }

  /// False for a key without Command, Control or Option: Return and Escape stay the dialog's.
  func record(_ event: NSEvent) -> Bool {
    let pairs: [(NSEvent.ModifierFlags, PanelShortcut.Modifiers)] = [
      (.command, .command), (.control, .control), (.option, .option), (.shift, .shift),
    ]
    let modifiers = pairs.reduce(into: PanelShortcut.Modifiers()) {
      if event.modifierFlags.contains($1.0) { $0.insert($1.1) }
    }
    guard
      let shortcut = PanelShortcut(
        keyCode: UInt32(event.keyCode), modifiers: modifiers, keyLabel: keyName(event))
    else { return false }
    self.shortcut = shortcut
    show()
    NSAccessibility.post(element: self, notification: .valueChanged)
    onChange()
    return true
  }

  /// Keys whose character cannot be shown.
  private static let names: [UInt16: String] = [
    36: "↩", 76: "⌤", 48: "⇥", 51: "⌫", 117: "⌦", 53: "⎋", 123: "←", 124: "→", 125: "↓",
    126: "↑", 115: "↖", 119: "↘", 116: "⇞", 121: "⇟", 122: "F1", 120: "F2", 99: "F3", 118: "F4",
    96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
    105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
  ]

  private func keyName(_ event: NSEvent) -> String {
    if event.keyCode == 49 { return text.localized("key.space") }
    if let name = Self.names[event.keyCode] { return name }
    let characters = PlainText.singleLine(event.characters(byApplyingModifiers: []) ?? "")
    // A dead key gives no character.
    return characters.allSatisfy(\.isWhitespace) ? "(\(event.keyCode))" : characters.uppercased()
  }
}

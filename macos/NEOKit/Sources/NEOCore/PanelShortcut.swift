/// The global shortcut that opens and closes the panel (spec 006 FR-019, data-model.md).
public struct PanelShortcut: Sendable, Equatable {
  public struct Modifiers: OptionSet, Sendable, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let command = Modifiers(rawValue: 1)
    public static let control = Modifiers(rawValue: 2)
    public static let option = Modifiers(rawValue: 4)
    public static let shift = Modifiers(rawValue: 8)
  }

  private static let all: Modifiers = [.command, .control, .option, .shift]

  /// The hardware key code.
  public let keyCode: UInt32
  public let modifiers: Modifiers
  /// The key's name when it was recorded; it is only shown.
  public let keyLabel: String

  /// Nil without Command, Control or Option, with a key code no key has, or without a short label.
  public init?(keyCode: UInt32, modifiers: Modifiers, keyLabel: String) {
    let label = PlainText.singleLine(keyLabel)
    guard keyCode < 0x80, modifiers.isSubset(of: Self.all),
      !modifiers.isDisjoint(with: [.command, .control, .option]),
      !label.allSatisfy(\.isWhitespace), label.count <= 20
    else { return nil }
    self.keyCode = keyCode
    self.modifiers = modifiers
    self.keyLabel = label
  }

  /// As macOS writes shortcuts, for example "⌃⌥N".
  public var display: String {
    let symbols: [(Modifiers, String)] = [
      (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
    ]
    return symbols.filter { modifiers.contains($0.0) }.map(\.1).joined() + keyLabel
  }

  /// The label can change with the keyboard layout; the combination does not.
  public func hasSameKeys(as other: PanelShortcut) -> Bool {
    keyCode == other.keyCode && modifiers == other.modifiers
  }
}

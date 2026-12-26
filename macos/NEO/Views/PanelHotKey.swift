import Carbon.HIToolbox
import NEOCore

/// The global hot key (spec 006 research P9). `RegisterEventHotKey` is public and needs no permission;
/// AppKit has no equivalent. This is the only file that may import Carbon (CLAUDE.md rule 8, gate G8 A6).
@MainActor
final class PanelHotKey: PanelHotKeyRegistering {
  /// "NEOp": tells NEO's hot key from any other.
  private static let signature: OSType = 0x4E45_4F70

  private let onPress: @MainActor () -> Void
  private var handler: EventHandlerRef?
  private var registered: (shortcut: PanelShortcut, reference: EventHotKeyRef)?
  private var lastID: UInt32 = 0

  init(onPress: @escaping @MainActor () -> Void) {
    self.onPress = onPress
  }

  isolated deinit {
    unregister()
    if let handler { RemoveEventHandler(handler) }
  }

  func register(_ shortcut: PanelShortcut) -> Bool {
    // Exclusive: NEO's own registration would refuse it.
    if let registered, registered.shortcut.hasSameKeys(as: shortcut) { return true }
    guard installHandler() else { return false }
    var reference: EventHotKeyRef?
    let status = RegisterEventHotKey(
      shortcut.keyCode, Self.carbonModifiers(shortcut.modifiers),
      EventHotKeyID(signature: Self.signature, id: lastID + 1), GetApplicationEventTarget(),
      OptionBits(kEventHotKeyExclusive), &reference)
    guard status == noErr, let reference else { return false }
    // Only now the previous one can go (FR-020).
    unregister()
    lastID += 1
    registered = (shortcut, reference)
    return true
  }

  func unregister() {
    if let registered { UnregisterEventHotKey(registered.reference) }
    registered = nil
  }

  private func installHandler() -> Bool {
    guard handler == nil else { return true }
    var pressed = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let status = InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, context in
        guard let event, let context else { return OSStatus(eventNotHandledErr) }
        var id = EventHotKeyID()
        let status = GetEventParameter(
          event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
          MemoryLayout<EventHotKeyID>.size, nil, &id)
        guard status == noErr else { return status }
        let hotKey = Unmanaged<PanelHotKey>.fromOpaque(context).takeUnretainedValue()
        let pressedID = id
        // Carbon delivers the application's events on the main thread.
        return MainActor.assumeIsolated { hotKey.pressed(pressedID) }
      }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), &handler)
    return status == noErr
  }

  private func pressed(_ id: EventHotKeyID) -> OSStatus {
    guard registered != nil, id.signature == Self.signature, id.id == lastID else {
      return OSStatus(eventNotHandledErr)
    }
    onPress()
    return noErr
  }

  private static func carbonModifiers(_ modifiers: PanelShortcut.Modifiers) -> UInt32 {
    let pairs: [(PanelShortcut.Modifiers, Int)] = [
      (.command, cmdKey), (.control, controlKey), (.option, optionKey), (.shift, shiftKey),
    ]
    return pairs.reduce(0) { $1.0.isSubset(of: modifiers) ? $0 | UInt32($1.1) : $0 }
  }
}

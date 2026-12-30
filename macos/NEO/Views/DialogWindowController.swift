import AppKit
import NEOCore
import SwiftUI

/// The window of a NEO dialog that is not modal (spec 008 research H1). It takes the keyboard without making
/// NEO the active app, so macOS never leaves the space the user is in, and the app that had the keyboard gets
/// it back when NEO's last window closes.
final class DialogWindow: NSPanel {
  init() {
    super.init(
      contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered,
      defer: true)
    level = .floating
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    hidesOnDeactivate = false
    isReleasedWhenClosed = false
  }

  override var canBecomeKey: Bool { true }

  private var leaving: (any NSObjectProtocol)?
  private var events = NotificationCenter.default

  /// The one the user sees in front, if any is open.
  static var inFront: DialogWindow? {
    NSApplication.shared.windows.compactMap { $0 as? DialogWindow }.filter(\.isVisible)
      .min { $0.orderedIndex < $1.orderedIndex }
  }

  /// A modal dialog on top of this one ended. NEO is still the active app for a moment, and macOS takes the
  /// keyboard away when that ends: then it is taken again, once. Tests replace both arguments.
  func takeKeyboardWhenNEOLeaves(
    events: NotificationCenter = .default,
    take: @escaping @MainActor (DialogWindow) -> Void = { $0.makeKey() }
  ) {
    stopWaiting()
    self.events = events
    leaving = events.addObserver(
      forName: NSApplication.didResignActiveNotification, object: nil, queue: nil
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self else { return }
        self.stopWaiting()
        take(self)
      }
    }
  }

  private func stopWaiting() {
    if let leaving { events.removeObserver(leaving) }
    leaving = nil
  }

  override func orderOut(_ sender: Any?) {
    stopWaiting()
    super.orderOut(sender)
  }

  /// Escape closes it from any field or button. While a text is being composed, for example in Japanese, the
  /// key is the input method's.
  override func sendEvent(_ event: NSEvent) {
    if event.type == .keyDown, event.keyCode == 53,
      event.modifierFlags.isDisjoint(with: [.command, .control, .option, .shift]),
      (firstResponder as? any NSTextInputClient)?.hasMarkedText() != true
    {
      performClose(nil)
      return
    }
    super.sendEvent(event)
  }

  /// NEO has no Edit menu, which is what gives these keys to text fields in other apps.
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if super.performKeyEquivalent(with: event) { return true }
    guard event.type == .keyDown, let action = Self.editAction(for: event) else { return false }
    return firstResponder?.tryToPerform(action, with: self) ?? false
  }

  private static func editAction(for event: NSEvent) -> Selector? {
    let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
    // What the key gives with Command: on a Russian or Greek keyboard it types these letters only then.
    let key = event.characters?.lowercased()
    if flags == [.command, .shift] { return key == "z" ? Selector(("redo:")) : nil }
    guard flags == .command else { return nil }
    switch key {
    case "x": return #selector(NSText.cut(_:))
    case "c": return #selector(NSText.copy(_:))
    case "v": return #selector(NSText.paste(_:))
    case "a": return #selector(NSText.selectAll(_:))
    case "z": return Selector(("undo:"))
    default: return nil
    }
  }
}

/// Shows and hides a dialog's window as its ViewModel says. The content exists only while the dialog
/// is open.
@MainActor
final class DialogWindowController: NSObject, NSWindowDelegate {
  private struct Shown: Equatable {
    var isOpen: Bool
    var isRunning: Bool
    var title: String
  }

  let window = DialogWindow()
  private let model: any DialogModel
  private let content: @MainActor () -> NSViewController
  private let near: @MainActor () -> LayoutRect?
  private let takeKeyboard: @MainActor (NSWindow) -> Void
  private var loop: ObservationLoop?

  convenience init(
    model: DecisionViewModel, near: @escaping @MainActor () -> LayoutRect?,
    takeKeyboard: @escaping @MainActor (NSWindow) -> Void = { $0.makeKeyAndOrderFront(nil) }
  ) {
    self.init(
      model: model, content: { Self.host(DecisionView(model: model)) }, near: near,
      takeKeyboard: takeKeyboard)
  }

  convenience init(
    model: ApproverViewModel, near: @escaping @MainActor () -> LayoutRect?,
    takeKeyboard: @escaping @MainActor (NSWindow) -> Void = { $0.makeKeyAndOrderFront(nil) }
  ) {
    self.init(
      model: model, content: { Self.host(ApproverView(model: model)) }, near: near,
      takeKeyboard: takeKeyboard)
  }

  private static func host(_ view: some View) -> NSViewController {
    let content = NSHostingController(rootView: view)
    // The window follows the size of the content.
    content.sizingOptions = .preferredContentSize
    return content
  }

  /// `near` is where NEO is: the dialog opens on that display. Tests replace `takeKeyboard`.
  private init(
    model: any DialogModel, content: @escaping @MainActor () -> NSViewController,
    near: @escaping @MainActor () -> LayoutRect?,
    takeKeyboard: @escaping @MainActor (NSWindow) -> Void
  ) {
    self.model = model
    self.content = content
    self.near = near
    self.takeKeyboard = takeKeyboard
    super.init()
    window.delegate = self
    loop = observeChanges(
      self,
      read: { _ in
        Shown(
          isOpen: model.isOpen, isRunning: model.isRunning, title: model.title)
      },
      onChange: { controller, shown in controller.apply(shown) })
  }

  isolated deinit {
    loop?.cancel()
  }

  var hasContent: Bool { window.contentViewController != nil }

  private func apply(_ shown: Shown) {
    guard shown.isOpen else {
      window.orderOut(nil)
      window.contentViewController = nil
      return
    }
    window.title = shown.title
    window.standardWindowButton(.closeButton)?.isEnabled = !shown.isRunning
    guard !hasContent else { return }
    let content = content()
    window.contentViewController = content
    window.setContentSize(content.view.fittingSize)
    place()
    takeKeyboard(window)
  }

  /// In the middle of NEO's display, a bit above its center.
  private func place() {
    guard let neo = near().map({ CGRect($0) }),
      let screen = NSScreen.screens.first(where: { $0.frame.intersects(neo) })
    else { return window.center() }
    let area = screen.visibleFrame
    let size = window.frame.size
    window.setFrameOrigin(
      NSPoint(
        x: area.midX - size.width / 2,
        y: max(area.minY, area.maxY - size.height - (area.height - size.height) / 3)))
  }

  /// The close button and Escape. The window hides when the ViewModel closes, which it does not do while the
  /// command runs.
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    model.close()
    return false
  }
}

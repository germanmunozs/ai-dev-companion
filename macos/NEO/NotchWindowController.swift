import AppKit
import NEOCore
import SwiftUI
import os

/// Hosts NEO's face in the panel. For VoiceOver it is one element: role button, label "NEO", value
/// = the full status text; pressing it opens the menu (FR-019, research R6).
final class NEOHostingView: NSHostingView<NEOFaceView> {
  /// Builds NEO's menu when it opens (research R6).
  var makeMenu: (() -> NSMenu)?
  /// The texts for the accessibility label and value; tests pass a language bundle.
  var statusText = StatusText()
  /// The accessibility press action; by default it opens the menu below NEO.
  var onPress: (() -> Void)?

  private var statusValue = ""

  /// Shows `status` to accessibility clients.
  func show(_ status: NEOStatus) {
    statusValue = statusText.full(status)
    NSAccessibility.post(element: self, notification: .valueChanged)
  }

  /// A primary click on NEO does nothing; Control-click opens the menu (R6).
  override func mouseDown(with event: NSEvent) {
    if event.modifierFlags.contains(.control) { showMenu(for: event) }
  }

  /// A secondary click opens the menu (R6).
  override func rightMouseDown(with event: NSEvent) {
    showMenu(for: event)
  }

  private func showMenu(for event: NSEvent) {
    guard let menu = makeMenu?() else { return }
    NSMenu.popUpContextMenu(menu, with: event, for: self)
  }

  /// Opens the menu just below NEO, for the keyboard and VoiceOver.
  func showMenuBelow() {
    guard let menu = makeMenu?() else { return }
    // The menu's top-left corner goes 4 pt below the view's bottom edge, which is maxY in a flipped
    // view (`NSHostingView` is flipped).
    let below = isFlipped ? bounds.maxY + 4 : bounds.minY - 4
    menu.popUp(positioning: nil, at: NSPoint(x: 0, y: below), in: self)
  }

  // MARK: Accessibility

  override func isAccessibilityElement() -> Bool { true }
  override func accessibilityRole() -> NSAccessibility.Role? { .button }
  override func accessibilityLabel() -> String? { statusText.localized("accessibility.label") }
  override func accessibilityValue() -> Any? { statusValue }
  override func accessibilityChildren() -> [Any]? { nil }

  override func accessibilityPerformPress() -> Bool {
    if let onPress {
      onPress()
    } else {
      showMenuBelow()
    }
    return true
  }

  override func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
    if selector == #selector(NSView.accessibilityPerformPress) { return true }
    return super.isAccessibilitySelectorAllowed(selector)
  }

  /// The panel never activates the app, so the first click must reach the view.
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Places the panel where `NotchLayout` says and shows the status the app passes in (research R2–R4).
@MainActor
final class NotchWindowController {
  private let panel = NotchPanel()
  private let model = NotchViewModel()
  private let hostingView: NEOHostingView
  private var observers: [(center: NotificationCenter, token: any NSObjectProtocol)] = []
  private var pendingRelayout: Task<Void, Never>?

  /// Bursts of screen notifications are coalesced into one relayout after this delay (R4), well
  /// inside FR-005's 2 s.
  static let relayoutDelay: Duration = .milliseconds(200)

  init() {
    hostingView = NEOHostingView(rootView: NEOFaceView(model: model))
    // The window's size comes from the placement, never from the SwiftUI content.
    hostingView.sizingOptions = []
    panel.contentView = hostingView
    observe(NSApplication.didChangeScreenParametersNotification, on: .default)
    observe(NSWorkspace.didWakeNotification, on: NSWorkspace.shared.notificationCenter)
  }

  isolated deinit {
    pendingRelayout?.cancel()
    for observer in observers {
      observer.center.removeObserver(observer.token)
    }
  }

  /// FR-005, R4: display connected, disconnected or rearranged, lid closed or opened, resolution or
  /// scaling changed, or the Mac woke up.
  private func observe(_ name: Notification.Name, on center: NotificationCenter) {
    let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
      Log.layout.info("Received \(name.rawValue, privacy: .public)")
      MainActor.assumeIsolated {
        self?.scheduleRelayout()
      }
    }
    observers.append((center, token))
  }

  private func scheduleRelayout() {
    pendingRelayout?.cancel()
    pendingRelayout = Task { [weak self] in
      try? await Task.sleep(for: Self.relayoutDelay)
      guard !Task.isCancelled else { return }
      self?.applyPlacement()
    }
  }

  /// Builds NEO's menu each time it opens.
  var makeMenu: (() -> NSMenu)? {
    get { hostingView.makeMenu }
    set { hostingView.makeMenu = newValue }
  }

  /// Shows `status` and makes sure the panel is placed and on screen.
  func show(_ status: NEOStatus) {
    model.status = status
    hostingView.show(status)
    // Placed once here; later placements follow screen changes (R4), not every refresh.
    if model.placement == nil { applyPlacement() }
  }

  /// Reads the screens, computes the placement and applies it. Without a placement the panel is
  /// ordered out.
  func applyPlacement() {
    let screens = ScreenReader.screens()
    guard let placement = NotchLayout.placement(for: screens) else {
      Log.layout.notice("No placement for \(screens.count, privacy: .public) screen(s); NEO hidden")
      model.placement = nil
      panel.orderOut(nil)
      return
    }
    model.placement = placement
    panel.setFrame(CGRect(placement.windowFrame), display: true)
    // Shown without activating the app (FR-006).
    panel.orderFrontRegardless()
    Log.layout.info(
      "Placed NEO (\(String(describing: placement.mode), privacy: .public)) on display \(placement.screenID, privacy: .public)"
    )
  }
}

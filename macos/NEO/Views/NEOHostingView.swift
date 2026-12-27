import AppKit
import NEOCore
import SwiftUI

/// Hosts NEO's face in the panel. For VoiceOver it is one element: role button, label "NEO", value
/// = the full status text; pressing it opens the panel (spec 001 FR-019, spec 006 FR-010). Label and value come
/// from the face's `NEOViewModel` (spec 003 FR-009).
final class NEOHostingView: NSHostingView<NEOFaceView> {
  /// NEO's menu, rendered from its entries each time it opens (research R6; spec 003 research M5).
  var menuViewModel: MenuViewModel?
  /// The bubble that follows the pointer on NEO (spec 006 FR-008).
  var bubbleViewModel: BubbleViewModel?
  /// The panel a primary click or a VoiceOver press opens and closes (spec 006 FR-010).
  var panelViewModel: PanelViewModel?
  /// Posts VoiceOver's `valueChanged`; tests replace it to count the posts.
  var postValueChanged: (NEOHostingView) -> Void = { view in
    NSAccessibility.post(element: view, notification: .valueChanged)
  }

  private var viewModel: NEOViewModel { rootView.model }
  private var postedRevision = 0
  private var revisionLoop: ObservationLoop?
  /// Kept here: a tracking area does not retain its owner.
  private var pointerTracker: PointerTracker?

  required init(rootView: NEOFaceView) {
    super.init(rootView: rootView)
    trackPointer()
    followStatusRevision()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("NEOHostingView is created in code")
  }

  isolated deinit {
    revisionLoop?.cancel()
  }

  /// Follows the pointer also while another app is active, which is always: NEO never activates.
  private func trackPointer() {
    let tracker = PointerTracker(
      onEnter: { [weak self] in self?.bubbleViewModel?.pointerEntered() },
      onExit: { [weak self] in self?.bubbleViewModel?.pointerLeft() })
    pointerTracker = tracker
    addTrackingArea(
      NSTrackingArea(
        rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
        owner: tracker))
  }

  /// v0.1.0 posted `valueChanged` for each published status, an equal one included: one post per
  /// revision, even when two arrive in one main-actor turn (research M2, M14).
  private func followStatusRevision() {
    postedRevision = viewModel.statusRevision
    revisionLoop = observeChanges(
      self, read: { $0.viewModel.statusRevision },
      onChange: { view, revision in
        let count = max(0, revision - view.postedRevision)
        view.postedRevision = revision
        for _ in 0..<count { view.postValueChanged(view) }
      })
  }

  /// Builds the menu and calls `show`, which returns when the menu closes; false without a menu.
  @discardableResult
  private func withMenu(_ show: (NSMenu) -> Void) -> Bool {
    guard let menuViewModel else { return false }
    menuViewModel.menuWillOpen()
    let open = OpenMenu(menuViewModel) { [weak menuViewModel] intent in
      menuViewModel?.perform(intent)
    }
    show(open.menu)
    open.close()
    return true
  }

  /// A primary click opens or closes the panel; Control-click opens the menu.
  override func mouseDown(with event: NSEvent) {
    bubbleViewModel?.pointerPressed()
    if event.modifierFlags.contains(.control) {
      showMenu(for: event)
    } else {
      panelViewModel?.toggle()
    }
  }

  /// A secondary click opens the menu (R6).
  override func rightMouseDown(with event: NSEvent) {
    bubbleViewModel?.pointerPressed()
    showMenu(for: event)
  }

  private func showMenu(for event: NSEvent) {
    withMenu { NSMenu.popUpContextMenu($0, with: event, for: self) }
  }

  /// Opens the menu just below NEO, for VoiceOver; false without a menu.
  private func showMenuBelow() -> Bool {
    // The menu's top-left corner goes 4 pt below the view's bottom edge, which is maxY in a flipped
    // view (`NSHostingView` is flipped).
    let below = isFlipped ? bounds.maxY + 4 : bounds.minY - 4
    return withMenu { $0.popUp(positioning: nil, at: NSPoint(x: 0, y: below), in: self) }
  }

  // MARK: Accessibility

  override func isAccessibilityElement() -> Bool { true }
  override func accessibilityRole() -> NSAccessibility.Role? { .button }
  override func accessibilityLabel() -> String? { viewModel.accessibilityLabel }
  override func accessibilityValue() -> Any? { viewModel.accessibilityValue }
  override func accessibilityChildren() -> [Any]? { nil }

  override func accessibilityPerformPress() -> Bool {
    guard let panelViewModel else { return false }
    panelViewModel.toggle()
    return true
  }

  override func accessibilityPerformShowMenu() -> Bool { showMenuBelow() }

  override func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
    if selector == #selector(NSView.accessibilityPerformPress)
      || selector == #selector(NSView.accessibilityPerformShowMenu)
    {
      return true
    }
    return super.isAccessibilitySelectorAllowed(selector)
  }

  /// The panel never activates the app, so the first click must reach the view.
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Owns NEO's tracking area. Not the hosting view itself, which SwiftUI already uses as the owner of
/// its own areas.
@MainActor
final class PointerTracker: NSResponder {
  let onEnter: () -> Void
  let onExit: () -> Void

  init(onEnter: @escaping () -> Void, onExit: @escaping () -> Void) {
    self.onEnter = onEnter
    self.onExit = onExit
    super.init()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("PointerTracker is created in code")
  }

  override func mouseEntered(with event: NSEvent) { onEnter() }
  override func mouseExited(with event: NSEvent) { onExit() }
}

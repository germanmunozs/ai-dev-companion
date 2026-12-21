import AppKit
import NEOCore
import SwiftUI

/// Hosts NEO's face in the panel. For VoiceOver it is one element: role button, label "NEO", value
/// = the full status text; pressing it opens the menu (FR-019, research R6). Label and value come
/// from the face's `NEOViewModel` (spec 003 FR-009).
final class NEOHostingView: NSHostingView<NEOFaceView> {
  /// NEO's menu, rendered from its entries each time it opens (research R6; spec 003 research M5).
  var menuViewModel: MenuViewModel?
  /// The accessibility press action; by default it opens the menu below NEO.
  var onPress: (() -> Void)?
  /// Posts VoiceOver's `valueChanged`; tests replace it to count the posts.
  var postValueChanged: (NEOHostingView) -> Void = { view in
    NSAccessibility.post(element: view, notification: .valueChanged)
  }

  private var viewModel: NEOViewModel { rootView.model }
  private var postedRevision = 0
  private var revisionLoop: ObservationLoop?

  required init(rootView: NEOFaceView) {
    super.init(rootView: rootView)
    followStatusRevision()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("NEOHostingView is created in code")
  }

  isolated deinit {
    revisionLoop?.cancel()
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

  private func makeMenu() -> NSMenu? {
    guard let menuViewModel else { return nil }
    return StatusMenu.makeMenu(entries: menuViewModel.entries) { [weak menuViewModel] intent in
      menuViewModel?.perform(intent)
    }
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
    guard let menu = makeMenu() else { return }
    NSMenu.popUpContextMenu(menu, with: event, for: self)
  }

  /// Opens the menu just below NEO, for the keyboard and VoiceOver.
  func showMenuBelow() {
    guard let menu = makeMenu() else { return }
    // The menu's top-left corner goes 4 pt below the view's bottom edge, which is maxY in a flipped
    // view (`NSHostingView` is flipped).
    let below = isFlipped ? bounds.maxY + 4 : bounds.minY - 4
    menu.popUp(positioning: nil, at: NSPoint(x: 0, y: below), in: self)
  }

  // MARK: Accessibility

  override func isAccessibilityElement() -> Bool { true }
  override func accessibilityRole() -> NSAccessibility.Role? { .button }
  override func accessibilityLabel() -> String? { viewModel.accessibilityLabel }
  override func accessibilityValue() -> Any? { viewModel.accessibilityValue }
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

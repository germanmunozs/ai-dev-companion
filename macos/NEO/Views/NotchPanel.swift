import AppKit

/// NEO's window (research R2): a borderless, non-activating panel above the menu bar, on every Space
/// and over full-screen apps, that never becomes key or main. Its background is clear, so clicks on
/// its transparent pixels reach what is underneath (FR-006).
final class NotchPanel: NSPanel {
  /// Above the menu bar (`.mainMenu`), below the menus it opens. The one value expected to need tuning
  /// on hardware (R2, quickstart M1).
  static let windowLevel: NSWindow.Level = .statusBar

  init() {
    super.init(
      contentRect: .zero,
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: true)
    level = Self.windowLevel
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    hidesOnDeactivate = false
    isOpaque = false
    backgroundColor = .clear
    hasShadow = false
    isMovable = false
    isReleasedWhenClosed = false
  }

  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}

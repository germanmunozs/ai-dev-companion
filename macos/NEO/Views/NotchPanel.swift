import AppKit

/// What NEO's windows share (spec 001 research R2, spec 006 research P6): a borderless, non-activating
/// panel above the menu bar, on every Space and over full-screen apps, that never becomes key or main and
/// appears without animation. Its background is clear.
class OverlayPanel: NSPanel {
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
    animationBehavior = .none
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

/// NEO's window. Clicks on its transparent pixels reach what is underneath (FR-006).
final class NotchPanel: OverlayPanel {}

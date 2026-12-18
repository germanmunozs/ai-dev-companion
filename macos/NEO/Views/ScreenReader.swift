import AppKit
import NEOCore

/// Reads the displays from `NSScreen` into the plain `ScreenDescriptor` values of `NEOCore`, using only
/// public API (FR-008, research R3).
@MainActor
enum ScreenReader {
  /// Every screen in `NSScreen.screens`, in order. The first one is the primary display (the main
  /// display of System Settings > Displays).
  static func screens() -> [ScreenDescriptor] {
    NSScreen.screens.enumerated().map { index, screen in
      describe(screen, isPrimary: index == 0)
    }
  }

  static func describe(_ screen: NSScreen, isPrimary: Bool) -> ScreenDescriptor {
    let displayID = displayID(of: screen)
    return ScreenDescriptor(
      id: displayID ?? 0,
      frame: LayoutRect(screen.frame),
      visibleFrame: LayoutRect(screen.visibleFrame),
      safeAreaTop: screen.safeAreaInsets.top,
      // Passed as reported: `NotchLayout` uses only their widths, measured from the frame's edges,
      // so their coordinate space does not matter (R3, pinned by NotchLayoutTests).
      auxiliaryTopLeft: screen.auxiliaryTopLeftArea.map(LayoutRect.init),
      auxiliaryTopRight: screen.auxiliaryTopRightArea.map(LayoutRect.init),
      isBuiltin: displayID.map { CGDisplayIsBuiltin($0) != 0 } ?? false,
      isPrimary: isPrimary,
      menuBarFallbackHeight: NSStatusBar.system.thickness
    )
  }

  /// The display's `NSScreenNumber`.
  private static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
    let key = NSDeviceDescriptionKey("NSScreenNumber")
    return (screen.deviceDescription[key] as? NSNumber)?.uint32Value
  }
}

/// The displays as NEOViewModel reads them (spec 003 research M3).
struct LiveScreens: ScreenProviding {
  func screens() -> [ScreenDescriptor] { ScreenReader.screens() }
}

extension LayoutRect {
  init(_ rect: CGRect) {
    self.init(
      x: rect.origin.x, y: rect.origin.y, width: rect.size.width, height: rect.size.height)
  }
}

extension CGRect {
  init(_ rect: LayoutRect) {
    self.init(x: rect.x, y: rect.y, width: rect.width, height: rect.height)
  }
}

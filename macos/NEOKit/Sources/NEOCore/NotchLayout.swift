import Foundation

/// A rectangle of plain `Double`s. `NEOCore` imports only Foundation, where `LayoutRect` lacks its
/// CoreGraphics conformances (`Equatable`), so the layout uses its own type; the app converts.
public struct LayoutRect: Sendable, Equatable {
  public var x: Double
  public var y: Double
  public var width: Double
  public var height: Double

  public init(x: Double, y: Double, width: Double, height: Double) {
    self.x = x
    self.y = y
    self.width = width
    self.height = height
  }

  public var minX: Double { x }
  public var maxX: Double { x + width }
  public var minY: Double { y }
  public var maxY: Double { y + height }
  public var isEmpty: Bool { width <= 0 || height <= 0 }

  /// Whether `other` lies entirely inside this rectangle (edges included).
  public func contains(_ other: LayoutRect) -> Bool {
    other.minX >= minX && other.maxX <= maxX && other.minY >= minY && other.maxY <= maxY
  }
}

/// A display as the app reads it from `NSScreen` (data-model.md, *ScreenDescriptor and Placement*).
/// Plain values, so the layout is tested without hardware. Rectangles use AppKit's global screen
/// space: origin at the bottom-left, y growing upwards.
public struct ScreenDescriptor: Sendable, Equatable {
  /// The display's `NSScreenNumber`.
  public var id: UInt32
  public var frame: LayoutRect
  public var visibleFrame: LayoutRect
  /// `NSScreen.safeAreaInsets.top`: the notch height on a display with a notch, else 0.
  public var safeAreaTop: Double
  /// `NSScreen.auxiliaryTopLeftArea`, as reported.
  public var auxiliaryTopLeft: LayoutRect?
  /// `NSScreen.auxiliaryTopRightArea`, as reported.
  public var auxiliaryTopRight: LayoutRect?
  public var isBuiltin: Bool
  public var isPrimary: Bool
  /// `NSStatusBar.system.thickness`, the menu bar height to use when the menu bar is hidden.
  public var menuBarFallbackHeight: Double

  public init(
    id: UInt32,
    frame: LayoutRect,
    visibleFrame: LayoutRect,
    safeAreaTop: Double,
    auxiliaryTopLeft: LayoutRect?,
    auxiliaryTopRight: LayoutRect?,
    isBuiltin: Bool,
    isPrimary: Bool,
    menuBarFallbackHeight: Double
  ) {
    self.id = id
    self.frame = frame
    self.visibleFrame = visibleFrame
    self.safeAreaTop = safeAreaTop
    self.auxiliaryTopLeft = auxiliaryTopLeft
    self.auxiliaryTopRight = auxiliaryTopRight
    self.isBuiltin = isBuiltin
    self.isPrimary = isPrimary
    self.menuBarFallbackHeight = menuBarFallbackHeight
  }

  /// R3: a display has a notch when its top safe area is positive and both auxiliary areas exist.
  public var hasNotch: Bool {
    safeAreaTop > 0 && auxiliaryTopLeft != nil && auxiliaryTopRight != nil
  }

  /// The notch in the global screen space, or nil without a notch. Its edges are the widths of the
  /// auxiliary areas measured from the frame's left and right edges; only the widths are used, so the
  /// result does not depend on the coordinate space the auxiliary areas are reported in (R3).
  public var notchRect: LayoutRect? {
    guard hasNotch, let left = auxiliaryTopLeft, let right = auxiliaryTopRight else { return nil }
    let minX = frame.minX + left.width
    let maxX = frame.maxX - right.width
    guard maxX > minX else { return nil }
    return LayoutRect(x: minX, y: frame.maxY - safeAreaTop, width: maxX - minX, height: safeAreaTop)
  }
}

/// Where and how NEO's window appears.
public struct Placement: Sendable, Equatable {
  public enum Mode: Sendable, Equatable {
    /// The notch plus a black wing on its right (FR-001).
    case notchWing
    /// A black pill centered at the top of a display without a notch (FR-002).
    case pill
  }

  public var screenID: UInt32
  public var mode: Mode
  /// The window's frame in the global screen space.
  public var windowFrame: LayoutRect
  /// Radius of the black shape's bottom corners.
  public var cornerRadius: Double
  /// Where the face is drawn, in window-local coordinates. It is vertically centered, so it is the
  /// same rectangle whether the origin is at the top or at the bottom.
  public var faceRect: LayoutRect

  public init(
    screenID: UInt32, mode: Mode, windowFrame: LayoutRect, cornerRadius: Double,
    faceRect: LayoutRect
  ) {
    self.screenID = screenID
    self.mode = mode
    self.windowFrame = windowFrame
    self.cornerRadius = cornerRadius
    self.faceRect = faceRect
  }
}

/// The pure layout function of research R3 and R4.
public enum NotchLayout {
  /// Width of the wing right of the notch, as a multiple of the notch height (R3).
  static let wingWidthFactor = 1.25
  /// Side of the face, as a fraction of the window height.
  static let faceSizeFactor = 0.8

  /// The placement for the given displays, or nil when no display gets NEO.
  ///
  /// US1 places NEO in the notch wing of the built-in display with a notch. Pill mode and the rest of
  /// FR-003's display choice arrive with US2 (T021); until then a setup without a notched built-in
  /// display gets no placement.
  public static func placement(for screens: [ScreenDescriptor]) -> Placement? {
    guard let screen = screens.first(where: { $0.isBuiltin && $0.hasNotch }),
      let notch = screen.notchRect
    else { return nil }
    return notchWing(on: screen, notch: notch)
  }

  private static func notchWing(on screen: ScreenDescriptor, notch: LayoutRect) -> Placement {
    let height = notch.height
    // Clamped so the window never leaves the screen, even on an unusual geometry.
    let wingWidth = min(wingWidthFactor * height, screen.frame.maxX - notch.maxX)
    let windowFrame = LayoutRect(
      x: notch.minX, y: notch.minY, width: notch.width + wingWidth, height: height)
    let faceSide = min(faceSizeFactor * height, wingWidth)
    let faceRect = LayoutRect(
      x: notch.width + (wingWidth - faceSide) / 2,
      y: (height - faceSide) / 2,
      width: faceSide,
      height: faceSide)
    return Placement(
      screenID: screen.id,
      mode: .notchWing,
      windowFrame: windowFrame,
      cornerRadius: height / 3,
      faceRect: faceRect)
  }
}

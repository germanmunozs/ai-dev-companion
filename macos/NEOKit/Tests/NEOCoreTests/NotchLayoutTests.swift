import Foundation
import Testing

@testable import NEOCore

/// Research R3 and data-model.md (*ScreenDescriptor and Placement*): NEO's window on a display with a
/// notch is the notch plus a black wing on its right.
struct NotchLayoutTests {
  /// A MacBook display as `NSScreen` reports it, at `origin` in the global screen space. The auxiliary
  /// areas are given in the screen's own space (origin at the screen's bottom-left corner) unless
  /// `globalAuxiliaryAreas` is true; the layout must not depend on that choice (R3).
  static func macBook(
    id: UInt32 = 1,
    width: Double,
    height: Double,
    notchWidth: Double,
    notchHeight: Double,
    origin: (x: Double, y: Double) = (0, 0),
    globalAuxiliaryAreas: Bool = false
  ) -> ScreenDescriptor {
    let frame = LayoutRect(x: origin.x, y: origin.y, width: width, height: height)
    let sideWidth = (width - notchWidth) / 2
    let auxiliaryOrigin = globalAuxiliaryAreas ? origin : (x: 0, y: 0)
    let left = LayoutRect(
      x: auxiliaryOrigin.x, y: auxiliaryOrigin.y + height - notchHeight,
      width: sideWidth, height: notchHeight)
    let right = LayoutRect(
      x: auxiliaryOrigin.x + width - sideWidth, y: auxiliaryOrigin.y + height - notchHeight,
      width: sideWidth, height: notchHeight)
    return ScreenDescriptor(
      id: id,
      frame: frame,
      visibleFrame: LayoutRect(
        x: frame.minX, y: frame.minY, width: width, height: height - notchHeight),
      safeAreaTop: notchHeight,
      auxiliaryTopLeft: left,
      auxiliaryTopRight: right,
      isBuiltin: true,
      isPrimary: true,
      menuBarFallbackHeight: 24
    )
  }

  /// 14-inch MacBook Pro at its default scaling.
  static let fourteenInch = macBook(width: 1512, height: 982, notchWidth: 184, notchHeight: 32)
  /// 16-inch MacBook Pro at its default scaling.
  static let sixteenInch = macBook(width: 1728, height: 1117, notchWidth: 200, notchHeight: 32)

  static let cases:
    [(name: String, screen: ScreenDescriptor, notchMinX: Double, notchWidth: Double)] =
      [
        ("14-inch at the origin", fourteenInch, 664, 184),
        ("16-inch at the origin", sixteenInch, 764, 200),
        (
          "14-inch at a non-zero origin",
          macBook(
            width: 1512, height: 982, notchWidth: 184, notchHeight: 32,
            origin: (-1512, 300)),
          -1512 + 664, 184
        ),
        (
          "16-inch at a non-zero origin",
          macBook(
            width: 1728, height: 1117, notchWidth: 200, notchHeight: 32,
            origin: (2560, -1117)),
          2560 + 764, 200
        ),
      ]

  private func placement(_ screen: ScreenDescriptor) throws -> Placement {
    try #require(NotchLayout.placement(for: [screen]))
  }

  @Test("the notch wing satisfies the data-model invariants", arguments: 0..<cases.count)
  func wingInvariants(index: Int) throws {
    let item = Self.cases[index]
    let screen = item.screen
    let notchHeight = screen.safeAreaTop
    let result = try placement(screen)
    let frame = result.windowFrame

    #expect(result.screenID == screen.id, "\(item.name)")
    #expect(result.mode == .notchWing, "\(item.name)")
    // windowFrame lies inside the chosen screen's frame.
    #expect(screen.frame.contains(frame), "\(item.name)")
    // The window's left edge equals the notch's left edge: nothing extends left of the notch.
    #expect(frame.minX == item.notchMinX, "\(item.name)")
    // Its top equals the screen's top.
    #expect(frame.maxY == screen.frame.maxY, "\(item.name)")
    // Its height equals the notch height: nothing extends below the notch.
    #expect(frame.height == notchHeight, "\(item.name)")
    #expect(frame.minY == screen.frame.maxY - notchHeight, "\(item.name)")
    // The wing right of the notch is 1.25 × notch height wide.
    #expect(frame.width == item.notchWidth + 1.25 * notchHeight, "\(item.name)")
    // cornerRadius is notch height / 3.
    #expect(result.cornerRadius == notchHeight / 3, "\(item.name)")
  }

  @Test("the face lies inside the wing, right of the notch", arguments: 0..<cases.count)
  func faceInsideWing(index: Int) throws {
    let item = Self.cases[index]
    let result = try placement(item.screen)
    // faceRect is in window-local coordinates; the wing starts where the notch ends.
    let wing = LayoutRect(
      x: item.notchWidth, y: 0,
      width: result.windowFrame.width - item.notchWidth, height: result.windowFrame.height)
    #expect(!result.faceRect.isEmpty, "\(item.name)")
    #expect(wing.contains(result.faceRect), "\(item.name)")
    #expect(result.faceRect.minX >= item.notchWidth, "\(item.name)")
  }

  @Test("a display counts as notched only with a top safe area and both auxiliary areas")
  func notchDetection() {
    let notched = Self.fourteenInch
    #expect(notched.hasNotch)

    var noSafeArea = notched
    noSafeArea.safeAreaTop = 0
    #expect(!noSafeArea.hasNotch)

    var noLeft = notched
    noLeft.auxiliaryTopLeft = nil
    #expect(!noLeft.hasNotch)

    var noRight = notched
    noRight.auxiliaryTopRight = nil
    #expect(!noRight.hasNotch)
  }

  @Test("a built-in display that is not notched gets no notch wing")
  func noWingWithoutNotch() {
    var screen = Self.fourteenInch
    screen.auxiliaryTopRight = nil
    #expect(NotchLayout.placement(for: [screen])?.mode != .notchWing)
  }

  /// R3, verified on hardware in M1/M2: the notch's edges come from the widths of the auxiliary areas
  /// measured from the screen frame's edges, so the result is the same whether `NSScreen` reports the
  /// auxiliary areas relative to the screen or in the global space.
  @Test("auxiliary areas convert into the screen's space the same way, local or global")
  func auxiliaryAreaConversion() throws {
    let origin = (x: -1512.0, y: 300.0)
    let local = Self.macBook(
      width: 1512, height: 982, notchWidth: 184, notchHeight: 32, origin: origin)
    let global = Self.macBook(
      width: 1512, height: 982, notchWidth: 184, notchHeight: 32, origin: origin,
      globalAuxiliaryAreas: true)

    #expect(
      local.notchRect == LayoutRect(x: -1512 + 664, y: 300 + 982 - 32, width: 184, height: 32))
    #expect(global.notchRect == local.notchRect)
    #expect(try placement(global) == placement(local))
  }

  @Test("no screen at all: no placement")
  func noScreen() {
    #expect(NotchLayout.placement(for: []) == nil)
  }
}

/// FR-002, FR-003 and research R4: the pill on a display without a notch, and the choice of display.
struct PillLayoutTests {
  /// A display without a notch. `menuBar` is the menu bar height reported through `visibleFrame`; 0
  /// means the menu bar is hidden.
  static func display(
    id: UInt32,
    width: Double,
    height: Double,
    origin: (x: Double, y: Double) = (0, 0),
    menuBar: Double = 24,
    isBuiltin: Bool = false,
    isPrimary: Bool = false,
    fallback: Double = 24
  ) -> ScreenDescriptor {
    ScreenDescriptor(
      id: id,
      frame: LayoutRect(x: origin.x, y: origin.y, width: width, height: height),
      visibleFrame: LayoutRect(x: origin.x, y: origin.y, width: width, height: height - menuBar),
      safeAreaTop: 0,
      auxiliaryTopLeft: nil,
      auxiliaryTopRight: nil,
      isBuiltin: isBuiltin,
      isPrimary: isPrimary,
      menuBarFallbackHeight: fallback
    )
  }

  /// The 14-inch built-in display with a notch, not primary, placed left of an external display.
  static func notchedBuiltin(isPrimary: Bool = false) -> ScreenDescriptor {
    var screen = NotchLayoutTests.macBook(
      id: 1, width: 1512, height: 982, notchWidth: 184, notchHeight: 32, origin: (-1512, 0))
    screen.isPrimary = isPrimary
    return screen
  }

  static let external = display(id: 2, width: 2560, height: 1440, isPrimary: true)

  private func checkPill(
    _ placement: Placement?, on screen: ScreenDescriptor, height h: Double,
    sourceLocation: SourceLocation = #_sourceLocation
  ) {
    guard let placement else {
      Issue.record("no placement", sourceLocation: sourceLocation)
      return
    }
    let frame = placement.windowFrame
    #expect(placement.screenID == screen.id, sourceLocation: sourceLocation)
    #expect(placement.mode == .pill, sourceLocation: sourceLocation)
    // 2.2 × h wide and h high.
    #expect(frame.width == 2.2 * h, sourceLocation: sourceLocation)
    #expect(frame.height == h, sourceLocation: sourceLocation)
    // Top edge at the screen's top.
    #expect(frame.maxY == screen.frame.maxY, sourceLocation: sourceLocation)
    // Horizontally centered.
    #expect(
      abs((frame.minX + frame.maxX) / 2 - (screen.frame.minX + screen.frame.maxX) / 2) < 1e-9,
      sourceLocation: sourceLocation)
    // windowFrame lies inside the chosen screen's frame.
    #expect(screen.frame.contains(frame), sourceLocation: sourceLocation)
    // The face lies inside the window.
    let window = LayoutRect(x: 0, y: 0, width: frame.width, height: frame.height)
    #expect(!placement.faceRect.isEmpty, sourceLocation: sourceLocation)
    #expect(window.contains(placement.faceRect), sourceLocation: sourceLocation)
  }

  @Test("pill on a display without a notch: h is the menu bar height")
  func pillUsesMenuBarHeight() {
    let screen = Self.display(id: 3, width: 1920, height: 1080, menuBar: 25, isPrimary: true)
    checkPill(NotchLayout.placement(for: [screen]), on: screen, height: 25)
  }

  @Test("menu bar hidden: h is NSStatusBar.system.thickness")
  func pillUsesFallbackWhenMenuBarHidden() {
    let screen = Self.display(
      id: 3, width: 1920, height: 1080, menuBar: 0, isPrimary: true, fallback: 22)
    checkPill(NotchLayout.placement(for: [screen]), on: screen, height: 22)
  }

  @Test("built-in with a notch plus an external primary: notch wing on the built-in")
  func notchedBuiltinWins() {
    let builtin = Self.notchedBuiltin()
    let placement = NotchLayout.placement(for: [Self.external, builtin])
    #expect(placement?.screenID == builtin.id)
    #expect(placement?.mode == .notchWing)
    #expect(placement.map { builtin.frame.contains($0.windowFrame) } == true)
  }

  @Test("lid closed (no built-in in the list): pill on the primary")
  func lidClosed() {
    checkPill(NotchLayout.placement(for: [Self.external]), on: Self.external, height: 24)
  }

  @Test("built-in without a notch plus an external primary: pill on the primary")
  func builtinWithoutNotch() {
    let builtin = Self.display(
      id: 1, width: 1440, height: 900, origin: (-1440, 0), isBuiltin: true)
    checkPill(
      NotchLayout.placement(for: [Self.external, builtin]), on: Self.external, height: 24)
  }

  @Test("single display without a notch: pill")
  func singleDisplay() {
    let screen = Self.display(id: 4, width: 1440, height: 900, isBuiltin: true, isPrimary: true)
    checkPill(NotchLayout.placement(for: [screen]), on: screen, height: 24)
  }

  @Test("empty list: nil")
  func emptyList() {
    #expect(NotchLayout.placement(for: []) == nil)
  }

  static let sizes: [(width: Double, height: Double)] = [
    (1280, 800), (1440, 900), (1920, 1080), (2560, 1440), (3008, 1692), (3840, 2160), (6016, 3384),
  ]
  static let origins: [(x: Double, y: Double)] = [(0, 0), (-3840, 0), (1512, -400), (0, 982)]

  @Test("invariants over a table of sizes, origins and scales", arguments: 0..<sizes.count)
  func invariantsTable(index: Int) {
    let size = Self.sizes[index]
    for origin in Self.origins {
      // Scaling changes the size in points and the menu bar height.
      for menuBar in [22.0, 24.0, 25.0, 37.0] {
        let screen = Self.display(
          id: 7, width: size.width, height: size.height, origin: origin, menuBar: menuBar,
          isPrimary: true)
        let placements = [NotchLayout.placement(for: [screen])].compactMap { $0 }
        // Exactly one placement.
        #expect(placements.count == 1)
        checkPill(placements.first, on: screen, height: menuBar)
      }
    }
  }
}

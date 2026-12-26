import Foundation
import Testing

@testable import NEOCore

/// Spec 006 research P7: the bubble and the panel go 4 pt under NEO, centered on its face, and are moved
/// sideways to stay 8 pt inside the display's visible area.
struct PanelLayoutTests {
  /// A display without a notch, with a 24 pt menu bar and a Dock of `dock` points at the bottom.
  private static func plain(
    width: Double, height: Double, origin: (x: Double, y: Double) = (0, 0), dock: Double = 0
  ) -> ScreenDescriptor {
    ScreenDescriptor(
      id: 2, frame: LayoutRect(x: origin.x, y: origin.y, width: width, height: height),
      visibleFrame: LayoutRect(
        x: origin.x, y: origin.y + dock, width: width, height: height - 24 - dock),
      safeAreaTop: 0, auxiliaryTopLeft: nil, auxiliaryTopRight: nil, isBuiltin: false,
      isPrimary: true, menuBarFallbackHeight: 24)
  }

  private func placed(_ screen: ScreenDescriptor) throws -> Placement {
    try #require(NotchLayout.placement(for: [screen]))
  }

  /// The horizontal center of NEO's face on the display.
  private func faceCenter(_ placement: Placement) -> Double {
    placement.windowFrame.minX + placement.faceRect.minX + placement.faceRect.width / 2
  }

  @Test("the placement carries the display's visible area")
  func visibleFrame() throws {
    for screen in [NotchLayoutTests.fourteenInch, Self.plain(width: 1920, height: 1080, dock: 70)] {
      #expect(try placed(screen).visibleFrame == screen.visibleFrame)
    }
  }

  @Test("under the wing and the pill: 4 pt below NEO, centered on the face, 400 × 260")
  func panel() throws {
    for screen in [
      NotchLayoutTests.fourteenInch, NotchLayoutTests.sixteenInch,
      Self.plain(width: 1920, height: 1080),
      Self.plain(width: 1280, height: 800, origin: (-1280, 90)),
    ] {
      let placement = try placed(screen)
      let panel = PanelLayout.panel(for: placement)
      #expect(panel.width == 400)
      #expect(panel.height == 260)
      #expect(panel.maxY == placement.windowFrame.minY - 4)
      #expect(panel.minX + 200 == faceCenter(placement))
      #expect(screen.visibleFrame.contains(panel))
    }
  }

  @Test("the bubble has its text's size, with the same position rules")
  func bubble() throws {
    let placement = try placed(NotchLayoutTests.fourteenInch)
    let bubble = PanelLayout.bubble(for: placement, width: 210, height: 26)
    #expect(bubble.width == 210)
    #expect(bubble.height == 26)
    #expect(bubble.maxY == placement.windowFrame.minY - 4)
    #expect(bubble.minX + 105 == faceCenter(placement))
  }

  @Test("a long text gives at most 400 pt")
  func longBubble() throws {
    let placement = try placed(Self.plain(width: 1920, height: 1080))
    let bubble = PanelLayout.bubble(for: placement, width: 5000, height: 26)
    #expect(bubble.width == 400)
    #expect(bubble.minX + 200 == faceCenter(placement))
  }

  @Test("near an edge the windows move sideways to stay 8 pt inside, at both edges")
  func edges() throws {
    let base = try placed(Self.plain(width: 1920, height: 1080, origin: (100, 0)))
    var left = base
    left.windowFrame.x = 100
    #expect(PanelLayout.panel(for: left).minX == 108)
    #expect(PanelLayout.bubble(for: left, width: 300, height: 26).minX == 108)
    var right = base
    right.windowFrame.x = 2020 - right.windowFrame.width
    #expect(PanelLayout.panel(for: right).maxX == 2012)
    #expect(PanelLayout.bubble(for: right, width: 300, height: 26).maxX == 2012)
  }

  @Test("a visible area narrowed by a Dock on the side counts, not the whole display")
  func sideDock() throws {
    var screen = Self.plain(width: 1000, height: 700)
    screen.visibleFrame.width = 640
    let panel = PanelLayout.panel(for: try placed(screen))
    #expect(panel.maxX == 632)
    #expect(panel.width == 400)
  }

  @Test("on a small display both are smaller, and stay 8 pt inside the sides and the bottom")
  func small() throws {
    let screen = Self.plain(width: 320, height: 240, dock: 40)
    let placement = try placed(screen)
    let panel = PanelLayout.panel(for: placement)
    #expect(panel == LayoutRect(x: 8, y: 48, width: 304, height: 240 - 24 - 4 - 48))
    #expect(PanelLayout.bubble(for: placement, width: 390, height: 26).width == 304)
  }

  @Test("no geometry gives a negative size")
  func degenerate() throws {
    let placement = try placed(Self.plain(width: 10, height: 30))
    let panel = PanelLayout.panel(for: placement)
    #expect(panel.width >= 0)
    #expect(panel.height >= 0)
  }
}

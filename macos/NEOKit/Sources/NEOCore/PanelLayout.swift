/// Where the bubble and the panel go (spec 006 research P7): 4 pt under NEO, centered on its face, moved
/// sideways to stay 8 pt inside the display's visible area. Pure, like `NotchLayout`.
public enum PanelLayout {
  /// The panel's size, unless the visible area is smaller.
  static let panelWidth = 400.0
  static let panelHeight = 260.0
  /// The widest a bubble gets.
  public static let maxBubbleWidth = 400.0
  /// Space between NEO and the window under it.
  static let gap = 4.0
  /// Space kept to the sides and the bottom of the visible area.
  static let margin = 8.0

  public static func panel(for placement: Placement) -> LayoutRect {
    frame(for: placement, width: panelWidth, height: panelHeight)
  }

  /// The bubble for a line of text that needs `width` × `height`, padding included.
  public static func bubble(for placement: Placement, width: Double, height: Double) -> LayoutRect {
    frame(for: placement, width: min(width, maxBubbleWidth), height: height)
  }

  private static func frame(
    for placement: Placement, width: Double, height: Double
  ) -> LayoutRect {
    let visible = placement.visibleFrame
    let window = placement.windowFrame
    let top = window.minY - gap
    let width = max(0, min(width, visible.width - 2 * margin))
    let height = max(0, min(height, top - visible.minY - margin))
    let center = window.minX + placement.faceRect.minX + placement.faceRect.width / 2
    let x = max(visible.minX + margin, min(center - width / 2, visible.maxX - margin - width))
    return LayoutRect(x: x, y: top - height, width: width, height: height)
  }
}

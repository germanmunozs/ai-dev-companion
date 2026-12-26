import AppKit
import NEOCore
import SwiftUI

/// The bubble's window (spec 006 research P6): it ignores the pointer and never takes the keyboard.
final class BubblePanel: OverlayPanel {
  override init() {
    super.init()
    ignoresMouseEvents = true
    hasShadow = true
  }

  /// VoiceOver reads the same text on NEO's own element.
  override func isAccessibilityElement() -> Bool { false }
}

/// Shows, places and hides the bubble as `BubbleViewModel` says, without animation.
@MainActor
final class BubbleWindowController {
  let panel = BubblePanel()
  private let host = NSHostingController(rootView: BubbleView(text: ""))
  private var loop: ObservationLoop?

  init(viewModel: BubbleViewModel) {
    // The window's size comes from `PanelLayout`, never from the SwiftUI content.
    host.sizingOptions = []
    panel.contentView = host.view
    loop = observeChanges(
      self,
      read: { _ in viewModel.isVisible ? viewModel.placement.map { ($0, viewModel.text) } : nil },
      onChange: { controller, content in controller.apply(content) })
  }

  isolated deinit {
    loop?.cancel()
  }

  private func apply(_ content: (placement: Placement, text: String)?) {
    guard let (placement, text) = content else {
      panel.orderOut(nil)
      return
    }
    host.rootView = BubbleView(text: text)
    let size = host.sizeThatFits(
      in: CGSize(width: PanelLayout.maxBubbleWidth, height: .greatestFiniteMagnitude))
    let frame = PanelLayout.bubble(
      for: placement, width: size.width.rounded(.up), height: size.height.rounded(.up))
    panel.setFrame(CGRect(frame), display: true)
    panel.invalidateShadow()
    // Shown without activating the app (FR-008).
    panel.orderFrontRegardless()
  }
}

/// One line of plain text. A provisional look until ANP-13; the system colors follow light and dark.
struct BubbleView: View {
  let text: String

  var body: some View {
    Text(verbatim: text)
      .font(.callout)
      .foregroundStyle(.primary)
      .lineLimit(1)
      // The feature is at the beginning and the reason at the end (FR-009).
      .truncationMode(.middle)
      .padding(.horizontal, 10)
      .padding(.vertical, 5)
      .background(
        Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 8)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 8).strokeBorder(Color(nsColor: .separatorColor))
      )
      // NEO's own element already reads this text.
      .accessibilityHidden(true)
  }
}

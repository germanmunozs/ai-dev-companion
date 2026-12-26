import AppKit
import NEOCore
import SwiftUI

/// Puts the panel where `NEOViewModel` says (spec 001 research R2–R4; spec 003 research M3): it only
/// applies each placement, the computing and the relayout timing live in the ViewModel.
@MainActor
final class NotchWindowController {
  private let panel = NotchPanel()
  private let hostingView: NEOHostingView
  private var placementLoop: ObservationLoop?

  init(
    viewModel: NEOViewModel, menuViewModel: MenuViewModel, bubbleViewModel: BubbleViewModel,
    panelViewModel: PanelViewModel
  ) {
    hostingView = NEOHostingView(rootView: NEOFaceView(model: viewModel))
    hostingView.menuViewModel = menuViewModel
    hostingView.bubbleViewModel = bubbleViewModel
    hostingView.panelViewModel = panelViewModel
    // The window's size comes from the placement, never from the SwiftUI content.
    hostingView.sizingOptions = []
    panel.contentView = hostingView
    // Every relayout is applied, an equal placement included, as v0.1.0 did (research M15).
    placementLoop = observeChanges(
      self, read: { _ in (viewModel.placement, viewModel.placementRevision) },
      onChange: { controller, value in controller.apply(value.0) })
  }

  isolated deinit {
    placementLoop?.cancel()
  }

  /// Sets the frame and shows the panel, or orders it out when there is no placement.
  private func apply(_ placement: Placement?) {
    guard let placement else {
      panel.orderOut(nil)
      return
    }
    panel.setFrame(CGRect(placement.windowFrame), display: true)
    // Shown without activating the app (FR-006).
    panel.orderFrontRegardless()
  }
}

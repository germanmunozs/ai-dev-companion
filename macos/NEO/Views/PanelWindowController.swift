import AppKit
import NEOCore
import SwiftUI

/// Shows, places and hides the panel as `PanelViewModel` says (spec 006 research P6), without animation.
/// The content exists only while the panel is open, so a closed panel costs nothing.
@MainActor
final class PanelWindowController {
  /// Starts watching clicks outside NEO; the result stops it.
  typealias WatchClicks = @MainActor (@escaping @MainActor () -> Void) -> () -> Void

  private struct Shown: Equatable {
    var isOpen: Bool
    var isDialogOpen: Bool
    /// Nil while the window is off screen.
    var placement: Placement?
  }

  let window = PanelWindow()
  private let viewModel: PanelViewModel
  private let keyboard: KeyboardReturn
  private let takeKeyboard: @MainActor (PanelWindow) -> Void
  private let watchClicksOutside: WatchClicks
  private var stopWatching: (() -> Void)?
  private var host: PanelHostingView?
  private var loop: ObservationLoop?

  /// Tests replace both closures: neither the keyboard nor the clicks of who runs them are touched.
  init(
    viewModel: PanelViewModel, keyboard: KeyboardReturn = KeyboardReturn(),
    takeKeyboard: @escaping @MainActor (PanelWindow) -> Void = { $0.takeKeyboard() },
    watchClicksOutside: @escaping WatchClicks = PanelWindowController.monitorClicks
  ) {
    self.viewModel = viewModel
    self.keyboard = keyboard
    self.takeKeyboard = takeKeyboard
    self.watchClicksOutside = watchClicksOutside
    window.onKey = { [weak viewModel] key in viewModel?.key(key) ?? false }
    loop = observeChanges(
      self,
      read: { _ in
        Shown(
          isOpen: viewModel.isOpen, isDialogOpen: viewModel.isDialogOpen,
          placement: viewModel.isVisible ? viewModel.placement : nil)
      },
      onChange: { controller, shown in controller.apply(shown) })
  }

  isolated deinit {
    loop?.cancel()
    stopWatching?()
  }

  var hasContent: Bool { host != nil }

  private func apply(_ shown: Shown) {
    if let placement = shown.placement { show(placement) } else { hide() }
    // Kept during a dialog, which can be opened by a button of this very content.
    if !shown.isOpen, host != nil {
      host = nil
      window.contentView = NSView()
    }
    // NEO's last window closed: a dialog can end without the panel (spec 008 H1).
    if !shown.isOpen, !shown.isDialogOpen { keyboard.giveBack() }
  }

  private func show(_ placement: Placement) {
    if host == nil {
      let view = PanelHostingView(rootView: PanelView(model: viewModel))
      // The window's size comes from `PanelLayout`, never from the SwiftUI content.
      view.sizingOptions = []
      host = view
      window.contentView = view
    }
    window.setFrame(CGRect(PanelLayout.panel(for: placement)), display: true)
    window.invalidateShadow()
    // Only an opening, or the end of a dialog, takes the keyboard; a move does not (FR-021).
    guard stopWatching == nil else { return }
    stopWatching = watchClicksOutside { [weak viewModel, keyboard] in
      keyboard.clickedOutside()
      viewModel?.close()
    }
    window.takesKeyboardAgain = !keyboard.isPending
    takeKeyboard(window)
  }

  private func hide() {
    stopWatching?()
    stopWatching = nil
    window.orderOut(nil)
  }

  /// A global monitor sees only other apps' events, so NEO's own clicks never count. Mouse events need no
  /// permission; only key events would.
  static func monitorClicks(_ onClick: @escaping @MainActor () -> Void) -> () -> Void {
    let monitor = NSEvent.addGlobalMonitorForEvents(
      matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
    ) { _ in
      MainActor.assumeIsolated { onClick() }
    }
    return { if let monitor { NSEvent.removeMonitor(monitor) } }
  }
}

/// The panel's content view: its first click works even if the window has lost the keyboard.
final class PanelHostingView: NSHostingView<PanelView> {
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

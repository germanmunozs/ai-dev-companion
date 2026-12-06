import AppKit
import NEOCore
import SwiftUI
import os

/// Hosts NEO's face in the panel. Accessibility is added in US4 (T067).
final class NEOHostingView: NSHostingView<NEOFaceView> {
  /// A primary click on NEO does nothing in US1; the menu arrives with US4.
  override func mouseDown(with event: NSEvent) {}

  /// The panel never activates the app, so the first click must reach the view.
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Places the panel where `NotchLayout` says and shows the status the app passes in (research R2–R4).
@MainActor
final class NotchWindowController {
  private let panel = NotchPanel()
  private let model = NotchViewModel()
  private var observers: [(center: NotificationCenter, token: any NSObjectProtocol)] = []
  private var pendingRelayout: Task<Void, Never>?

  /// Bursts of screen notifications are coalesced into one relayout after this delay (R4), well
  /// inside FR-005's 2 s.
  static let relayoutDelay: Duration = .milliseconds(200)

  init() {
    let hostingView = NEOHostingView(rootView: NEOFaceView(model: model))
    // The window's size comes from the placement, never from the SwiftUI content.
    hostingView.sizingOptions = []
    panel.contentView = hostingView
    observe(NSApplication.didChangeScreenParametersNotification, on: .default)
    observe(NSWorkspace.didWakeNotification, on: NSWorkspace.shared.notificationCenter)
  }

  isolated deinit {
    pendingRelayout?.cancel()
    for observer in observers {
      observer.center.removeObserver(observer.token)
    }
  }

  /// FR-005, R4: display connected, disconnected or rearranged, lid closed or opened, resolution or
  /// scaling changed, or the Mac woke up.
  private func observe(_ name: Notification.Name, on center: NotificationCenter) {
    let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
      Log.layout.info("Received \(name.rawValue, privacy: .public)")
      MainActor.assumeIsolated {
        self?.scheduleRelayout()
      }
    }
    observers.append((center, token))
  }

  private func scheduleRelayout() {
    pendingRelayout?.cancel()
    pendingRelayout = Task { [weak self] in
      try? await Task.sleep(for: Self.relayoutDelay)
      guard !Task.isCancelled else { return }
      self?.applyPlacement()
    }
  }

  /// Shows `status` and makes sure the panel is placed and on screen.
  func show(_ status: NEOStatus) {
    model.status = status
    applyPlacement()
  }

  /// Reads the screens, computes the placement and applies it. Without a placement the panel is
  /// ordered out.
  func applyPlacement() {
    let screens = ScreenReader.screens()
    guard let placement = NotchLayout.placement(for: screens) else {
      Log.layout.notice("No placement for \(screens.count, privacy: .public) screen(s); NEO hidden")
      model.placement = nil
      panel.orderOut(nil)
      return
    }
    model.placement = placement
    panel.setFrame(CGRect(placement.windowFrame), display: true)
    // Shown without activating the app (FR-006).
    panel.orderFrontRegardless()
    Log.layout.info(
      "Placed NEO (\(String(describing: placement.mode), privacy: .public)) on display \(placement.screenID, privacy: .public)"
    )
  }
}

import AppKit

/// Gives the keyboard back after a click on a notification (spec 007 research N2). macOS makes NEO the
/// active app after such a click, and closing the panel does not undo it. The panel opened in any other
/// way never activates NEO, so nothing is given back then.
@MainActor
final class KeyboardReturn {
  private let isActive: @MainActor () -> Bool
  /// How to go back to the app in front; nil when it is NEO. The inner closure returns false when that
  /// app is gone.
  private let frontApp: @MainActor () -> (@MainActor () -> Bool)?
  private let hide: @MainActor () -> Void
  /// How long macOS may take to activate the app that a click goes to.
  private static let clickDelay: Duration = .milliseconds(500)
  private let sleep: @Sendable (Duration) async throws -> Void
  private let events: NotificationCenter
  private var resignObserver: (any NSObjectProtocol)?

  /// Whether a notification was clicked to open the panel, or during a dialog, and NEO has been in front since.
  private(set) var isPending = false
  private var goBack: (@MainActor () -> Bool)?
  private(set) var clickCheck: Task<Void, Never>?

  /// Tests replace them all, so none activates or hides an app or hears the test host's events.
  init(
    isActive: @escaping @MainActor () -> Bool = { NSApplication.shared.isActive },
    frontApp: @escaping @MainActor () -> (@MainActor () -> Bool)? = KeyboardReturn.appInFront,
    hide: @escaping @MainActor () -> Void = KeyboardReturn.hideNEO,
    sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
    events: NotificationCenter = .default
  ) {
    self.isActive = isActive
    self.frontApp = frontApp
    self.hide = hide
    self.sleep = sleep
    self.events = events
    // The user went to another app, for example with ⌘Tab: there is nothing left to give back.
    resignObserver = events.addObserver(
      forName: NSApplication.didResignActiveNotification, object: nil, queue: nil
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.forget() }
    }
  }

  isolated deinit {
    clickCheck?.cancel()
    if let resignObserver { events.removeObserver(resignObserver) }
  }

  /// Call it when the click arrives: macOS has not activated NEO yet. If NEO is in front because of an
  /// earlier click, the app before that one is kept.
  func notificationClicked() {
    clickCheck?.cancel()
    if let app = frontApp() { goBack = app }
    isPending = true
  }

  /// The panel did not open, or NEO is no longer in front.
  func forget() {
    clickCheck?.cancel()
    isPending = false
  }

  /// The user clicked outside the panel. That normally activates another app, but not on the menu bar, the
  /// Dock or another notification: then the keyboard would stay with NEO, which shows no window.
  func clickedOutside() {
    guard isPending else { return }
    isPending = false
    clickCheck?.cancel()
    clickCheck = Task { [weak self, sleep] in
      try? await sleep(Self.clickDelay)
      guard !Task.isCancelled else { return }
      self?.returnKeyboard()
    }
  }

  /// The panel closed, or a dialog without the panel did.
  func giveBack() {
    guard isPending else { return }
    isPending = false
    returnKeyboard()
  }

  private func returnKeyboard() {
    guard isActive() else { return }
    if goBack?() != true { hide() }
    goBack = nil
  }

  private static func appInFront() -> (@MainActor () -> Bool)? {
    guard let app = NSWorkspace.shared.frontmostApplication, app != .current else { return nil }
    return { !app.isTerminated && app.activate() }
  }

  /// macOS then activates the next app. NEO's face comes back without the keyboard.
  private static func hideNEO() {
    NSApplication.shared.hide(nil)
    Task {
      try? await Task.sleep(for: .milliseconds(200))
      NSApplication.shared.unhideWithoutActivation()
    }
  }
}

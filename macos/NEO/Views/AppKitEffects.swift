import AppKit

/// The AppKit side of `AppEffects` (spec 003 research M6).
@MainActor
struct AppKitEffects: AppEffects {
  /// Opens `url` in the default browser.
  func open(_ url: URL) {
    NSWorkspace.shared.open(url)
  }

  func quit() {
    NSApplication.shared.terminate(nil)
  }
}

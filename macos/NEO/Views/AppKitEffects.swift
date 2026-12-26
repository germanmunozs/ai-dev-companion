import AppKit

/// The AppKit side of `AppEffects` (spec 003 research M6).
@MainActor
struct AppKitEffects: AppEffects {
  var pasteboard = NSPasteboard.general

  /// Opens `url` in the default browser.
  func open(_ url: URL) {
    NSWorkspace.shared.open(url)
  }

  func copy(_ text: String) {
    pasteboard.clearContents()
    pasteboard.setString(text, forType: .string)
  }

  func quit() {
    NSApplication.shared.terminate(nil)
  }
}

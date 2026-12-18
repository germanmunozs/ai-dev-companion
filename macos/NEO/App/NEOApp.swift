import AppKit

/// Entry point. NEO is an agent app: `LSUIElement` (set in the project) keeps it out of the Dock and
/// the app switcher, so no activation-policy call is needed.
@main
@MainActor
enum NEOApp {
  static func main() {
    let application = NSApplication.shared
    let delegate = AppDelegate()
    application.delegate = delegate
    withExtendedLifetime(delegate) {
      application.run()
    }
  }
}

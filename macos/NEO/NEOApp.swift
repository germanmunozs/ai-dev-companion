import AIDevClient
import AppKit
import NEOCore

/// Entry point. T010 turns this into the app shell (single instance, logging); for now it only
/// proves that the app target builds and links both NEOKit products.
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

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {}

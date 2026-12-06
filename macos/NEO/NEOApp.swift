import AIDevClient
import AppKit
import NEOCore
import os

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

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var windowController: NotchWindowController?
  private var refresher: StatusRefresher?

  func applicationWillFinishLaunching(_ notification: Notification) {
    if AppEnvironment.isTestHost(ProcessInfo.processInfo.environment) {
      Log.app.info("Running as the test host of NEOTests; launch checks skipped")
      return
    }
    if SingleInstance.shouldQuitAtLaunch() {
      Log.app.notice("Another NEO is already running; this instance quits")
      NSApplication.shared.terminate(nil)
      return
    }
    // NEO appears with the *Unknown* face at once, then shows each status ai-dev reports (US3).
    let controller = NotchWindowController()
    windowController = controller
    controller.show(.initial)

    let client = AIDevClient()
    let settings = ObservationSettings()
    let refresher = StatusRefresher(settings: settings) { target in
      await client.observe(target)
    }
    self.refresher = refresher
    refresher.onStatus = { [weak controller] status in
      controller?.show(status)
    }
    let dialogs = TargetDialogs(settings: settings, refresher: refresher)
    controller.makeMenu = { [weak refresher] in
      StatusMenu.makeMenu(
        for: refresher?.status ?? .initial,
        projectPath: settings.target.projectPath,
        onRefresh: { refresher?.requestRefresh() },
        onChooseProject: { dialogs.chooseProject() },
        onChooseFeature: { dialogs.chooseFeature() },
        onQuit: { NSApplication.shared.terminate(nil) })
    }
    refresher.start()
  }
}

/// Facts about the process NEO runs in.
enum AppEnvironment {
  static let bundleIdentifier = "io.github.germanmunozs.neo"

  /// True when NEO.app runs as the host of the `NEOTests` bundle: `xcodebuild test` sets these
  /// variables. The app then skips the single-instance check and shows no window (research R18).
  static func isTestHost(_ environment: [String: String]) -> Bool {
    ["XCTestConfigurationFilePath", "XCTestBundlePath", "XCTestSessionIdentifier"]
      .contains { environment[$0] != nil }
  }
}

/// Loggers (research R19). Paths and feature ids are logged with `.private`.
enum Log {
  static let app = Logger(subsystem: AppEnvironment.bundleIdentifier, category: "app")
  static let layout = Logger(subsystem: AppEnvironment.bundleIdentifier, category: "layout")
}

/// FR-009, research R5: only one NEO runs. Of several instances, the one launched first stays; at the
/// same instant, the one with the lower process identifier stays. A missing launch date counts as the
/// latest, so exactly one instance survives.
enum SingleInstance {
  struct Instance: Sendable, Equatable {
    var launchDate: Date?
    var processIdentifier: pid_t
  }

  /// Whether `own` must quit because another instance in `others` takes precedence. Entries with
  /// `own`'s process identifier are ignored, so `others` may include `own`.
  static func shouldQuit(own: Instance, others: [Instance]) -> Bool {
    others.contains { other in
      other.processIdentifier != own.processIdentifier && takesPrecedence(other, over: own)
    }
  }

  private static func takesPrecedence(_ first: Instance, over second: Instance) -> Bool {
    let firstDate = first.launchDate ?? .distantFuture
    let secondDate = second.launchDate ?? .distantFuture
    if firstDate != secondDate {
      return firstDate < secondDate
    }
    return first.processIdentifier < second.processIdentifier
  }

  /// Applies the rule to the running applications with NEO's bundle identifier.
  @MainActor
  static func shouldQuitAtLaunch() -> Bool {
    let current = NSRunningApplication.current
    let own = Instance(
      launchDate: current.launchDate, processIdentifier: current.processIdentifier)
    let others = NSRunningApplication.runningApplications(
      withBundleIdentifier: AppEnvironment.bundleIdentifier
    )
    .map { Instance(launchDate: $0.launchDate, processIdentifier: $0.processIdentifier) }
    return shouldQuit(own: own, others: others)
  }
}

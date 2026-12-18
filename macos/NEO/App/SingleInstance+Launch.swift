import AppKit

extension SingleInstance {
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

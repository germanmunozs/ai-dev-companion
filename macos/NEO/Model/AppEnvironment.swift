import Foundation
import os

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

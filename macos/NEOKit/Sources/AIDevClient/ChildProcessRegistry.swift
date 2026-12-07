import Foundation
import os

/// Every running child process of NEO (spec 002 research W10): live processes and `ProcessRunner`
/// children, so that quitting NEO leaves none running (FR-011).
public final class ChildProcessRegistry: Sendable {
  /// The default registry of `ProcessRunner`, `StreamingProcess` and `LiveUpdater`. Tests pass their
  /// own instance so parallel tests never end each other's processes.
  public static let shared = ChildProcessRegistry()

  private let running = OSAllocatedUnfairLock<Set<pid_t>>(initialState: [])

  public init() {}

  public func register(_ processIdentifier: pid_t) {
    _ = running.withLock { $0.insert(processIdentifier) }
  }

  public func unregister(_ processIdentifier: pid_t) {
    _ = running.withLock { $0.remove(processIdentifier) }
  }

  /// The identifiers registered now.
  public var identifiers: Set<pid_t> {
    running.withLock { $0 }
  }

  /// Sends SIGTERM to every registered child and returns at once; each child unregisters itself when
  /// it exits. Safe to call from `applicationWillTerminate`.
  public func terminateAll() {
    for processIdentifier in identifiers {
      kill(processIdentifier, SIGTERM)
    }
  }
}

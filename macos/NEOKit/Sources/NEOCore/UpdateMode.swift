/// How NEO learns about changes of the observed feature (spec 002 data-model.md, research W11). The
/// app maps each mode to one localized menu line; `NEOCore` holds no user-facing text.
public enum UpdateMode: Sendable, Equatable {
  /// Nothing to watch: no target chosen, or the ai-dev in use cannot be used.
  case off
  /// A live process is being prepared or started.
  case starting
  /// Live updates are running.
  case live
  /// The live process failed and is restarted after a backoff; `attempt` counts consecutive failures.
  case restarting(attempt: Int)
  /// ai-dev reported `watch_unavailable`; `detail` and `remedy` are ai-dev's text, verbatim.
  case unavailable(detail: String?, remedy: String?)
  /// The ai-dev in use failed the `watch --help` probe.
  case unsupported
  /// The live process is not retried for this target until it changes, the ai-dev in use changes,
  /// the Mac wakes, or, after `projectGone` only, a poll returns a valid report.
  case notRetried(NotRetriedCause)
}

/// Why live updates are not retried for the current target (spec 002 FR-010).
public enum NotRetriedCause: Sendable, Equatable {
  /// ai-dev reported `watch_stopped` with `project_gone`.
  case projectGone
  /// ai-dev exited with code 2 before any event (a usage error, such as an id it rejects).
  case rejected
}

/// How the ai-dev in use was chosen.
public enum AIDevSource: Sendable, Equatable {
  case automatic
  case manual(path: String)
}

/// The ai-dev NEO uses, for the menu (spec 002 FR-015).
public struct AIDevInUse: Sendable, Equatable {
  /// The executable's absolute path.
  public var path: String
  /// ai-dev's version string, verbatim; nil when it was not read.
  public var version: String?
  public var source: AIDevSource
  /// False when a manual path is set but the file is missing or cannot run.
  public var usable: Bool

  public init(path: String, version: String?, source: AIDevSource, usable: Bool) {
    self.path = path
    self.version = version
    self.source = source
    self.usable = usable
  }
}

/// What is known after running a `GateCommand` (spec 008 data-model.md, *GateRun*).
public struct GateRun: Sendable, Equatable {
  public var result: GateResult
  /// ai-dev's standard error, verbatim: its warnings, or why it refused to start.
  public var warnings: String

  public init(result: GateResult, warnings: String = "") {
    self.result = result
    self.warnings = warnings
  }

  /// What NEO may say. It claims nothing ai-dev did not report (FR-013, FR-014).
  public enum Verdict: Sendable, Equatable {
    case applied(GateReport)
    /// ai-dev refused: no transition was applied.
    case notApplied(GateReport)
    /// The decision may have been recorded or not.
    case unknown
    /// The process did not start, so nothing changed.
    case notRun
  }

  public var verdict: Verdict {
    switch result {
    case .report(let report):
      report.outcome == .transitionApplied ? .applied(report) : .notApplied(report)
    case .failed(.launchFailed): .notRun
    case .outcomeUnknown, .failed(.exit2), .failed(.unreadable), .failed(.timedOut): .unknown
    }
  }

  /// The feature this run approved for good, the only thing NEO celebrates (FR-016).
  public var approvedFeature: String? {
    guard case .applied(let report) = verdict, report.decision == .approval,
      report.target == .approved
    else { return nil }
    return report.featureID
  }
}

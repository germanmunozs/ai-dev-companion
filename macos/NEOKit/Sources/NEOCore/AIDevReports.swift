import Foundation

/// `ai-dev version --format json` (data-model.md, *AIDevVersionReport*; research R9).
public struct AIDevVersionReport: Sendable, Equatable {
  public static let schema = "ai-dev.version/v1"

  public var schemaVersion: String
  public var version: SemanticVersion
  /// ai-dev's `version` string, verbatim.
  public var versionText: String

  /// Decodes one JSON object with `schema_version` = `ai-dev.version/v1` and a `version` that parses;
  /// other members are ignored. Anything else is nil.
  public static func decode(_ standardOutput: Data) -> AIDevVersionReport? {
    struct Wire: Decodable {
      var schemaVersion: String
      var version: String
      enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case version
      }
    }
    guard let wire = try? JSONDecoder().decode(Wire.self, from: standardOutput),
      wire.schemaVersion == schema,
      let version = SemanticVersion(wire.version)
    else { return nil }
    return AIDevVersionReport(
      schemaVersion: wire.schemaVersion, version: version, versionText: wire.version)
  }
}

/// The outcome of the version check (contracts/ai-dev-consumption.md, *Accepting a version*).
public enum VersionCheck: Sendable, Equatable {
  case supported(SemanticVersion)
  /// Below `SemanticVersion.minimumSupported`; `found` is ai-dev's `version` string verbatim.
  case tooOld(found: String)
  case unreadable

  public static func evaluate(exitCode: Int32, standardOutput: Data) -> VersionCheck {
    guard exitCode == 0, let report = AIDevVersionReport.decode(standardOutput) else {
      return .unreadable
    }
    guard report.version >= SemanticVersion.minimumSupported else {
      return .tooOld(found: report.versionText)
    }
    return .supported(report.version)
  }
}

/// `ai-dev workflow state --format json -- <id>`, validated with its exit code (data-model.md,
/// *WorkflowStateReport*; research R10).
public struct WorkflowStateReport: Sendable, Equatable {
  public enum Outcome: Sendable, Equatable {
    case stateReported(WorkflowState)
    case featureUnknown
    case stateInvalid
  }

  public var featureID: String
  public var outcome: Outcome

  public init(featureID: String, outcome: Outcome) {
    self.featureID = featureID
    self.outcome = outcome
  }

  /// The report when it is consistent: `state_reported` ⇔ exit 0 and a canonical `state`;
  /// `feature_unknown` or `state_invalid` ⇔ exit 1; `feature_id` equals `requestedID` exactly.
  /// Unknown members are ignored; `terminal` is decoded but not used. Anything else is nil.
  public static func validated(exitCode: Int32, standardOutput: Data, requestedID: String)
    -> WorkflowStateReport?
  {
    struct Wire: Decodable {
      var featureID: String
      var outcome: String
      var state: String?
      var terminal: Bool?
      enum CodingKeys: String, CodingKey {
        case featureID = "feature_id"
        case outcome, state, terminal
      }
    }
    guard let wire = try? JSONDecoder().decode(Wire.self, from: standardOutput),
      wire.featureID == requestedID
    else { return nil }
    let outcome: Outcome
    switch (wire.outcome, exitCode) {
    case ("state_reported", 0):
      guard let token = wire.state, let state = WorkflowState(token: token) else { return nil }
      outcome = .stateReported(state)
    case ("feature_unknown", 1) where wire.state == nil:
      outcome = .featureUnknown
    case ("state_invalid", 1) where wire.state == nil:
      outcome = .stateInvalid
    default:
      return nil
    }
    return WorkflowStateReport(featureID: wire.featureID, outcome: outcome)
  }

  /// A `state` object of `ai-dev watch` (spec 002 research W2), which carries no exit code: it is
  /// validated with `validated(exitCode:standardOutput:requestedID:)` and the exit code its outcome
  /// implies, so the rules are spec 001's.
  public static func validated(stateObject: Data, requestedID: String) -> WorkflowStateReport? {
    struct Wire: Decodable {
      var outcome: String
    }
    guard let wire = try? JSONDecoder().decode(Wire.self, from: stateObject) else { return nil }
    let exitCode: Int32
    switch wire.outcome {
    case "state_reported": exitCode = Outcome.stateReported(.draft).impliedExitCode
    case "feature_unknown": exitCode = Outcome.featureUnknown.impliedExitCode
    case "state_invalid": exitCode = Outcome.stateInvalid.impliedExitCode
    default: return nil
    }
    return validated(exitCode: exitCode, standardOutput: stateObject, requestedID: requestedID)
  }
}

extension WorkflowStateReport.Outcome {
  /// The exit code `ai-dev workflow state` gives with this outcome: 0 for `state_reported`, 1 for the
  /// negative outcomes.
  public var impliedExitCode: Int32 {
    switch self {
    case .stateReported: 0
    case .featureUnknown, .stateInvalid: 1
    }
  }
}

/// What the state query produced (data-model.md, *Observation*, step Query).
public enum QueryResult: Sendable, Equatable {
  case report(WorkflowStateReport)
  /// ai-dev exited with code 2 (usage error or internal failure).
  case failed(exitCode: Int32)
  /// Undecodable or inconsistent output, any other exit code, or output over the size cap.
  case unreadableOutput
  case timedOut
  /// The process did not start.
  case launchFailed

  /// Interprets a completed `workflow state` run (contracts/ai-dev-consumption.md).
  public static func interpret(exitCode: Int32, standardOutput: Data, requestedID: String)
    -> QueryResult
  {
    if exitCode == 2 { return .failed(exitCode: 2) }
    guard
      let report = WorkflowStateReport.validated(
        exitCode: exitCode, standardOutput: standardOutput, requestedID: requestedID)
    else { return .unreadableOutput }
    return .report(report)
  }
}

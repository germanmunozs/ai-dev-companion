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

// MARK: - spec 004: workflow next and doctor

/// Why reading one input failed (spec 004 data-model.md, *ReadResult*).
public enum ReadFailure: Sendable, Equatable {
  /// ai-dev exited with code 2 (usage error or internal failure).
  case exit2
  /// Undecodable or inconsistent output, any other exit code, or output over the size cap.
  case unreadable
  case timedOut
  /// The process did not start.
  case launchFailed
}

/// The result of reading one input: a validated report or why there is none.
public enum ReadResult<Report: Sendable & Equatable>: Sendable, Equatable {
  case report(Report)
  case failed(ReadFailure)
}

/// One JSON object decoded loosely, so the presence of each key can be checked (a key the contract
/// marks absent must be absent, never `null`).
func jsonObject(_ data: Data) -> [String: Any]? {
  (try? JSONSerialization.jsonObject(with: data, options: [])) as? [String: Any]
}

/// `ai-dev workflow next --format json -- <id>`, or a watch `next` object (research E1).
public struct NextStepReport: Sendable, Equatable {
  public enum Outcome: Sendable, Equatable {
    case stepRecommended(state: WorkflowState, activity: String)
    case workflowTerminal(state: WorkflowState)
    case artifactsInconsistent(state: WorkflowState, missing: [String])
    case featureUnknown
    case stateInvalid

    /// The exit code `ai-dev workflow next` gives with this outcome.
    public var impliedExitCode: Int32 {
      switch self {
      case .stepRecommended, .workflowTerminal: 0
      case .artifactsInconsistent, .featureUnknown, .stateInvalid: 1
      }
    }
  }

  public var featureID: String
  public var outcome: Outcome

  public init(featureID: String, outcome: Outcome) {
    self.featureID = featureID
    self.outcome = outcome
  }

  private static let optionalKeys = ["current_state", "activity", "role", "missing_artifacts"]

  /// The keys each outcome requires; every other key of `optionalKeys` must be absent (ai-dev
  /// `specs/005-sdd-workflow/contracts/workflow-next.md`, JSON format).
  private static func requiredKeys(_ outcome: String) -> Set<String>? {
    switch outcome {
    case "step_recommended": ["current_state", "activity", "role"]
    case "workflow_terminal": ["current_state"]
    case "artifacts_inconsistent": ["current_state", "missing_artifacts"]
    case "feature_unknown", "state_invalid": []
    default: nil
    }
  }

  /// The report when it holds every rule of contracts/ai-dev-next-doctor-consumption.md; nil otherwise.
  /// Keys outside the contract table are ignored.
  public static func validated(exitCode: Int32, standardOutput: Data, requestedID: String)
    -> NextStepReport?
  {
    guard let object = jsonObject(standardOutput),
      let featureID = object["feature_id"] as? String, featureID == requestedID,
      let outcomeToken = object["outcome"] as? String,
      let required = requiredKeys(outcomeToken)
    else { return nil }
    for key in optionalKeys where (object[key] != nil) != required.contains(key) {
      return nil
    }
    var state: WorkflowState?
    if required.contains("current_state") {
      guard let token = object["current_state"] as? String,
        let canonical = WorkflowState(token: token)
      else { return nil }
      state = canonical
    }
    let outcome: Outcome
    switch outcomeToken {
    case "step_recommended":
      guard let activity = object["activity"] as? String, object["role"] is String,
        let state
      else { return nil }
      outcome = .stepRecommended(state: state, activity: activity)
    case "workflow_terminal":
      guard let state else { return nil }
      outcome = .workflowTerminal(state: state)
    case "artifacts_inconsistent":
      guard let missing = object["missing_artifacts"] as? [String], !missing.isEmpty,
        let state
      else { return nil }
      outcome = .artifactsInconsistent(state: state, missing: missing)
    case "feature_unknown":
      outcome = .featureUnknown
    default:
      outcome = .stateInvalid
    }
    guard outcome.impliedExitCode == exitCode else { return nil }
    return NextStepReport(featureID: featureID, outcome: outcome)
  }

  /// A watch `next` object, which carries no exit code: validated with the exit code its outcome
  /// implies.
  public static func validated(nextObject: Data, requestedID: String) -> NextStepReport? {
    guard let token = jsonObject(nextObject)?["outcome"] as? String else { return nil }
    let exitCode: Int32
    switch token {
    case "step_recommended", "workflow_terminal": exitCode = 0
    case "artifacts_inconsistent", "feature_unknown", "state_invalid": exitCode = 1
    default: return nil
    }
    return validated(exitCode: exitCode, standardOutput: nextObject, requestedID: requestedID)
  }

  /// Interprets a completed `workflow next` run.
  public static func interpret(exitCode: Int32, standardOutput: Data, requestedID: String)
    -> ReadResult<NextStepReport>
  {
    if exitCode == 2 { return .failed(.exit2) }
    guard
      let report = validated(
        exitCode: exitCode, standardOutput: standardOutput, requestedID: requestedID)
    else { return .failed(.unreadable) }
    return .report(report)
  }
}

/// `ai-dev doctor --format json`, or a watch `environment` object (research E3).
public struct EnvironmentReport: Sendable, Equatable {
  public struct Check: Sendable, Equatable {
    public var id: String
    /// ai-dev's check name, shown verbatim.
    public var name: String
    /// ai-dev's grouping, shown verbatim.
    public var area: String
    public var failed: Bool
    /// Why it fails and what to do about it, verbatim; empty when it passes.
    public var explanation: String
    public var remediation: String

    public init(
      id: String, name: String, area: String = "", failed: Bool, explanation: String = "",
      remediation: String = ""
    ) {
      self.id = id
      self.name = name
      self.area = area
      self.failed = failed
      self.explanation = explanation
      self.remediation = remediation
    }
  }

  public var ready: Bool
  /// In ai-dev's order.
  public var checks: [Check]

  public init(ready: Bool, checks: [Check]) {
    self.ready = ready
    self.checks = checks
  }

  /// The two Spec Kit integration checks: one failing is excused while the other passes (research E4).
  private static let integrationIDs = ["claude-integration", "codex-integration"]

  /// The first failing check that counts, in ai-dev's order (research E4); nil when none counts.
  public var firstCountingFailure: Check? {
    checks.first { check in
      guard check.failed else { return false }
      guard let index = Self.integrationIDs.firstIndex(of: check.id) else { return true }
      let otherID = Self.integrationIDs[1 - index]
      let otherPasses = checks.contains { $0.id == otherID && !$0.failed }
      return !otherPasses
    }
  }

  /// A watch `environment` object, or a `doctor` report without its exit code: `overall` is `ready` or
  /// `not_ready`, `checks` is non-empty with string `id`, `name`, `area`, `explanation`, `remediation`
  /// and `status` (`pass` or `fail`), and `ready` holds exactly when no check fails. Unknown members are ignored. Anything else is nil.
  public static func validated(environmentObject: Data) -> EnvironmentReport? {
    guard let object = jsonObject(environmentObject),
      let overall = object["overall"] as? String, overall == "ready" || overall == "not_ready",
      let items = object["checks"] as? [Any], !items.isEmpty
    else { return nil }
    var checks: [Check] = []
    for item in items {
      guard let fields = item as? [String: Any],
        let id = fields["id"] as? String,
        let name = fields["name"] as? String,
        let area = fields["area"] as? String,
        let explanation = fields["explanation"] as? String,
        let remediation = fields["remediation"] as? String,
        let status = fields["status"] as? String, status == "pass" || status == "fail"
      else { return nil }
      checks.append(
        Check(
          id: id, name: name, area: area, failed: status == "fail", explanation: explanation,
          remediation: remediation))
    }
    let ready = overall == "ready"
    guard ready == !checks.contains(where: \.failed) else { return nil }
    return EnvironmentReport(ready: ready, checks: checks)
  }

  /// Interprets a completed `doctor` run: exit 0 ⇔ `ready`, exit 1 ⇔ `not_ready`, exit 2 → `.exit2`.
  public static func interpret(exitCode: Int32, standardOutput: Data) -> ReadResult<
    EnvironmentReport
  > {
    if exitCode == 2 { return .failed(.exit2) }
    guard exitCode == 0 || exitCode == 1,
      let report = validated(environmentObject: standardOutput),
      report.ready == (exitCode == 0)
    else { return .failed(.unreadable) }
    return .report(report)
  }
}

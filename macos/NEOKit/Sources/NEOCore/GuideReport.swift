import Foundation

/// Where a role assignment comes from (ai-dev `specs/011-agent-setup`).
public enum ConfigurationSource: String, Sendable, Equatable {
  case builtIn = "built_in"
  case project
}

/// The five roles of ai-dev (`specs/003-agent-role-selection`).
public enum Role: String, Sendable, Equatable, CaseIterable {
  case specification, planning, implementation, review, remediation
}

/// The availability of the agent `workflow guide` recommends (spec 005 research F2).
public enum GuideAvailability: String, Sendable, Equatable {
  case available, unavailable, inconsistent
  case configurationInvalid = "configuration_invalid"
}

/// One template of `workflow guide`: text to show, never a command NEO runs.
public struct GuideTemplate: Sendable, Equatable {
  /// Free text: ai-dev may add kinds (research F2).
  public var kind: String
  public var label: String
  public var command: String
  public var humanSlots: [String]
  /// Empty when ai-dev gives none.
  public var optionalFlags: [String]

  public init(
    kind: String, label: String, command: String, humanSlots: [String], optionalFlags: [String] = []
  ) {
    self.kind = kind
    self.label = label
    self.command = command
    self.humanSlots = humanSlots
    self.optionalFlags = optionalFlags
  }

  fileprivate init?(_ item: Any) {
    guard let fields = item as? [String: Any],
      let kind = fields["kind"] as? String,
      let label = fields["label"] as? String,
      let command = fields["command"] as? String,
      let humanSlots = fields["human_slots"] as? [String]
    else { return nil }
    var optionalFlags: [String] = []
    if let value = fields["optional_flags"] {
      guard let flags = value as? [String] else { return nil }
      optionalFlags = flags
    }
    self.init(
      kind: kind, label: label, command: command, humanSlots: humanSlots,
      optionalFlags: optionalFlags)
  }
}

/// `ai-dev workflow guide --format json -- <id>` (spec 005 contracts/adapter-consumption.md). Texts are
/// ai-dev's, verbatim.
public struct GuideReport: Sendable, Equatable {
  public static let schema = "ai-dev.workflow-guide/v1"

  public enum Outcome: String, Sendable, Equatable {
    case stepRecommended = "step_recommended"
    case workflowTerminal = "workflow_terminal"
    case artifactsInconsistent = "artifacts_inconsistent"
    case featureUnknown = "feature_unknown"
    case stateInvalid = "state_invalid"

    /// The exit code `ai-dev workflow guide` gives with this outcome.
    public var impliedExitCode: Int32 {
      switch self {
      case .stepRecommended, .workflowTerminal: 0
      case .artifactsInconsistent, .featureUnknown, .stateInvalid: 1
      }
    }
  }

  public var featureID: String
  public var outcome: Outcome
  /// Nil for `featureUnknown` and `stateInvalid`.
  public var state: WorkflowState?
  /// `activity`, `role`, `availability` and `source` are set for `stepRecommended` only.
  public var activity: String?
  public var role: Role?
  /// Also nil when `availability` is `configurationInvalid`.
  public var agentID: String?
  public var availability: GuideAvailability?
  public var source: ConfigurationSource?
  /// Non-empty for `artifactsInconsistent` only.
  public var missingArtifacts: [String]
  public var templates: [GuideTemplate]
  public var statement: String

  public init(
    featureID: String, outcome: Outcome, state: WorkflowState? = nil, activity: String? = nil,
    role: Role? = nil, agentID: String? = nil, availability: GuideAvailability? = nil,
    source: ConfigurationSource? = nil, missingArtifacts: [String] = [],
    templates: [GuideTemplate], statement: String
  ) {
    self.featureID = featureID
    self.outcome = outcome
    self.state = state
    self.activity = activity
    self.role = role
    self.agentID = agentID
    self.availability = availability
    self.source = source
    self.missingArtifacts = missingArtifacts
    self.templates = templates
    self.statement = statement
  }

  /// The members whose presence depends on the outcome.
  private enum Key: String, CaseIterable {
    case currentState = "current_state"
    case activity, role, agent
    case availability = "agent_availability"
    case source
    case missingArtifacts = "missing_artifacts"
  }

  private static func requiredKeys(_ outcome: Outcome, _ availability: GuideAvailability?) -> Set<
    Key
  > {
    switch outcome {
    case .stepRecommended:
      availability == .configurationInvalid
        ? [.currentState, .activity, .role, .availability, .source]
        : [.currentState, .activity, .role, .agent, .availability, .source]
    case .workflowTerminal: [.currentState]
    case .artifactsInconsistent: [.currentState, .missingArtifacts]
    case .featureUnknown, .stateInvalid: []
    }
  }

  /// Interprets a completed `workflow guide` run: exit 2 → `.exit2`; any broken rule of the contract →
  /// `.unreadable`. Unknown members are ignored.
  public static func interpret(exitCode: Int32, standardOutput: Data, requestedID: String)
    -> ReadResult<GuideReport>
  {
    if exitCode == 2 { return .failed(.exit2) }
    guard
      let report = validated(
        exitCode: exitCode, standardOutput: standardOutput, requestedID: requestedID)
    else { return .failed(.unreadable) }
    return .report(report)
  }

  private static func validated(exitCode: Int32, standardOutput: Data, requestedID: String)
    -> GuideReport?
  {
    guard let object = jsonObject(standardOutput),
      object["schema_version"] as? String == schema,
      object["feature_id"] as? String == requestedID,
      let outcome = (object["outcome"] as? String).flatMap(Outcome.init(rawValue:)),
      outcome.impliedExitCode == exitCode,
      let statement = object["statement"] as? String,
      let items = object["templates"] as? [Any]
    else { return nil }
    let templates = items.compactMap(GuideTemplate.init)
    guard templates.count == items.count else { return nil }

    func text(_ key: Key) -> String? { object[key.rawValue] as? String }
    let availability = text(.availability).flatMap(GuideAvailability.init(rawValue:))
    let required = requiredKeys(outcome, availability)
    for key in Key.allCases where (object[key.rawValue] != nil) != required.contains(key) {
      return nil
    }
    var report = GuideReport(
      featureID: requestedID, outcome: outcome,
      state: text(.currentState).flatMap(WorkflowState.init(token:)),
      activity: text(.activity), role: text(.role).flatMap(Role.init(rawValue:)),
      agentID: text(.agent), availability: availability,
      source: text(.source).flatMap(ConfigurationSource.init(rawValue:)), templates: templates,
      statement: statement)
    if required.contains(.missingArtifacts) {
      guard let missing = object[Key.missingArtifacts.rawValue] as? [String], !missing.isEmpty
      else {
        return nil
      }
      report.missingArtifacts = missing
    }
    // A required member of the wrong type, or outside its closed set, decoded to nil above.
    for key in required {
      let decoded =
        switch key {
        case .currentState: report.state != nil
        case .activity: report.activity != nil
        case .role: report.role != nil
        case .agent: report.agentID != nil
        case .availability: report.availability != nil
        case .source: report.source != nil
        case .missingArtifacts: true
        }
      guard decoded else { return nil }
    }
    if outcome == .workflowTerminal, report.state != .approved, report.state != .abandoned {
      return nil
    }
    return report
  }
}

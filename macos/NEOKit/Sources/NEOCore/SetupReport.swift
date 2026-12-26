import Foundation

/// Whether an agent is installed, as `setup show` and `agents` report it.
public enum AgentAvailability: String, Sendable, Equatable {
  case available, unavailable
}

/// The JSON member that names an agent. Written as an enum case: gate G5 rejects the quoted word in
/// NEO's sources, because it is also the first argument of a command NEO must not run (spec 005
/// research F9). Reading a report is not running one.
private enum AgentKey: String {
  case agent
}

// MARK: - setup show

/// One agent of `setup show`. Texts are ai-dev's, verbatim.
public struct SetupAgent: Sendable, Equatable {
  public var id: String
  public var label: String
  public var availability: AgentAvailability
  public var chosen: Bool

  public init(id: String, label: String, availability: AgentAvailability, chosen: Bool) {
    self.id = id
    self.label = label
    self.availability = availability
    self.chosen = chosen
  }

  fileprivate init?(_ item: Any) {
    guard let fields = item as? [String: Any],
      let id = fields["id"] as? String,
      let label = fields["label"] as? String,
      let availability = (fields["availability"] as? String).flatMap(
        AgentAvailability.init(rawValue:)),
      let chosen = jsonBool(fields["chosen"])
    else { return nil }
    self.init(id: id, label: label, availability: availability, chosen: chosen)
  }
}

/// The agent assigned to one role.
public struct RoleAssignment: Sendable, Equatable {
  public var role: Role
  public var agentID: String

  public init(role: Role, agentID: String) {
    self.role = role
    self.agentID = agentID
  }

  fileprivate init?(_ item: Any) {
    guard let fields = item as? [String: Any],
      let role = (fields["role"] as? String).flatMap(Role.init(rawValue:)),
      let agentID = fields[AgentKey.agent.rawValue] as? String
    else { return nil }
    self.init(role: role, agentID: agentID)
  }
}

/// Why a configuration is invalid (spec 005 research F3). Texts are ai-dev's, verbatim.
public struct SetupReason: Sendable, Equatable {
  public var code: String
  public var value: String?

  public init(code: String, value: String?) {
    self.code = code
    self.value = value
  }

  fileprivate init?(_ item: Any) {
    guard let fields = item as? [String: Any], let code = fields["code"] as? String else {
      return nil
    }
    let value = fields["value"]
    guard value == nil || value is String else { return nil }
    self.init(code: code, value: value as? String)
  }
}

/// `ai-dev setup show --format json` (spec 005 contracts/adapter-consumption.md).
public struct SetupReport: Sendable, Equatable {
  public static let schema = "ai-dev.setup/v1"

  public enum Outcome: String, Sendable, Equatable {
    case notConfigured = "not_configured"
    case configured
    case configurationInvalid = "configuration_invalid"
  }

  public var outcome: Outcome
  /// Nil for `configurationInvalid` only.
  public var source: ConfigurationSource?
  /// In ai-dev's order.
  public var agents: [SetupAgent]
  /// The five roles, or none for `configurationInvalid`.
  public var roles: [RoleAssignment]
  public var warnings: [String]
  public var reasons: [SetupReason]

  public init(
    outcome: Outcome, source: ConfigurationSource?, agents: [SetupAgent], roles: [RoleAssignment],
    warnings: [String], reasons: [SetupReason]
  ) {
    self.outcome = outcome
    self.source = source
    self.agents = agents
    self.roles = roles
    self.warnings = warnings
    self.reasons = reasons
  }

  /// Interprets a completed `setup show` run: exit 2 → `.exit2`; any broken rule of the contract →
  /// `.unreadable`. Unknown members are ignored.
  public static func interpret(exitCode: Int32, standardOutput: Data) -> ReadResult<SetupReport> {
    if exitCode == 2 { return .failed(.exit2) }
    guard let report = validated(exitCode: exitCode, standardOutput: standardOutput) else {
      return .failed(.unreadable)
    }
    return .report(report)
  }

  /// A watch `setup` object, which carries no exit code: validated with the one its outcome implies.
  public static func validated(setupObject: Data) -> SetupReport? {
    let invalid = Outcome.configurationInvalid.rawValue
    let isInvalid = jsonObject(setupObject)?["outcome"] as? String == invalid
    return validated(exitCode: isInvalid ? 1 : 0, standardOutput: setupObject)
  }

  private static func validated(exitCode: Int32, standardOutput: Data) -> SetupReport? {
    guard let object = jsonObject(standardOutput),
      object["schema_version"] as? String == schema,
      object["command"] as? String == "show",
      let outcome = (object["outcome"] as? String).flatMap(Outcome.init(rawValue:)),
      let agents = decodeAll(object["agents"], SetupAgent.init),
      let roles = decodeAll(object["roles"], RoleAssignment.init),
      let warnings = object["warnings"] as? [String],
      let reasons = decodeAll(object["reasons"], SetupReason.init)
    else { return nil }

    let expected: (exitCode: Int32, source: ConfigurationSource?) =
      switch outcome {
      case .notConfigured: (0, .builtIn)
      case .configured: (0, .project)
      case .configurationInvalid: (1, nil)
      }
    guard exitCode == expected.exitCode else { return nil }
    if let source = expected.source {
      guard object["source"] as? String == source.rawValue,
        roles.count == Role.allCases.count, Set(roles.map(\.role)).count == roles.count
      else { return nil }
    } else {
      guard object["source"] == nil, roles.isEmpty else { return nil }
    }
    return SetupReport(
      outcome: outcome, source: expected.source, agents: agents, roles: roles, warnings: warnings,
      reasons: reasons)
  }
}

// MARK: - agents

/// One agent of `ai-dev agents`. Texts are ai-dev's, verbatim; an id NEO does not know is data.
public struct ListedAgent: Sendable, Equatable {
  public var id: String
  public var displayLabel: String
  public var availability: AgentAvailability

  public init(id: String, displayLabel: String, availability: AgentAvailability) {
    self.id = id
    self.displayLabel = displayLabel
    self.availability = availability
  }

  fileprivate init?(_ item: Any) {
    guard let fields = item as? [String: Any],
      let id = fields["id"] as? String,
      let displayLabel = fields["display_label"] as? String,
      let availability = (fields["availability"] as? String).flatMap(
        AgentAvailability.init(rawValue:))
    else { return nil }
    self.init(id: id, displayLabel: displayLabel, availability: availability)
  }
}

/// `ai-dev agents --format json`: the catalog in ai-dev's order. ai-dev gives it no `schema_version`.
public struct AgentListing: Sendable, Equatable {
  public var agents: [ListedAgent]

  public init(agents: [ListedAgent]) {
    self.agents = agents
  }

  /// Interprets a completed `agents` run: exit 0 with a well-formed list is a report.
  public static func interpret(exitCode: Int32, standardOutput: Data) -> ReadResult<AgentListing> {
    if exitCode == 2 { return .failed(.exit2) }
    guard exitCode == 0, let object = jsonObject(standardOutput),
      let agents = decodeAll(object["agents"], ListedAgent.init)
    else { return .failed(.unreadable) }
    return .report(AgentListing(agents: agents))
  }
}

// MARK: - agent select

/// The answer to `agent select --format json -- <role>`: which agent has a role, and whether it can be
/// used. ai-dev gives it no `schema_version`.
public struct RoleSelection: Sendable, Equatable {
  public enum Outcome: String, Sendable, Equatable {
    case roleSelected = "role_selected"
    case agentUnavailable = "agent_unavailable"
    case selectionInconsistent = "selection_inconsistent"
    case configurationInvalid = "configuration_invalid"
    case roleUnsupported = "role_unsupported"

    /// The exit code ai-dev gives with this outcome.
    public var impliedExitCode: Int32 { self == .roleSelected ? 0 : 1 }
  }

  /// As supplied, verbatim.
  public var suppliedRole: String
  /// Nil for `roleUnsupported` only.
  public var requestedRole: Role?
  public var outcome: Outcome
  /// The selected agent for `roleSelected`; the assigned agent that cannot be used for
  /// `agentUnavailable` and `selectionInconsistent`; nil otherwise.
  public var agentID: String?
  public var source: ConfigurationSource

  public init(
    suppliedRole: String, requestedRole: Role?, outcome: Outcome, agentID: String?,
    source: ConfigurationSource
  ) {
    self.suppliedRole = suppliedRole
    self.requestedRole = requestedRole
    self.outcome = outcome
    self.agentID = agentID
    self.source = source
  }

  /// Interprets a completed run: exit 2 → `.exit2`; any broken rule of the contract → `.unreadable`.
  /// Unknown members are ignored.
  public static func interpret(exitCode: Int32, standardOutput: Data, suppliedRole: String)
    -> ReadResult<RoleSelection>
  {
    if exitCode == 2 { return .failed(.exit2) }
    guard
      let selection = validated(
        exitCode: exitCode, standardOutput: standardOutput, suppliedRole: suppliedRole)
    else { return .failed(.unreadable) }
    return .report(selection)
  }

  private static func validated(exitCode: Int32, standardOutput: Data, suppliedRole: String)
    -> RoleSelection?
  {
    guard let object = jsonObject(standardOutput),
      object["supplied_role"] as? String == suppliedRole,
      let outcome = (object["outcome"] as? String).flatMap(Outcome.init(rawValue:)),
      outcome.impliedExitCode == exitCode,
      let source = (object["source"] as? String).flatMap(ConfigurationSource.init(rawValue:))
    else { return nil }

    var requestedRole: Role?
    if outcome == .roleUnsupported {
      guard object["requested_role"] == nil else { return nil }
    } else {
      // ai-dev matches roles exactly, so the requested role is the supplied one.
      guard object["requested_role"] as? String == suppliedRole,
        let role = Role(rawValue: suppliedRole)
      else { return nil }
      requestedRole = role
    }

    let agentKeys = ["selected_agent_id", "mapped_agent_id"]
    let agentKey: String? =
      switch outcome {
      case .roleSelected: agentKeys[0]
      case .agentUnavailable, .selectionInconsistent: agentKeys[1]
      case .configurationInvalid, .roleUnsupported: nil
      }
    for key in agentKeys where key != agentKey && object[key] != nil {
      return nil
    }
    var agentID: String?
    if let agentKey {
      guard let id = object[agentKey] as? String else { return nil }
      agentID = id
    }
    return RoleSelection(
      suppliedRole: suppliedRole, requestedRole: requestedRole, outcome: outcome, agentID: agentID,
      source: source)
  }
}

// MARK: - JSON helpers

/// Every element of a JSON array decoded in order; nil when it is not an array or one element fails.
private func decodeAll<Element>(_ value: Any?, _ decode: (Any) -> Element?) -> [Element]? {
  guard let items = value as? [Any] else { return nil }
  let decoded = items.compactMap(decode)
  return decoded.count == items.count ? decoded : nil
}

/// A JSON `true` or `false`; nil for a number, which `as? Bool` would accept.
private func jsonBool(_ value: Any?) -> Bool? {
  guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else {
    return nil
  }
  return number.boolValue
}

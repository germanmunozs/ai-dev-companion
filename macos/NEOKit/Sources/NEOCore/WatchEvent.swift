import Foundation

/// The state of one feature as `ai-dev watch` reports it: spec 001's `workflow state` outcome
/// (spec 002 data-model.md, *WatchEvent*).
public typealias FeatureState = WorkflowStateReport.Outcome

/// Why `ai-dev watch` stopped (`watch_stopped` `reason`).
public enum StopReason: Sendable, Equatable {
  case signal
  case projectGone
  case watchUnavailable
  case internalError
  /// A reason this NEO does not know, verbatim.
  case other(String)

  init(_ raw: String) {
    switch raw {
    case "signal": self = .signal
    case "project_gone": self = .projectGone
    case "watch_unavailable": self = .watchUnavailable
    case "internal_error": self = .internalError
    default: self = .other(raw)
    }
  }
}

/// The `decision` of a `workflow_state_changed`'s `human_gate` (spec 004 research E8). Only the
/// decision is read; `approver`, `reason` and the rest never are.
public enum HumanGateDecision: Sendable, Equatable {
  case approval
  case abandonment
  /// A decision this version of NEO does not know; never celebrated.
  case other(String)

  init(_ raw: String) {
    switch raw {
    case "approval": self = .approval
    case "abandonment": self = .abandonment
    default: self = .other(raw)
    }
  }
}

/// One accepted line of `ai-dev watch --format json` (spec 002 research W2, spec 006
/// contracts/ai-dev-project-consumption.md).
public struct WatchEvent: Sendable, Equatable {
  public enum Kind: Sendable, Equatable {
    case snapshot(ProjectSnapshot)
    /// `humanGate` is nil when `human_gate` is absent or null.
    case workflowStateChanged(feature: String, state: FeatureState, humanGate: HumanGateDecision?)
    case featureAdded(ProjectFeature)
    case featureRemoved(feature: String)
    case nextStepChanged(feature: String, next: NextStepReport)
    case artifactsChanged(feature: String, [ArtifactStatus])
    /// The project's full agent setup.
    case agentsConfigChanged(SetupReport)
    /// The project's full environment after a check changed (spec 004 US3); `checks` is not read.
    case environmentChanged(environment: EnvironmentReport)
    case resyncRequired
    /// `detail` and `remedy` are ai-dev's text, verbatim.
    case watchStopped(reason: StopReason, detail: String?, remedy: String?)
    case heartbeat
    /// Any other type; NEO ignores it, but its `seq` still counts.
    case other(type: String)
  }

  public static let schema = "ai-dev.watch/v1"

  /// ≥ 1.
  public var seq: Int
  public var kind: Kind

  public init(seq: Int, kind: Kind) {
    self.seq = seq
    self.kind = kind
  }

  /// The event of one line without its `\n`, or nil when the contract rejects it. Only the members
  /// NEO uses are read: of `human_gate` only `decision`, and `from`, `to`, `time` and `project` never.
  /// One missing or malformed member rejects the line (spec 006 research P4).
  public static func decode(line: Data) -> WatchEvent? {
    guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
      object["schema_version"] as? String == schema,
      let seq = integer(object["seq"]), seq >= 1,
      let type = object["type"] as? String,
      let data = object["data"] as? [String: Any],
      let kind = kind(type: type, data: data)
    else { return nil }
    return WatchEvent(seq: seq, kind: kind)
  }

  private static func kind(type: String, data: [String: Any]) -> Kind? {
    switch type {
    case "snapshot":
      guard let entries = data["features"] as? [Any],
        let setup = setup(data["setup"]),
        let environment = environment(data["environment"])
      else { return nil }
      let features = entries.compactMap(feature)
      guard features.count == entries.count,
        let project = ProjectSnapshot(features: features, setup: setup, environment: environment)
      else { return nil }
      return .snapshot(project)
    case "workflow_state_changed":
      guard let feature = data["feature"] as? String,
        let state = state(data["state"], feature: feature),
        let humanGate = humanGate(data["human_gate"])
      else { return nil }
      return .workflowStateChanged(feature: feature, state: state, humanGate: humanGate)
    case "feature_added":
      return feature(data).map { .featureAdded($0) }
    case "artifacts_changed":
      guard let feature = data["feature"] as? String,
        let artifacts = artifacts(data["artifacts"])
      else { return nil }
      return .artifactsChanged(feature: feature, artifacts)
    case "agents_config_changed":
      return setup(data["setup"]).map { .agentsConfigChanged($0) }
    case "next_step_changed":
      guard let feature = data["feature"] as? String,
        let next = next(data["next"], feature: feature)
      else { return nil }
      return .nextStepChanged(feature: feature, next: next)
    case "environment_changed":
      guard let environment = environment(data["environment"]) else { return nil }
      return .environmentChanged(environment: environment)
    case "feature_removed":
      guard let feature = data["feature"] as? String else { return nil }
      return .featureRemoved(feature: feature)
    case "resync_required":
      return .resyncRequired
    case "watch_stopped":
      guard let reason = data["reason"] as? String,
        let detail = optionalString(data["detail"]),
        let remedy = optionalString(data["remedy"])
      else { return nil }
      return .watchStopped(reason: StopReason(reason), detail: detail, remedy: remedy)
    case "heartbeat":
      return .heartbeat
    default:
      return .other(type: type)
    }
  }

  /// A `state` object validated with spec 001's rules for `feature`.
  private static func state(_ value: Any?, feature: String) -> FeatureState? {
    guard let object = value as? [String: Any],
      let data = try? JSONSerialization.data(withJSONObject: object),
      let report = WorkflowStateReport.validated(stateObject: data, requestedID: feature)
    else { return nil }
    return report.outcome
  }

  /// `.some(nil)` when absent or null, `.some(decision)` for an object with a string `decision`, nil
  /// (reject the line) for anything else.
  private static func humanGate(_ value: Any?) -> HumanGateDecision?? {
    switch value {
    case nil, is NSNull: return .some(nil)
    case let object as [String: Any]:
      guard let decision = object["decision"] as? String else { return nil }
      return .some(HumanGateDecision(decision))
    default: return nil
    }
  }

  /// A `<Feature>` object.
  private static func feature(_ value: Any) -> ProjectFeature? {
    guard let object = value as? [String: Any],
      let id = object["feature"] as? String,
      let state = state(object["state"], feature: id),
      let next = next(object["next"], feature: id),
      let artifacts = artifacts(object["artifacts"])
    else { return nil }
    return ProjectFeature(id: id, state: state, next: next, artifacts: artifacts)
  }

  private static func artifacts(_ value: Any?) -> [ArtifactStatus]? {
    guard let items = value as? [Any] else { return nil }
    let artifacts = items.compactMap { item -> ArtifactStatus? in
      guard let fields = item as? [String: Any],
        let name = fields["name"] as? String, let status = fields["status"] as? String
      else { return nil }
      return ArtifactStatus(name: name, status: status)
    }
    return artifacts.count == items.count ? artifacts : nil
  }

  /// A `setup` object validated with `setup show`'s rules (spec 005).
  private static func setup(_ value: Any?) -> SetupReport? {
    guard let object = value as? [String: Any],
      let data = try? JSONSerialization.data(withJSONObject: object)
    else { return nil }
    return SetupReport.validated(setupObject: data)
  }

  /// A `next` object validated with `workflow next`'s rules for `feature` (spec 004 research E1).
  private static func next(_ value: Any?, feature: String) -> NextStepReport? {
    guard let object = value as? [String: Any],
      let data = try? JSONSerialization.data(withJSONObject: object)
    else { return nil }
    return NextStepReport.validated(nextObject: data, requestedID: feature)
  }

  /// An `environment` object validated with `doctor`'s rules (spec 004 research E3).
  private static func environment(_ value: Any?) -> EnvironmentReport? {
    guard let object = value as? [String: Any],
      let data = try? JSONSerialization.data(withJSONObject: object)
    else { return nil }
    return EnvironmentReport.validated(environmentObject: data)
  }

  /// An integer JSON number; booleans and fractional numbers are not.
  private static func integer(_ value: Any?) -> Int? {
    guard let number = value as? NSNumber,
      CFGetTypeID(number) != CFBooleanGetTypeID(),
      !CFNumberIsFloatType(number)
    else { return nil }
    return number.intValue
  }

  /// `.some(nil)` when absent or null, `.some(text)` for a string, nil for anything else.
  private static func optionalString(_ value: Any?) -> String?? {
    switch value {
    case nil, is NSNull: .some(nil)
    case let text as String: .some(text)
    default: nil
    }
  }
}

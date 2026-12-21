import Foundation

/// The state of one feature as `ai-dev watch` reports it: spec 001's `workflow state` outcome
/// (spec 002 data-model.md, *WatchEvent*).
public typealias FeatureState = WorkflowStateReport.Outcome

/// One feature of a `snapshot` or `feature_added` (spec 004 research E5): its state and its next step.
public struct WatchFeature: Sendable, Equatable {
  public var state: FeatureState
  public var next: NextStepReport

  public init(state: FeatureState, next: NextStepReport) {
    self.state = state
    self.next = next
  }
}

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

/// One accepted line of `ai-dev watch --format json` (spec 002 data-model.md, research W2,
/// contracts/ai-dev-watch-consumption.md *Line acceptance*).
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

public struct WatchEvent: Sendable, Equatable {
  public enum Kind: Sendable, Equatable {
    /// Features keyed by feature id, and the project's environment.
    case snapshot(features: [String: WatchFeature], environment: EnvironmentReport)
    /// `humanGate` is nil when `human_gate` is absent or null.
    case workflowStateChanged(feature: String, state: FeatureState, humanGate: HumanGateDecision?)
    case featureAdded(feature: String, WatchFeature)
    case featureRemoved(feature: String)
    case nextStepChanged(feature: String, next: NextStepReport)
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
  /// NEO uses are read; of `human_gate` only `decision`, and `from`, `to`, `time` and `project` never. A present but
  /// malformed `next` or `environment` rejects the line (spec 004 research E5).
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
        let environment = environment(data["environment"])
      else { return nil }
      var features: [String: WatchFeature] = [:]
      for entry in entries {
        guard let entry = entry as? [String: Any],
          let feature = entry["feature"] as? String,
          let watchFeature = watchFeature(entry, feature: feature)
        else { return nil }
        features[feature] = watchFeature
      }
      return .snapshot(features: features, environment: environment)
    case "workflow_state_changed":
      guard let feature = data["feature"] as? String,
        let state = state(data["state"], feature: feature),
        let humanGate = humanGate(data["human_gate"])
      else { return nil }
      return .workflowStateChanged(feature: feature, state: state, humanGate: humanGate)
    case "feature_added":
      guard let feature = data["feature"] as? String,
        let watchFeature = watchFeature(data, feature: feature)
      else { return nil }
      return .featureAdded(feature: feature, watchFeature)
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

  /// A `<Feature>` object's `state` and `next` for `feature`.
  private static func watchFeature(_ object: [String: Any], feature: String) -> WatchFeature? {
    guard let state = state(object["state"], feature: feature),
      let next = next(object["next"], feature: feature)
    else { return nil }
    return WatchFeature(state: state, next: next)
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

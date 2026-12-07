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

/// One accepted line of `ai-dev watch --format json` (spec 002 data-model.md, research W2,
/// contracts/ai-dev-watch-consumption.md *Line acceptance*).
public struct WatchEvent: Sendable, Equatable {
  public enum Kind: Sendable, Equatable {
    /// Keyed by feature id.
    case snapshot(features: [String: FeatureState])
    case workflowStateChanged(feature: String, state: FeatureState)
    case featureAdded(feature: String, state: FeatureState)
    case featureRemoved(feature: String)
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
  /// NEO uses are read; `human_gate`, `from`, `to`, `time` and `project` never are.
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
      guard let entries = data["features"] as? [Any] else { return nil }
      var features: [String: FeatureState] = [:]
      for entry in entries {
        guard let entry = entry as? [String: Any],
          let feature = entry["feature"] as? String,
          let state = state(entry["state"], feature: feature)
        else { return nil }
        features[feature] = state
      }
      return .snapshot(features: features)
    case "workflow_state_changed", "feature_added":
      guard let feature = data["feature"] as? String,
        let state = state(data["state"], feature: feature)
      else { return nil }
      return type == "feature_added"
        ? .featureAdded(feature: feature, state: state)
        : .workflowStateChanged(feature: feature, state: state)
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

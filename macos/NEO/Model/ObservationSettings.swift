import Foundation
import NEOCore

/// NEO's preferences as the observation service and the ViewModels see them (spec 003 FR-024, research
/// M7), so tests can use an in-memory double.
protocol ObservationPreferences: Sendable {
  /// The stored choice; missing or empty values mean nothing is chosen.
  var target: ObservationTarget { get }
  /// The absolute path of the ai-dev chosen by hand; nil means the automatic search.
  var manualAIDevPath: String? { get }
  /// Stores the absolute path of the chosen project folder.
  func setProjectPath(_ path: String)
  /// Stores the feature id exactly as typed.
  func setFeatureID(_ id: String)
  /// Stores the ai-dev chosen by hand; nil restores the automatic search.
  func setManualAIDevPath(_ path: String?)
}

/// What NEO observes, kept in NEO's own preferences (research R14, FR-022, CLAUDE.md rule 7): domain
/// `io.github.germanmunozs.neo`, never a file of ai-dev or of the project.
struct ObservationSettings: ObservationPreferences, @unchecked Sendable {
  static let projectPathKey = "observation.projectPath"
  static let featureIDKey = "observation.featureID"
  /// Spec 002 contracts/ui-surface.md, *Preferences*.
  static let manualAIDevPathKey = "aidev.manualPath"

  /// `UserDefaults` is thread-safe; tests pass an isolated suite.
  let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  /// The stored choice; missing or empty values mean nothing is chosen.
  var target: ObservationTarget {
    ObservationTarget(
      projectPath: defaults.string(forKey: Self.projectPathKey),
      featureID: defaults.string(forKey: Self.featureIDKey))
  }

  /// Stores the absolute path of the chosen project folder.
  func setProjectPath(_ path: String) {
    defaults.set(path, forKey: Self.projectPathKey)
  }

  /// Stores the feature id exactly as typed.
  func setFeatureID(_ id: String) {
    defaults.set(id, forKey: Self.featureIDKey)
  }

  /// The absolute path of the ai-dev chosen by hand; nil (or empty) means the automatic search.
  var manualAIDevPath: String? {
    guard let path = defaults.string(forKey: Self.manualAIDevPathKey), !path.isEmpty else {
      return nil
    }
    return path
  }

  /// Stores the ai-dev chosen by hand; nil removes the key and restores the automatic search.
  func setManualAIDevPath(_ path: String?) {
    if let path {
      defaults.set(path, forKey: Self.manualAIDevPathKey)
    } else {
      defaults.removeObject(forKey: Self.manualAIDevPathKey)
    }
  }
}

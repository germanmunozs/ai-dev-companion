import Foundation
import NEOCore

/// What NEO observes, kept in NEO's own preferences (research R14, FR-022, CLAUDE.md rule 7): domain
/// `io.github.germanmunozs.neo`, never a file of ai-dev or of the project.
struct ObservationSettings: @unchecked Sendable {
  static let projectPathKey = "observation.projectPath"
  static let featureIDKey = "observation.featureID"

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
}

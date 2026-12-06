import Foundation
import NEOCore
import Testing

@testable import NEO

/// Research R14, FR-022, contracts/ui-surface.md (*Preferences*).
struct ObservationSettingsTests {
  /// An isolated defaults suite, removed afterwards.
  private func withSuite(_ body: (UserDefaults, ObservationSettings) throws -> Void) rethrows {
    let name = "io.github.germanmunozs.neo.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    try body(defaults, ObservationSettings(defaults: defaults))
  }

  @Test("the keys are exactly observation.projectPath and observation.featureID")
  func keys() {
    #expect(ObservationSettings.projectPathKey == "observation.projectPath")
    #expect(ObservationSettings.featureIDKey == "observation.featureID")
  }

  @Test("missing or empty values → nothing chosen")
  func nothingChosen() {
    withSuite { defaults, settings in
      #expect(settings.target.chosen == nil)
      defaults.set("/p", forKey: ObservationSettings.projectPathKey)
      #expect(settings.target.chosen == nil)
      defaults.set("", forKey: ObservationSettings.featureIDKey)
      #expect(settings.target.chosen == nil)
      defaults.set("f", forKey: ObservationSettings.featureIDKey)
      defaults.set("", forKey: ObservationSettings.projectPathKey)
      #expect(settings.target.chosen == nil)
    }
  }

  @Test("written values come back exactly as typed")
  func roundTrip() {
    withSuite { defaults, settings in
      for (path, id) in [
        ("/Users/x/My Project", " 004 login "), ("/tmp/\"q\"", "it's\nnew"),
        ("/tmp/ñandú", "日本-001"),
      ] {
        settings.setProjectPath(path)
        settings.setFeatureID(id)
        #expect(settings.target == ObservationTarget(projectPath: path, featureID: id))
        #expect(defaults.string(forKey: "observation.projectPath") == path)
        #expect(defaults.string(forKey: "observation.featureID") == id)
      }
    }
  }
}

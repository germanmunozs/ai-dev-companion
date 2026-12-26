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

  @Test("missing or empty values → not chosen; a project counts without a feature (spec 006)")
  func nothingChosen() {
    withSuite { defaults, settings in
      #expect(settings.target.chosenProject == nil)
      #expect(settings.target.chosenFeature == nil)
      defaults.set("/p", forKey: ObservationSettings.projectPathKey)
      #expect(settings.target.chosenProject == "/p")
      #expect(settings.target.chosenFeature == nil)
      defaults.set("", forKey: ObservationSettings.featureIDKey)
      #expect(settings.target.chosenFeature == nil)
      defaults.set("f", forKey: ObservationSettings.featureIDKey)
      defaults.set("", forKey: ObservationSettings.projectPathKey)
      #expect(settings.target.chosenProject == nil)
      #expect(settings.target.chosenFeature == "f")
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

  // MARK: Manual ai-dev path (spec 002 contracts/ui-surface.md, *Preferences*)

  @Test("the manual path round-trips under aidev.manualPath; nil when absent; clearing removes it")
  func manualPath() {
    withSuite { defaults, settings in
      #expect(ObservationSettings.manualAIDevPathKey == "aidev.manualPath")
      #expect(settings.manualAIDevPath == nil)
      settings.setManualAIDevPath("/Users/me/my tools/ai-dev")
      #expect(settings.manualAIDevPath == "/Users/me/my tools/ai-dev")
      #expect(defaults.string(forKey: "aidev.manualPath") == "/Users/me/my tools/ai-dev")
      settings.setManualAIDevPath(nil)
      #expect(settings.manualAIDevPath == nil)
      #expect(defaults.object(forKey: "aidev.manualPath") == nil)
    }
  }

  // MARK: Preferences behind a protocol (spec 003 FR-024, research M7)

  @Test("ObservationSettings is the ObservationPreferences of the app")
  func conformsToPreferences() {
    withSuite { defaults, settings in
      let preferences: any ObservationPreferences = settings
      preferences.setProjectPath("/Users/x/My Project")
      preferences.setFeatureID(" 004 login ")
      preferences.setManualAIDevPath("/opt/tools/ai-dev")
      #expect(
        preferences.target
          == ObservationTarget(projectPath: "/Users/x/My Project", featureID: " 004 login "))
      #expect(preferences.manualAIDevPath == "/opt/tools/ai-dev")
      #expect(defaults.string(forKey: "observation.projectPath") == "/Users/x/My Project")
      #expect(defaults.string(forKey: "observation.featureID") == " 004 login ")
      #expect(defaults.string(forKey: "aidev.manualPath") == "/opt/tools/ai-dev")
      preferences.setManualAIDevPath(nil)
      #expect(preferences.manualAIDevPath == nil)
      #expect(defaults.object(forKey: "aidev.manualPath") == nil)
    }
  }
}

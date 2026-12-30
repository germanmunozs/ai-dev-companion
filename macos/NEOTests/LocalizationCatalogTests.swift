import Foundation
import Testing

/// FR-024, research R15: every string of the catalog in English and Spanish, translated, with the
/// same format specifiers.
struct LocalizationCatalogTests {
  /// `macos/NEO/Localizable.xcstrings`; this file is `macos/NEOTests/LocalizationCatalogTests.swift`.
  private static let catalog = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "NEO/Localizable.xcstrings")

  private struct Unit {
    var state: String?
    var value: String?
  }

  private func load() throws -> [String: [String: Unit]] {
    let data = try Data(contentsOf: Self.catalog)
    let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    let strings = try #require(root["strings"] as? [String: Any])
    var result: [String: [String: Unit]] = [:]
    for (key, entry) in strings {
      let localizations = (entry as? [String: Any])?["localizations"] as? [String: Any] ?? [:]
      var units: [String: Unit] = [:]
      for (language, value) in localizations {
        let unit = (value as? [String: Any])?["stringUnit"] as? [String: Any]
        units[language] = Unit(state: unit?["state"] as? String, value: unit?["value"] as? String)
      }
      result[key] = units
    }
    return result
  }

  private func specifiers(_ text: String) -> [String] {
    let regex = /%(?:\d+\$)?[-+ #0]*\d*(?:\.\d+)?(?:hh|h|ll|l|q|z|t|j)?[@dDiuUxXoOfFeEgGcCsSpaA%]/
    return text.matches(of: regex).map { String($0.output) }.sorted()
  }

  @Test("the catalog source language is English and it has strings")
  func sourceLanguage() throws {
    let data = try Data(contentsOf: Self.catalog)
    let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(root["sourceLanguage"] as? String == "en")
    #expect(!(try load()).isEmpty)
  }

  @Test("every key has non-empty, translated English and Spanish with matching specifiers")
  func complete() throws {
    for (key, units) in try load() {
      for language in ["en", "es"] {
        let unit = units[language]
        #expect(unit?.state == "translated", "\(key) [\(language)] state")
        #expect(unit?.value?.isEmpty == false, "\(key) [\(language)] value")
      }
      #expect(
        specifiers(units["en"]?.value ?? "") == specifiers(units["es"]?.value ?? ""),
        "\(key): format specifiers differ")
    }
  }

  @Test("the update mode keys of spec 002 exist in English and Spanish")
  func modeKeys() throws {
    let catalog = try load()
    for key in [
      "mode.live", "mode.starting", "mode.restarting", "mode.unavailable", "mode.unavailableBare",
      "mode.unsupported", "mode.notRetried", "mode.off",
    ] {
      let units = try #require(catalog[key], "\(key) missing")
      #expect(units["en"]?.value?.isEmpty == false, "\(key) [en]")
      #expect(units["es"]?.value?.isEmpty == false, "\(key) [es]")
    }
  }

  @Test("the manual path keys of spec 002 exist in English and Spanish")
  func manualPathKeys() throws {
    let catalog = try load()
    for key in [
      "aidev.automatic", "aidev.manual", "aidev.manualUnusable", "aidev.notFound",
      "aidev.versionUnknown", "menu.setAIDevPath", "menu.useAutomaticSearch",
      "dialog.chooseAIDev.title", "dialog.use", "reason.manualAIDevUnusable",
      "menu.installAIDev",
    ] {
      let units = try #require(catalog[key], "\(key) missing")
      #expect(units["en"]?.value?.isEmpty == false, "\(key) [en]")
      #expect(units["es"]?.value?.isEmpty == false, "\(key) [es]")
    }
  }

  @Test("the notification keys of spec 007 exist in English and Spanish")
  func notificationKeys() throws {
    let catalog = try load()
    for key in [
      "notification.review", "notification.several", "notification.agentRunFailed",
      "notification.agentRunFailed.body", "menu.turnOnNotifications",
      "menu.turnOffNotifications", "menu.notificationsAsking", "menu.notificationsBlocked",
      "menu.silenceNotifications", "menu.notificationsSilenced", "menu.resumeNotifications",
    ] {
      let units = try #require(catalog[key], "\(key) missing")
      #expect(units["en"]?.value?.isEmpty == false, "\(key) [en]")
      #expect(units["es"]?.value?.isEmpty == false, "\(key) [es]")
    }
  }

  @Test("the decision keys of spec 008 exist in English and Spanish")
  func decisionKeys() throws {
    let catalog = try load()
    let keys = catalog.keys.filter {
      $0.hasPrefix("decision.") || $0.hasPrefix("gate.") || $0.hasPrefix("approver.")
    }
    #expect(keys.count > 30)
    for key in keys + [
      "menu.approver", "panel.approve", "panel.approve.button", "panel.abandon",
      "panel.abandon.button",
    ] {
      let units = try #require(catalog[key], "\(key) missing")
      #expect(units["en"]?.value?.isEmpty == false, "\(key) [en]")
      #expect(units["es"]?.value?.isEmpty == false, "\(key) [es]")
    }
  }
}

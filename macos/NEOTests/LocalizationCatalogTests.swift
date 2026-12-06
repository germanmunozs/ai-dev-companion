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
}

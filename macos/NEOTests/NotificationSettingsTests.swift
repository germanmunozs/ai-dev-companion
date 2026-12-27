import Foundation
import Testing

@testable import NEO

/// Spec 007 data-model.md, *NotificationPreferences*; FR-014 and FR-019.
struct NotificationSettingsTests {
  @Test("off when nothing is stored; the choice survives a restart; a value of another type is off")
  func enabled() throws {
    let suite = "neo.tests.notifications.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let settings = NotificationSettings(defaults: defaults)
    #expect(!settings.areNotificationsEnabled)
    settings.setNotificationsEnabled(true)
    #expect(NotificationSettings(defaults: defaults).areNotificationsEnabled)
    settings.setNotificationsEnabled(false)
    #expect(!NotificationSettings(defaults: defaults).areNotificationsEnabled)
    for wrong: Any in ["yes", [1], Data([1])] {
      defaults.set(wrong, forKey: "notifications.enabled")
      #expect(!settings.areNotificationsEnabled, "\(wrong)")
    }
  }

  @Test("the end of the silence survives a restart; a value of another type is none")
  func silence() throws {
    let suite = "neo.tests.notifications.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let settings = NotificationSettings(defaults: defaults)
    #expect(settings.notificationsSilencedUntil == nil)
    let end = Date(timeIntervalSince1970: 1_800_000_000.5)
    settings.setNotificationsSilencedUntil(end)
    #expect(NotificationSettings(defaults: defaults).notificationsSilencedUntil == end)
    settings.setNotificationsSilencedUntil(nil)
    #expect(defaults.object(forKey: "notifications.silencedUntil") == nil)
    for wrong: Any in ["2027-01-15", 1_800_000_000, true] {
      defaults.set(wrong, forKey: "notifications.silencedUntil")
      #expect(settings.notificationsSilencedUntil == nil, "\(wrong)")
    }
  }
}

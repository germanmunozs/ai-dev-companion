import Foundation

/// What the user chose about notifications (spec 007 data-model.md, *NotificationPreferences*).
protocol NotificationPreferences: Sendable {
  var areNotificationsEnabled: Bool { get }
  func setNotificationsEnabled(_ enabled: Bool)
  /// The stored end of the silence, as it is: `Silence` decides whether it still counts.
  var notificationsSilencedUntil: Date? { get }
  func setNotificationsSilencedUntil(_ date: Date?)
}

/// The choice in NEO's own preferences (CLAUDE.md rule 7). Off when nothing is stored (FR-014). macOS's
/// permission is never stored: it is macOS's to say.
struct NotificationSettings: NotificationPreferences, @unchecked Sendable {
  static let enabledKey = "notifications.enabled"
  static let silencedUntilKey = "notifications.silencedUntil"

  /// `UserDefaults` is thread-safe; tests pass an isolated suite.
  let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  /// Not `bool(forKey:)`, which also reads a text such as "yes" as true.
  var areNotificationsEnabled: Bool { defaults.object(forKey: Self.enabledKey) as? Bool ?? false }

  func setNotificationsEnabled(_ enabled: Bool) {
    defaults.set(enabled, forKey: Self.enabledKey)
  }

  var notificationsSilencedUntil: Date? {
    defaults.object(forKey: Self.silencedUntilKey) as? Date
  }

  func setNotificationsSilencedUntil(_ date: Date?) {
    defaults.set(date, forKey: Self.silencedUntilKey)
  }
}

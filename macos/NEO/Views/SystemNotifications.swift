import NEOCore
import UserNotifications

/// `NotificationCenterPort` on macOS's notifications. The only file that may import UserNotifications
/// (gate G8, A7), and so the only one that can ask for the permission.
///
/// The framework answers on its own queues with types that are not `Sendable`: its closures are
/// `@Sendable` and only plain values leave them.
@MainActor
final class SystemNotifications: NSObject, NotificationCenterPort {
  var onClick: ((NotificationSubject?) -> Bool)?
  private let keyboard: KeyboardReturn

  init(keyboard: KeyboardReturn) {
    self.keyboard = keyboard
  }

  /// Call it before NEO finishes launching: only then does macOS deliver the click that opened NEO
  /// (research N3).
  func connect() {
    UNUserNotificationCenter.current().delegate = self
  }

  func permission() async -> NotificationPermission {
    await withCheckedContinuation { continuation in
      UNUserNotificationCenter.current().getNotificationSettings { @Sendable settings in
        continuation.resume(returning: Self.permission(settings.authorizationStatus))
      }
    }
  }

  func requestPermission() async -> NotificationPermission {
    await withCheckedContinuation { continuation in
      // Alerts only: no sound and no badge (FR-012).
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) {
        @Sendable granted, _ in
        continuation.resume(returning: granted ? .allowed : .denied)
      }
    }
  }

  func send(id: String, title: String, body: String, subject: NotificationSubject) async {
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.userInfo = subject.userInfo
    let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
    await withCheckedContinuation { continuation in
      // Refused when macOS does not allow NEO's notifications: the menu says so.
      UNUserNotificationCenter.current().add(request) { @Sendable _ in continuation.resume() }
    }
  }

  func delivered() async -> [DeliveredNotification] {
    await withCheckedContinuation { continuation in
      UNUserNotificationCenter.current().getDeliveredNotifications { @Sendable notifications in
        continuation.resume(
          returning: notifications.compactMap {
            let request = $0.request
            return NotificationSubject(userInfo: request.content.userInfo).map {
              DeliveredNotification(id: request.identifier, subject: $0)
            }
          })
      }
    }
  }

  func remove(ids: [String]) async {
    UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
  }

  private nonisolated static func permission(
    _ status: UNAuthorizationStatus
  ) -> NotificationPermission {
    switch status {
    case .notDetermined: .notAsked
    case .denied: .denied
    // `provisional` and any later kind also let NEO send.
    default: .allowed
    }
  }
}

extension SystemNotifications: UNUserNotificationCenterDelegate {
  /// Shown also when NEO happens to be the active app.
  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .list])
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    // The only thing a user can do with a notification without buttons, besides dismissing it.
    if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
      let subject = NotificationSubject(userInfo: response.notification.request.content.userInfo)
      Task { @MainActor in self.clicked(subject) }
    }
    completionHandler()
  }

  private func clicked(_ subject: NotificationSubject?) {
    keyboard.notificationClicked()
    if onClick?(subject) != true { keyboard.forget() }
  }
}

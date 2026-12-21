import AppKit

/// The AppKit side of `SystemEventSource` (spec 003 research M4): wake from the workspace center and
/// screen changes from the default center (FR-005, spec 001 research R4). Each notification is logged
/// once and sent to every stream handed out. The observers are removed when the adapter is released.
final class SystemEventsAdapter: SystemEventSource, @unchecked Sendable {
  private let lock = NSLock()
  private var continuations: [Int: AsyncStream<SystemEvent>.Continuation] = [:]
  private var nextID = 0
  private var observers: [(center: NotificationCenter, token: any NSObjectProtocol)] = []

  init() {
    observe(NSWorkspace.didWakeNotification, on: NSWorkspace.shared.notificationCenter, as: .wake)
    observe(
      NSApplication.didChangeScreenParametersNotification, on: .default, as: .screensChanged)
  }

  deinit {
    for observer in observers {
      observer.center.removeObserver(observer.token)
    }
    for continuation in continuations.values {
      continuation.finish()
    }
  }

  func events() -> AsyncStream<SystemEvent> {
    let (stream, continuation) = AsyncStream<SystemEvent>.makeStream()
    let id = lock.withLock {
      nextID += 1
      continuations[nextID] = continuation
      return nextID
    }
    continuation.onTermination = { [weak self] _ in
      guard let self else { return }
      _ = self.lock.withLock { self.continuations.removeValue(forKey: id) }
    }
    return stream
  }

  private func observe(
    _ name: Notification.Name, on center: NotificationCenter, as event: SystemEvent
  ) {
    let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
      Log.layout.info("Received \(name.rawValue, privacy: .public)")
      self?.send(event)
    }
    observers.append((center, token))
  }

  private func send(_ event: SystemEvent) {
    for continuation in lock.withLock({ Array(continuations.values) }) {
      continuation.yield(event)
    }
  }
}

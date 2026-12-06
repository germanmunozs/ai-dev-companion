import AppKit
import NEOCore

/// NEO's single refresh loop (research R11, FR-015): at launch, every 30 s, on wake, after the
/// project or feature changes, and on "Refresh Now". Requests during a refresh set a pending flag that
/// triggers exactly one more refresh when it ends, so two never overlap.
@MainActor
final class StatusRefresher {
  typealias Observe = @Sendable (ObservationTarget) async -> ObservationResult

  static let interval: Duration = .seconds(30)

  private let settings: ObservationSettings
  private let observe: Observe
  private var running: Task<Void, Never>?
  private var pending = false
  private var timer: Task<Void, Never>?
  private var wakeObserver: (any NSObjectProtocol)?

  /// The last published status.
  private(set) var status: NEOStatus = .initial
  /// Called on the main actor with each published status.
  var onStatus: ((NEOStatus) -> Void)?

  init(settings: ObservationSettings, observe: @escaping Observe) {
    self.settings = settings
    self.observe = observe
  }

  isolated deinit {
    stop()
  }

  /// Starts the 30 s timer and the wake observer, and refreshes at once. Tests never call it.
  func start() {
    guard timer == nil else { return }
    timer = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: Self.interval)
        guard !Task.isCancelled else { return }
        self?.requestRefresh()
      }
    }
    wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        Log.app.info("Refreshing after wake")
        self?.requestRefresh()
      }
    }
    requestRefresh()
  }

  func stop() {
    timer?.cancel()
    timer = nil
    if let wakeObserver {
      NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
    }
    wakeObserver = nil
  }

  /// Runs a refresh, or, while one runs, makes sure exactly one more runs after it.
  func requestRefresh() {
    guard running == nil else {
      pending = true
      return
    }
    running = Task { [weak self] in
      await self?.refreshUntilSettled()
    }
  }

  /// Saves the choice in NEO's preferences and requests one refresh.
  func updateTarget(projectPath: String, featureID: String) {
    settings.setProjectPath(projectPath)
    settings.setFeatureID(featureID)
    requestRefresh()
  }

  /// Waits until no refresh runs or is pending (for tests).
  func waitUntilIdle() async {
    while let running {
      await running.value
    }
  }

  private func refreshUntilSettled() async {
    repeat {
      pending = false
      // The target is read when the refresh starts.
      let observation = await observe(settings.target)
      publish(StateEngine.status(for: observation))
    } while pending
    running = nil
  }

  private func publish(_ newStatus: NEOStatus) {
    Log.app.info(
      "Status \(String(describing: newStatus.state), privacy: .public) for \(newStatus.featureID ?? "-", privacy: .private), reason \(newStatus.reason.map { String(describing: $0) } ?? "-", privacy: .private)"
    )
    status = newStatus
    onStatus?(newStatus)
  }
}

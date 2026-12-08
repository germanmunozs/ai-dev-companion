import AIDevClient
import AppKit
import NEOCore

/// The live updater as the refresher sees it (spec 002 plan, principle VI): one small seam so app
/// tests drive the refresher without processes.
protocol LiveUpdating: Sendable {
  var updates: AsyncStream<LiveUpdate> { get }
  func setTarget(_ target: ObservationTarget) async
  func aiDevChanged() async
  func retryNow() async
  func stop() async
}

extension LiveUpdater: LiveUpdating {}

/// NEO's single refresh loop (spec 001 research R11, FR-015) plus the live stream (spec 002
/// research W6). Polls run at launch, every 30 s while not live, on wake, after the project or feature
/// changes, and on "Refresh Now". Requests during a poll set a pending flag that triggers exactly one
/// more poll when it ends, so two never overlap. A live observation is published at once; a poll that
/// started before it is discarded when it ends.
@MainActor
final class StatusRefresher {
  typealias Observe = @Sendable (ObservationTarget) async -> ObservationResult
  /// Gives the ai-dev path chosen by hand (nil: automatic search) to the client.
  typealias ApplyAIDevPath = @Sendable (String?) async -> Void

  private let settings: ObservationSettings
  private let observe: Observe
  private let live: (any LiveUpdating)?
  private let applyAIDevPath: ApplyAIDevPath
  let pollInterval: Duration
  private var running: Task<Void, Never>?
  private var pending = false
  private var timer: Task<Void, Never>?
  private var liveConsumer: Task<Void, Never>?
  private var wakeObserver: (any NSObjectProtocol)?
  /// Counts published live observations, so a poll knows whether one arrived while it ran.
  private var liveObservations = 0

  /// The last published status.
  private(set) var status: NEOStatus = .initial
  /// How NEO learns about changes now.
  private(set) var mode: UpdateMode = .off
  /// The ai-dev in use, as the live updater last reported it.
  private(set) var inUse: AIDevInUse?
  /// Called on the main actor with each published status.
  var onStatus: ((NEOStatus) -> Void)?

  init(
    settings: ObservationSettings, observe: @escaping Observe, live: (any LiveUpdating)? = nil,
    applyAIDevPath: @escaping ApplyAIDevPath = { _ in }, pollInterval: Duration = .seconds(30)
  ) {
    self.settings = settings
    self.observe = observe
    self.live = live
    self.applyAIDevPath = applyAIDevPath
    self.pollInterval = pollInterval
  }

  isolated deinit {
    stop()
  }

  /// Starts the live stream, the timer and the wake observer, and polls at once.
  func start() {
    guard timer == nil else { return }
    startLive()
    if let live {
      let target = settings.target
      Task { await live.setTarget(target) }
    }
    timer = Task { [weak self, pollInterval] in
      while !Task.isCancelled {
        try? await Task.sleep(for: pollInterval)
        guard !Task.isCancelled else { return }
        self?.timerTick()
      }
    }
    wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        Log.app.info("Refreshing after wake")
        self?.handleWake()
      }
    }
    requestRefresh()
  }

  /// Starts consuming the live updater's stream only.
  func startLive() {
    guard let live, liveConsumer == nil else { return }
    liveConsumer = Task { [weak self] in
      for await update in live.updates {
        guard !Task.isCancelled else { return }
        self?.apply(update)
      }
    }
  }

  func stop() {
    timer?.cancel()
    timer = nil
    liveConsumer?.cancel()
    liveConsumer = nil
    if let wakeObserver {
      NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
    }
    wakeObserver = nil
  }

  /// No polls while live (spec 002 FR-007); every other mode polls at the interval.
  func timerTick() {
    guard mode != .live else { return }
    requestRefresh()
  }

  /// After a wake: retry live updates at once and poll once.
  func handleWake() {
    if let live {
      Task { await live.retryNow() }
    }
    requestRefresh()
  }

  /// Runs a poll, or, while one runs, makes sure exactly one more runs after it.
  func requestRefresh() {
    guard running == nil else {
      pending = true
      return
    }
    running = Task { [weak self] in
      await self?.refreshUntilSettled()
    }
  }

  /// Saves the choice in NEO's preferences, restarts live updates for it and requests one poll.
  func updateTarget(projectPath: String, featureID: String) {
    settings.setProjectPath(projectPath)
    settings.setFeatureID(featureID)
    if let live {
      let target = settings.target
      Task { await live.setTarget(target) }
    }
    requestRefresh()
  }

  /// Spec 002 US3: saves the ai-dev chosen by hand (nil: automatic search), gives it to the client,
  /// restarts live updates with it, then polls once, in that order, so the poll uses the new ai-dev.
  func updateAIDevPath(_ path: String?) {
    settings.setManualAIDevPath(path)
    let live = self.live
    let apply = applyAIDevPath
    Task { [weak self] in
      await apply(path)
      await live?.aiDevChanged()
      self?.requestRefresh()
    }
  }

  /// Waits until no poll runs or is pending (for tests).
  func waitUntilIdle() async {
    while let running {
      await running.value
    }
  }

  private func apply(_ update: LiveUpdate) {
    switch update {
    case .observation(let observation):
      liveObservations += 1
      publish(StateEngine.status(for: observation))
    case .mode(let newMode):
      Log.app.info("Update mode \(String(describing: newMode), privacy: .private)")
      let leftLive = mode == .live && newMode != .live
      mode = newMode
      // FR-008: the face never rests on an unconfirmed live state; one read at once (single-flight),
      // then the timer polls every 30 s.
      if leftLive { requestRefresh() }
    case .inUse(let newInUse):
      inUse = newInUse
    }
  }

  private func refreshUntilSettled() async {
    repeat {
      pending = false
      // The target is read when the poll starts.
      let liveCount = liveObservations
      let observation = await observe(settings.target)
      if liveObservations == liveCount {
        publish(StateEngine.status(for: observation))
        // Only a published poll acts on live updates: a discarded one is older than the live state
        // (code review G9).
        retryLiveIfReportReturned(observation)
        restartLiveIfAIDevUnusable(observation)
      } else {
        Log.app.info("Poll discarded: a live observation arrived while it ran")
      }
    } while pending
    running = nil
  }

  /// FR-010: while live updates are off or stopped by `project_gone`, a poll that returns a valid
  /// report (the folder is back, ai-dev answers again) retries them once. A failed poll never does,
  /// and nor does any poll after a usage error: `workflow state` can accept an id `watch` rejects
  /// (`..`), so an id ai-dev rejects is not restarted every 30 s (owner's decision of 2026-12-07).
  private func retryLiveIfReportReturned(_ observation: ObservationResult) {
    guard let live, case .queried(_, .report) = observation else { return }
    switch mode {
    case .off, .notRetried(.projectGone):
      Log.app.info("A poll returned a report; retrying live updates")
      Task { await live.retryNow() }
    default:
      break
    }
  }

  /// While a live process runs, starts or restarts, a poll that finds the ai-dev in use unusable (not
  /// found, manual path unusable, version unreadable or too old) restarts live updates: the restart
  /// meets the same failure, stops the stale process, turns them off and publishes the ai-dev in use
  /// (M13, owner's decision of 2026-12-07). Not in `off`, so it never loops.
  private func restartLiveIfAIDevUnusable(_ observation: ObservationResult) {
    guard let live else { return }
    switch observation {
    case .aiDevNotFound, .manualAIDevUnusable, .versionUnreadable, .versionTooOld: break
    default: return
    }
    switch mode {
    case .live, .starting, .restarting:
      Log.app.info("A poll found the ai-dev unusable; restarting live updates")
      Task { await live.aiDevChanged() }
    default:
      break
    }
  }

  private func publish(_ newStatus: NEOStatus) {
    Log.app.info(
      "Status \(String(describing: newStatus.state), privacy: .public) for \(newStatus.featureID ?? "-", privacy: .private), reason \(newStatus.reason.map { String(describing: $0) } ?? "-", privacy: .private)"
    )
    status = newStatus
    onStatus?(newStatus)
  }
}

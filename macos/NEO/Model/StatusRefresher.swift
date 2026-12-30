import AIDevClient
import NEOCore
import Observation

/// NEO's single refresh loop (spec 001 research R11, FR-015) plus the live stream (spec 002
/// research W6). Polls run at launch, every 30 s while not live, on wake, after the project or feature
/// changes, and on "Refresh Now". Requests during a poll set a pending flag that triggers exactly one
/// more poll when it ends, so two never overlap. A live observation is published at once; a poll that
/// started before it is discarded when it ends. Results of a project that is no longer the current one,
/// live or polled, are ignored. The chosen feature is not part of the observation: choosing another one
/// re-runs the engine on what is known (spec 006 research P3).
///
/// Spec 003 research M1: what it knows is one observable `snapshot`; everything else is bookkeeping.
///
/// Spec 004 research E7 and E8: it owns time for the engine. It records the instant of a recorded
/// approval in the current project, passes the clock to every engine run, and keeps one wake at a time
/// for the end of an active moment (`changesAt`), which re-runs the engine on the last observation.
@MainActor
@Observable
final class StatusRefresher {
  typealias Observe = @Sendable (ObservationTarget) async -> ObservationResult
  /// Gives the ai-dev path chosen by hand (nil: automatic search) to the client.
  typealias ApplyAIDevPath = @Sendable (String?) async -> Void
  /// The current instant; `ContinuousClock.now` in production.
  typealias Now = @MainActor () -> ContinuousClock.Instant
  /// Sleeps until an instant, throwing when cancelled; `Task.sleep(until:clock: .continuous)` in
  /// production.
  typealias Sleep = @Sendable (ContinuousClock.Instant) async throws -> Void

  @ObservationIgnored private let settings: any ObservationPreferences
  @ObservationIgnored private let observe: Observe
  @ObservationIgnored private let live: (any LiveUpdating)?
  @ObservationIgnored private let applyAIDevPath: ApplyAIDevPath
  @ObservationIgnored private let events: (any SystemEventSource)?
  @ObservationIgnored let pollInterval: Duration
  @ObservationIgnored private var running: Task<Void, Never>?
  @ObservationIgnored private var pending = false
  /// Another feature was chosen and no poll has started since.
  @ObservationIgnored private var featureChanged = false
  @ObservationIgnored private var timer: Task<Void, Never>?
  @ObservationIgnored private var liveConsumer: Task<Void, Never>?
  @ObservationIgnored private var eventsConsumer: Task<Void, Never>?
  /// Counts published live observations, so a poll knows whether one arrived while it ran.
  @ObservationIgnored private var liveObservations = 0
  @ObservationIgnored private let now: Now
  @ObservationIgnored private let sleep: Sleep
  /// The last published observation, re-run by the moment wake and by a new chosen feature; nil after a
  /// change of project.
  @ObservationIgnored private var lastObservation: ObservationResult?
  /// The last recorded approval in the current project, whichever way NEO learned of it; cleared when the
  /// project changes.
  @ObservationIgnored private var approvals = ApprovalLog()
  /// The single wake for the end of an active moment (FR-011).
  @ObservationIgnored private var momentWake: Task<Void, Never>?

  /// The last published status, the update mode, the ai-dev in use and the target (research M1).
  private(set) var snapshot: ObservationSnapshot

  init(
    preferences: any ObservationPreferences, observe: @escaping Observe,
    live: (any LiveUpdating)? = nil, applyAIDevPath: @escaping ApplyAIDevPath = { _ in },
    events: (any SystemEventSource)? = nil, pollInterval: Duration = .seconds(30),
    now: @escaping Now = { .now },
    sleep: @escaping Sleep = { try await Task.sleep(until: $0, clock: .continuous) }
  ) {
    self.now = now
    self.sleep = sleep
    self.settings = preferences
    self.observe = observe
    self.live = live
    self.applyAIDevPath = applyAIDevPath
    self.events = events
    self.pollInterval = pollInterval
    self.snapshot = ObservationSnapshot(target: preferences.target)
  }

  isolated deinit {
    stop()
  }

  /// Starts the live stream, the timer and the wake events, and polls at once.
  func start() {
    guard timer == nil else { return }
    startLive()
    if let live {
      let project = settings.target.chosenProject
      Task { await live.setProject(project) }
    }
    timer = Task { [weak self, pollInterval] in
      while !Task.isCancelled {
        try? await Task.sleep(for: pollInterval)
        guard !Task.isCancelled else { return }
        self?.timerTick()
      }
    }
    if let events {
      let stream = events.events()
      eventsConsumer = Task { [weak self] in
        for await event in stream {
          guard !Task.isCancelled else { return }
          // Screen changes are the placement's business (NEOViewModel), not the refresher's.
          guard case .wake = event else { continue }
          Log.app.info("Refreshing after wake")
          self?.handleWake()
        }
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
    eventsConsumer?.cancel()
    eventsConsumer = nil
    momentWake?.cancel()
    momentWake = nil
  }

  /// No polls while live (spec 002 FR-007); every other mode polls at the interval.
  func timerTick() {
    guard snapshot.mode != .live else { return }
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

  /// Saves the choice in NEO's preferences and requests one poll. Another project restarts live updates
  /// and forgets what was known; another feature only re-runs the engine (spec 006 FR-003).
  func updateTarget(projectPath: String, featureID: String) {
    let previous = settings.target
    settings.setProjectPath(projectPath)
    settings.setFeatureID(featureID)
    let target = settings.target
    var next = snapshot
    next.target = target
    if target.chosenProject != previous.chosenProject {
      next.project = nil
      next.isObserved = false
    }
    snapshot = next
    if target.chosenProject != previous.chosenProject {
      approvals.reset()
      lastObservation = nil
      if let live {
        Task { await live.setProject(target.chosenProject) }
      }
    } else if target.chosenFeature != previous.chosenFeature {
      featureChanged = true
      if let lastObservation { evaluate(lastObservation) }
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

  /// An approval ai-dev recorded, from live updates or from a command NEO ran (spec 008 research H6): of any
  /// feature of the current project (spec 006 FR-004). The next observation publishes it (spec 004 research
  /// E8).
  func recordApproval(of feature: String, project: String) {
    guard project == settings.target.chosenProject else {
      Log.app.info("Recorded approval of another project ignored")
      return
    }
    approvals.record(feature, at: now())
  }

  /// One complete reading that starts after this call, also if one is running (spec 008 research H5).
  func readAgain() async {
    requestRefresh()
    await waitUntilIdle()
  }

  /// Waits until no poll runs or is pending.
  func waitUntilIdle() async {
    while let running {
      await running.value
    }
  }

  private func apply(_ update: LiveUpdate) {
    switch update {
    case .observation(let observation, let project):
      // Only the current project's: one yielded by the old process before a change can arrive after
      // it. It must not count either, or the new project's first poll would be discarded.
      guard project == settings.target.chosenProject else {
        Log.app.info("Live observation of another project ignored")
        return
      }
      liveObservations += 1
      evaluate(observation)
    case .recordedApproval(let feature, let project):
      recordApproval(of: feature, project: project)
    case .mode(let newMode):
      Log.app.info("Update mode \(String(describing: newMode), privacy: .private)")
      let leftLive = snapshot.mode == .live && newMode != .live
      snapshot.mode = newMode
      // FR-008: the face never rests on an unconfirmed live state; one read at once (single-flight),
      // then the timer polls every 30 s.
      if leftLive { requestRefresh() }
    case .inUse(let newInUse):
      snapshot.inUse = newInUse
    }
  }

  private func refreshUntilSettled() async {
    repeat {
      pending = false
      // The target is read when the poll starts.
      let liveCount = liveObservations
      let target = settings.target
      let isAfterFeatureChange = featureChanged
      featureChanged = false
      let observation = await observe(target)
      if target.chosenProject != settings.target.chosenProject {
        // The project changed while it ran; `updateTarget` requested the poll of the new one.
        Log.app.info("Poll discarded: the project changed while it ran")
      } else if liveObservations == liveCount {
        evaluate(observation)
        // Only a published poll acts on live updates: a discarded one is older than the live state
        // (code review G9).
        retryLiveIfProjectReturned(observation)
        restartLiveIfAIDevUnusable(observation)
        if isAfterFeatureChange { restartLiveIfUnread(observation) }
      } else {
        Log.app.info("Poll discarded: a live observation arrived while it ran")
      }
    } while pending
    running = nil
  }

  /// FR-010: while live updates are off or stopped by `project_gone`, a poll that returns the
  /// project (the folder is back, ai-dev answers again) retries them once. A failed poll never does,
  /// and nor does any poll after a usage error: that ai-dev is not restarted every 30 s (owner's
  /// decision of 2026-12-07).
  private func retryLiveIfProjectReturned(_ observation: ObservationResult) {
    guard let live, case .project = observation else { return }
    switch snapshot.mode {
    case .off, .notRetried(.projectGone):
      Log.app.info("A poll returned the project; retrying live updates")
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
    switch snapshot.mode {
    case .live, .starting, .restarting:
      Log.app.info("A poll found the ai-dev unusable; restarting live updates")
      Task { await live.aiDevChanged() }
    default:
      break
    }
  }

  /// The read after choosing another feature failed while live. Nothing polls again until the next event,
  /// so the failure would hide a project NEO knew: live updates restart, as every change of feature did
  /// before spec 006, and give the project or fail too.
  private func restartLiveIfUnread(_ observation: ObservationResult) {
    guard let live, snapshot.mode == .live else { return }
    switch observation {
    case .projectFailed, .projectUnreadable:
      Log.app.info("The read after a change of feature failed; restarting live updates")
      Task { await live.setProject(settings.target.chosenProject) }
    default:
      break
    }
  }

  /// Runs the engine on `observation` with the chosen feature, the clock and the approval, publishes
  /// the status with the project, and reschedules the moment wake.
  private func evaluate(_ observation: ObservationResult) {
    lastObservation = observation
    let status = StateEngine.status(for: engineInputs(for: observation))
    var project: ProjectSnapshot?
    if case .project(let read) = observation { project = read }
    publish(status, project)
    scheduleMomentWake(at: status.changesAt)
  }

  /// The engine's inputs for `observation`. `agentRun` is always `.none`: the app launches no agent
  /// until ANP-24 (spec 004 FR-008). Internal for tests.
  func engineInputs(for observation: ObservationResult) -> EngineInputs {
    EngineInputs(
      observation: observation, chosenFeature: settings.target.chosenFeature,
      approval: approvals.last,
      agentRun: .none, now: now())
  }

  /// One wake at a time: cancels the previous one, and sleeps until `instant` if there is one.
  private func scheduleMomentWake(at instant: ContinuousClock.Instant?) {
    momentWake?.cancel()
    momentWake = nil
    guard let instant else { return }
    let sleep = self.sleep
    momentWake = Task { [weak self] in
      do {
        try await sleep(instant)
      } catch {
        return
      }
      guard !Task.isCancelled else { return }
      self?.momentEnded()
    }
  }

  private func momentEnded() {
    momentWake = nil
    guard let lastObservation else { return }
    Log.app.info("A moment ended; re-running the engine")
    evaluate(lastObservation)
  }

  private func publish(_ newStatus: NEOStatus, _ project: ProjectSnapshot?) {
    Log.app.info(
      "Status \(String(describing: newStatus.state), privacy: .public) for \(newStatus.featureID ?? "-", privacy: .private), reason \(newStatus.reason.map { String(describing: $0) } ?? "-", privacy: .private)"
    )
    // One assignment, so each publish is one change, an equal status included (research M14).
    var next = snapshot
    next.status = newStatus
    next.project = project
    next.isObserved = true
    next.publishCount += 1
    snapshot = next
  }
}

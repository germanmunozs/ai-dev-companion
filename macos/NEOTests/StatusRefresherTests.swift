import AIDevClient
import Foundation
import NEOCore
import Testing

@testable import NEO

/// FR-015 and research R11: one refresh at a time, coalesced requests, the target read when a refresh
/// starts, `updateTarget` writes the settings and requests one refresh.
///
/// The time limit turns a test that waits forever into a failure, instead of a CI job that hangs until
/// its own timeout.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct StatusRefresherTests {
  /// An observing function that suspends each call until the test releases it.
  private actor GatedObserver {
    private(set) var targets: [ObservationTarget] = []
    private(set) var running = 0
    private(set) var maxRunning = 0
    private var gates: [CheckedContinuation<Void, Never>] = []
    var result: ObservationResult = .nothingChosen

    func observe(_ target: ObservationTarget) async -> ObservationResult {
      targets.append(target)
      running += 1
      maxRunning = max(maxRunning, running)
      await withCheckedContinuation { gates.append($0) }
      running -= 1
      return result
    }

    var waiting: Int { gates.count }

    func releaseOne() {
      if !gates.isEmpty { gates.removeFirst().resume() }
    }

    func releaseAll() {
      while !gates.isEmpty { gates.removeFirst().resume() }
    }

    func setResult(_ observation: ObservationResult) { result = observation }
  }

  /// In-memory preferences (spec 003 research M7).
  private func makeSettings() -> FakePreferences {
    FakePreferences()
  }

  /// Waits until the observer has `count` calls suspended.
  private func waitForWaiting(_ observer: GatedObserver, _ count: Int) async {
    for _ in 0..<1000 {
      if await observer.waiting == count { return }
      try? await Task.sleep(for: .milliseconds(2))
    }
    Issue.record("observer never reached \(count) waiting calls")
  }

  @MainActor private final class Flag {
    var isSet = false
  }

  /// Releases suspended calls until no poll runs or is pending, for up to about 2 s. With a timer
  /// running, a tick can queue one more poll at any moment, so a fixed number of `releaseOne()` calls
  /// followed by `waitUntilIdle()` could wait forever on a poll nobody releases.
  private func releaseUntilIdle(_ observer: GatedObserver, _ refresher: StatusRefresher) async {
    let idle = Flag()
    let waiter = Task {
      await refresher.waitUntilIdle()
      idle.isSet = true
    }
    for _ in 0..<1000 {
      await observer.releaseAll()
      if idle.isSet { return }
      try? await Task.sleep(for: .milliseconds(2))
    }
    waiter.cancel()
    Issue.record("the refresher never became idle")
  }

  @Test("requests during a refresh produce exactly one more, never two at once")
  func coalesced() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let refresher = StatusRefresher(preferences: settings) { await observer.observe($0) }

    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    refresher.requestRefresh()
    refresher.requestRefresh()
    refresher.requestRefresh()
    await observer.releaseOne()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()

    #expect(await observer.targets.count == 2)
    #expect(await observer.maxRunning == 1)
  }

  @Test("each refresh reads the target when it starts and publishes the engine's status")
  func readsTargetAtStart() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(
      .queried(
        featureID: "f",
        .report(WorkflowStateReport(featureID: "f", outcome: .stateReported(.implemented)))))
    let refresher = StatusRefresher(preferences: settings) { await observer.observe($0) }
    let recorder = SnapshotRecorder(refresher)

    settings.setProjectPath("/one")
    settings.setFeatureID("f")
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    settings.setProjectPath("/two")
    refresher.requestRefresh()
    await observer.releaseOne()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()

    #expect(
      await observer.targets == [
        ObservationTarget(projectPath: "/one", featureID: "f"),
        ObservationTarget(projectPath: "/two", featureID: "f"),
      ])
    let expected = NEOStatus(state: .awaitingReview, featureID: "f", workflowState: "implemented")
    #expect(await eventually { recorder.published == [expected, expected] })
    #expect(refresher.snapshot.status == expected)
  }

  @Test("updateTarget writes both values exactly and requests exactly one refresh")
  func updateTarget() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let refresher = StatusRefresher(preferences: settings) { await observer.observe($0) }

    refresher.updateTarget(projectPath: "/p q", featureID: " id\n")
    #expect(settings.target == ObservationTarget(projectPath: "/p q", featureID: " id\n"))
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(await observer.targets == [ObservationTarget(projectPath: "/p q", featureID: " id\n")])
  }

  @Test("nothing runs when no request is made")
  func nothingWithoutRequest() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let refresher = StatusRefresher(preferences: settings) { await observer.observe($0) }
    try? await Task.sleep(for: .milliseconds(50))
    #expect(await observer.targets.isEmpty)
    #expect(refresher.snapshot.status == .initial)
  }

  // MARK: Live rules (spec 002, research W6)

  /// A live updater double: the test sends updates and reads the calls it received.
  private final class FakeLive: LiveUpdating, @unchecked Sendable {
    let updates: AsyncStream<LiveUpdate>
    private let continuation: AsyncStream<LiveUpdate>.Continuation
    private let lock = NSLock()
    private var recorded: [String] = []
    private var targets: [ObservationTarget] = []

    init() {
      (updates, continuation) = AsyncStream<LiveUpdate>.makeStream()
    }

    func send(_ update: LiveUpdate) { continuation.yield(update) }

    var calls: [String] { lock.withLock { recorded } }
    var setTargets: [ObservationTarget] { lock.withLock { targets } }

    func setTarget(_ target: ObservationTarget) async {
      lock.withLock {
        recorded.append("setTarget")
        targets.append(target)
      }
    }
    func aiDevChanged() async { lock.withLock { recorded.append("aiDevChanged") } }
    func note(_ call: String) { lock.withLock { recorded.append(call) } }
    func retryNow() async { lock.withLock { recorded.append("retryNow") } }
    func stop() async { lock.withLock { recorded.append("stop") } }
  }

  private static let liveReport = ObservationResult.queried(
    featureID: "f",
    .report(WorkflowStateReport(featureID: "f", outcome: .stateReported(.implemented))))
  private static let liveStatus = NEOStatus(
    state: .awaitingReview, featureID: "f", workflowState: "implemented")

  /// Waits up to 2 s for `condition`.
  private func eventually(_ condition: () async -> Bool) async -> Bool {
    for _ in 0..<1000 {
      if await condition() { return true }
      try? await Task.sleep(for: .milliseconds(2))
    }
    return await condition()
  }

  private func makeRefresher(
    _ settings: FakePreferences, _ observer: GatedObserver, _ live: FakeLive,
    pollInterval: Duration = .seconds(30)
  ) -> StatusRefresher {
    StatusRefresher(
      preferences: settings, observe: { await observer.observe($0) }, live: live,
      pollInterval: pollInterval)
  }

  @Test("a live observation is published at once, with the mode and the ai-dev in use")
  func livePublished() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    let recorder = SnapshotRecorder(refresher)
    refresher.startLive()
    let inUse = AIDevInUse(path: "/bin/ai-dev", version: "v0.5.2", source: .automatic, usable: true)
    live.send(.inUse(inUse))
    live.send(.mode(.live))
    live.send(.observation(Self.liveReport))
    #expect(await eventually { refresher.snapshot.status == Self.liveStatus })
    #expect(await eventually { recorder.published == [Self.liveStatus] })
    #expect(refresher.snapshot.mode == .live)
    #expect(refresher.snapshot.inUse == inUse)
    #expect(await observer.targets.isEmpty)
    refresher.stop()
  }

  @Test("while live, timer ticks run no observe; otherwise they do")
  func noPollWhileLive() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live, pollInterval: .milliseconds(50))
    refresher.start()
    // The first refresh at start.
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    // A tick polls while not live.
    await waitForWaiting(observer, 1)
    #expect(await observer.targets.count >= 2)
    // Go live before releasing that poll. A tick that lands while it is suspended queues one more poll
    // (coalescing), so release every poll until the refresher is idle; once live, ticks queue none.
    live.send(.mode(.live))
    #expect(await eventually { refresher.snapshot.mode == .live })
    await releaseUntilIdle(observer, refresher)
    let before = await observer.targets.count
    try? await Task.sleep(for: .milliseconds(400))
    #expect(await observer.targets.count == before)
    #expect(await observer.waiting == 0)
    refresher.stop()
  }

  @Test("Refresh Now, a target change and a wake each run exactly one observe, never two at once")
  func oneObserveEach() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.startLive()
    live.send(.mode(.live))
    #expect(await eventually { refresher.snapshot.mode == .live })

    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(await observer.targets.count == 1)

    refresher.updateTarget(projectPath: "/p", featureID: "f")
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(await observer.targets.count == 2)

    refresher.handleWake()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(await observer.targets.count == 3)
    #expect(await observer.maxRunning == 1)
    refresher.stop()
  }

  @Test("a poll that started before the latest live observation is discarded")
  func stalePollDiscarded() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(
      .queried(
        featureID: "f",
        .report(WorkflowStateReport(featureID: "f", outcome: .stateReported(.draft)))))
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    let recorder = SnapshotRecorder(refresher)
    refresher.startLive()

    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    live.send(.observation(Self.liveReport))
    #expect(await eventually { refresher.snapshot.status == Self.liveStatus })
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(refresher.snapshot.status == Self.liveStatus)
    #expect(await eventually { recorder.published == [Self.liveStatus] })

    // A poll that starts after the live observation is published normally.
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(
      refresher.snapshot.status == NEOStatus(state: .idle, featureID: "f", workflowState: "draft"))
    refresher.stop()
  }

  @Test("a target change calls setTarget with the new target")
  func targetChangeSetsLive() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.updateTarget(projectPath: "/p", featureID: "f")
    #expect(
      await eventually {
        live.setTargets.last == ObservationTarget(projectPath: "/p", featureID: "f")
      })
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    refresher.stop()
  }

  @Test("a wake calls retryNow and polls once")
  func wake() async {
    // Spec 003 research M4: the wake arrives as a `.wake` event from the system event source.
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let events = FakeSystemEvents()
    let refresher = StatusRefresher(
      preferences: settings, observe: { await observer.observe($0) }, live: live, events: events)
    refresher.start()
    // The poll at start.
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(events.streamCount == 1)
    let before = await observer.targets.count
    #expect(!live.calls.contains("retryNow"))

    events.send(.screensChanged)
    events.send(.wake)
    #expect(await eventually { live.calls.contains("retryNow") })
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    try? await Task.sleep(for: .milliseconds(50))
    #expect(await observer.targets.count == before + 1)
    #expect(live.calls.filter { $0 == "retryNow" }.count == 1)
    refresher.stop()
  }

  @Test("the snapshot carries the target, updated by updateTarget")
  func snapshotTarget() async {
    let settings = FakePreferences(projectPath: "/one", featureID: "f")
    let observer = GatedObserver()
    let refresher = StatusRefresher(preferences: settings) { await observer.observe($0) }
    #expect(refresher.snapshot.target == ObservationTarget(projectPath: "/one", featureID: "f"))
    #expect(refresher.snapshot.status == .initial)
    #expect(refresher.snapshot.mode == .off)
    #expect(refresher.snapshot.inUse == nil)
    #expect(refresher.snapshot.publishCount == 0)

    refresher.updateTarget(projectPath: "/two", featureID: " g\n")
    #expect(refresher.snapshot.target == ObservationTarget(projectPath: "/two", featureID: " g\n"))
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(refresher.snapshot.publishCount == 1)
  }

  // MARK: Polling rules (US2, research W6, FR-008–FR-010)

  @Test(
    "outside live, timer ticks poll at the interval",
    arguments: [
      UpdateMode.restarting(attempt: 1), .unavailable(detail: "d", remedy: nil), .unsupported,
      .notRetried(.projectGone), .off,
    ])
  func ticksOutsideLive(mode: UpdateMode) async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live, pollInterval: .milliseconds(50))
    refresher.start()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    live.send(.mode(mode))
    #expect(await eventually { refresher.snapshot.mode == mode })
    // Two more ticks poll.
    for _ in 0..<2 {
      await waitForWaiting(observer, 1)
      await observer.releaseOne()
    }
    #expect(await observer.targets.count >= 3)
    #expect(await observer.maxRunning == 1)
    refresher.stop()
    await observer.releaseOne()
  }

  @Test("switching back to live stops the ticks")
  func liveStopsTicks() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live, pollInterval: .milliseconds(50))
    refresher.start()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await waitForWaiting(observer, 1)
    live.send(.mode(.live))
    #expect(await eventually { refresher.snapshot.mode == .live })
    await releaseUntilIdle(observer, refresher)
    let before = await observer.targets.count
    try? await Task.sleep(for: .milliseconds(400))
    #expect(await observer.targets.count == before)
    refresher.stop()
  }

  @Test("a live failure alone does not change the published status")
  func failureKeepsStatus() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    let recorder = SnapshotRecorder(refresher)
    refresher.startLive()
    live.send(.mode(.live))
    live.send(.observation(Self.liveReport))
    #expect(await eventually { refresher.snapshot.status == Self.liveStatus })
    live.send(.mode(.restarting(attempt: 1)))
    #expect(await eventually { refresher.snapshot.mode == .restarting(attempt: 1) })
    // The read that leaving live starts is still running: the status is unchanged.
    await waitForWaiting(observer, 1)
    #expect(refresher.snapshot.status == Self.liveStatus)
    #expect(await eventually { recorder.published == [Self.liveStatus] })
    // Unknown comes only from the poll's result.
    await observer.setResult(.aiDevNotFound)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(refresher.snapshot.status.state == .unknown)
    refresher.stop()
  }

  @Test(
    "leaving live runs exactly one observe at once",
    arguments: [
      UpdateMode.restarting(attempt: 1), .unavailable(detail: nil, remedy: nil),
      .notRetried(.rejected), .off, .unsupported, .starting,
    ])
  func leavingLiveReadsOnce(mode: UpdateMode) async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.startLive()
    live.send(.mode(.live))
    #expect(await eventually { refresher.snapshot.mode == .live })
    try? await Task.sleep(for: .milliseconds(50))
    #expect(await observer.targets.isEmpty)
    live.send(.mode(mode))
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    try? await Task.sleep(for: .milliseconds(100))
    #expect(await observer.targets.count == 1)
    refresher.stop()
  }

  @Test("leaving live while a poll runs adds one more poll, never two at once")
  func leavingLiveDuringPoll() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.startLive()
    live.send(.mode(.live))
    #expect(await eventually { refresher.snapshot.mode == .live })
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    live.send(.mode(.restarting(attempt: 1)))
    #expect(await eventually { refresher.snapshot.mode == .restarting(attempt: 1) })
    await observer.releaseOne()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(await observer.targets.count == 2)
    #expect(await observer.maxRunning == 1)
    refresher.stop()
  }

  @Test(
    "in off and notRetried(projectGone), a poll with a valid report calls retryNow once",
    arguments: [UpdateMode.off, .notRetried(.projectGone)])
  func reportRetries(mode: UpdateMode) async {
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(Self.liveReport)
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.startLive()
    live.send(.mode(mode))
    #expect(await eventually { refresher.snapshot.mode == mode })
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(await eventually { live.calls.contains("retryNow") })
    try? await Task.sleep(for: .milliseconds(50))
    #expect(live.calls.filter { $0 == "retryNow" }.count == 1)
    refresher.stop()
  }

  @Test(
    "a poll that fails never calls retryNow",
    arguments: [
      ObservationResult.queried(featureID: "..", .failed(exitCode: 2)),
      .queried(featureID: "f", .unreadableOutput), .queried(featureID: "f", .timedOut),
      .queried(featureID: "f", .launchFailed), .projectFolderMissing, .aiDevNotFound,
      .versionUnreadable, .nothingChosen,
    ])
  func failureDoesNotRetry(result: ObservationResult) async {
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(result)
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.startLive()
    live.send(.mode(.notRetried(.rejected)))
    #expect(await eventually { refresher.snapshot.mode == .notRetried(.rejected) })
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    try? await Task.sleep(for: .milliseconds(100))
    #expect(!live.calls.contains("retryNow"))
    refresher.stop()
  }

  @Test("in restarting, a poll with a valid report does not call retryNow")
  func reportWhileRestarting() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(Self.liveReport)
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.startLive()
    live.send(.mode(.restarting(attempt: 2)))
    #expect(await eventually { refresher.snapshot.mode == .restarting(attempt: 2) })
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    try? await Task.sleep(for: .milliseconds(100))
    #expect(!live.calls.contains("retryNow"))
    refresher.stop()
  }

  @Test("in notRetried(rejected), even a poll with a valid report never calls retryNow")
  func rejectedNotRetriedByPoll() async {
    // ai-dev v0.5.2: `workflow state -- ..` is a valid feature_unknown, `watch --feature ..` a usage
    // error (M12, owner's decision of 2026-12-07).
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(
      .queried(
        featureID: "..", .report(WorkflowStateReport(featureID: "..", outcome: .featureUnknown))))
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.startLive()
    live.send(.mode(.notRetried(.rejected)))
    #expect(await eventually { refresher.snapshot.mode == .notRetried(.rejected) })
    for _ in 0..<3 {
      refresher.requestRefresh()
      await waitForWaiting(observer, 1)
      await observer.releaseOne()
      await refresher.waitUntilIdle()
    }
    try? await Task.sleep(for: .milliseconds(100))
    #expect(!live.calls.contains("retryNow"))
    #expect(refresher.snapshot.status.state == .unknown)
    refresher.stop()
  }

  // MARK: A poll finds the ai-dev unusable while live (M13, owner's decision of 2026-12-07)

  nonisolated private static let unusableAIDev: [ObservationResult] = [
    .aiDevNotFound, .manualAIDevUnusable(path: "/opt/tools/ai-dev"), .versionUnreadable,
    .versionTooOld(found: "v0.3.0"),
  ]

  private func pollOnce(
    result: ObservationResult, mode: UpdateMode
  ) async -> (FakeLive, StatusRefresher) {
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(result)
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.startLive()
    live.send(.mode(mode))
    #expect(await eventually { refresher.snapshot.mode == mode })
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    return (live, refresher)
  }

  @Test(
    "a poll that finds the ai-dev unusable restarts live updates that are live, starting or restarting",
    arguments: unusableAIDev,
    [UpdateMode.live, .starting, .restarting(attempt: 2)])
  func unusableAIDevRestartsLive(result: ObservationResult, mode: UpdateMode) async {
    let (live, refresher) = await pollOnce(result: result, mode: mode)
    #expect(await eventually { live.calls.contains("aiDevChanged") })
    try? await Task.sleep(for: .milliseconds(50))
    #expect(live.calls.filter { $0 == "aiDevChanged" }.count == 1)
    #expect(!live.calls.contains("retryNow"))
    refresher.stop()
  }

  @Test(
    "in every other mode, or for any other poll result, live updates are not restarted",
    arguments: [
      (ObservationResult.aiDevNotFound, UpdateMode.off),
      (.manualAIDevUnusable(path: "/opt/tools/ai-dev"), .off),
      (.versionTooOld(found: "v0.3.0"), .unsupported),
      (.aiDevNotFound, .unavailable(detail: nil, remedy: nil)),
      (.aiDevNotFound, .notRetried(.projectGone)),
      (.manualAIDevUnusable(path: "/opt/tools/ai-dev"), .notRetried(.rejected)),
      (.projectFolderMissing, .live), (.nothingChosen, .live),
      (.queried(featureID: "f", .failed(exitCode: 2)), .live),
      (.queried(featureID: "f", .timedOut), .restarting(attempt: 1)),
      (
        .queried(
          featureID: "f",
          .report(WorkflowStateReport(featureID: "f", outcome: .stateReported(.implemented)))),
        .live
      ),
    ])
  func otherPollsDoNotRestart(result: ObservationResult, mode: UpdateMode) async {
    let (live, refresher) = await pollOnce(result: result, mode: mode)
    try? await Task.sleep(for: .milliseconds(100))
    #expect(!live.calls.contains("aiDevChanged"))
    refresher.stop()
  }

  @Test(
    "a poll discarded because a live observation arrived neither restarts nor retries (G9 finding 6)"
  )
  func discardedPollDoesNothing() async {
    for (result, mode) in [
      (ObservationResult.aiDevNotFound, UpdateMode.live),
      (Self.liveReport, UpdateMode.notRetried(.projectGone)),
    ] {
      let settings = makeSettings()
      let observer = GatedObserver()
      await observer.setResult(result)
      let live = FakeLive()
      let refresher = makeRefresher(settings, observer, live)
      refresher.startLive()
      live.send(.mode(mode))
      #expect(await eventually { refresher.snapshot.mode == mode })
      refresher.requestRefresh()
      await waitForWaiting(observer, 1)
      live.send(.observation(Self.liveReport))
      #expect(await eventually { refresher.snapshot.status == Self.liveStatus })
      await observer.releaseOne()
      await refresher.waitUntilIdle()
      try? await Task.sleep(for: .milliseconds(100))
      #expect(!live.calls.contains("aiDevChanged"), "\(result)")
      #expect(!live.calls.contains("retryNow"), "\(result)")
      refresher.stop()
    }
  }

  // MARK: Manual ai-dev path (spec 002 US3, T049)

  @Test("a new ai-dev path is saved, applied, then live updates restart, then one poll")
  func manualPathChanged() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = StatusRefresher(
      preferences: settings, observe: { await observer.observe($0) }, live: live,
      applyAIDevPath: { live.note("apply \($0 ?? "automatic")") })
    refresher.updateAIDevPath("/opt/tools/ai-dev")
    #expect(settings.manualAIDevPath == "/opt/tools/ai-dev")
    await waitForWaiting(observer, 1)
    #expect(live.calls == ["apply /opt/tools/ai-dev", "aiDevChanged"])
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    refresher.updateAIDevPath(nil)
    #expect(settings.manualAIDevPath == nil)
    await waitForWaiting(observer, 1)
    #expect(
      live.calls == ["apply /opt/tools/ai-dev", "aiDevChanged", "apply automatic", "aiDevChanged"])
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(await observer.targets.count == 2)
  }
}

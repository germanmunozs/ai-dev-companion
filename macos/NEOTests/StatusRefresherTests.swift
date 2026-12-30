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

  /// In-memory preferences (spec 003 research M7), with project "/p" and feature "f" chosen.
  private func makeSettings() -> FakePreferences {
    FakePreferences(projectPath: "/p", featureID: "f")
  }

  private nonisolated static let healthy = EnvironmentReport(
    ready: true, checks: [.init(id: "git-tool", name: "Git", failed: false)])

  /// A read project with these features. Unless `suggests`, their next step is one that never
  /// suggests, so a test sees only the state it is about.
  private nonisolated static func project(
    _ features: [(String, WorkflowState)], suggests: Bool = false,
    environment: EnvironmentReport = healthy
  ) -> ObservationResult {
    let snapshot = ProjectSnapshot(
      features: features.map { id, state in
        ProjectFeature(
          id: id, state: .stateReported(state),
          next: NextStepReport(
            featureID: id,
            outcome: suggests ? .stepRecommended(state: state, activity: "tasks") : .featureUnknown)
        )
      },
      setup: SetupReport(
        outcome: .notConfigured, source: .builtIn, agents: [], roles: [], warnings: [], reasons: []),
      environment: environment)
    return .project(snapshot!)
  }

  private nonisolated static func project(_ id: String, _ state: WorkflowState) -> ObservationResult
  {
    project([(id, state)])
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

  @Test("each refresh reads the target when it starts; only the current project's is published")
  func readsTargetAtStart() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(
      Self.project("f", .implemented))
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
    // The poll of "/one" ended after the target changed.
    #expect(await eventually { recorder.published == [expected] })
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
    private var projects: [String?] = []

    init() {
      (updates, continuation) = AsyncStream<LiveUpdate>.makeStream()
    }

    func send(_ update: LiveUpdate) { continuation.yield(update) }

    var calls: [String] { lock.withLock { recorded } }
    var setProjects: [String?] { lock.withLock { projects } }

    func setProject(_ path: String?) async {
      lock.withLock {
        recorded.append("setProject")
        projects.append(path)
      }
    }
    func aiDevChanged() async { lock.withLock { recorded.append("aiDevChanged") } }
    func note(_ call: String) { lock.withLock { recorded.append(call) } }
    func retryNow() async { lock.withLock { recorded.append("retryNow") } }
    func stop() async { lock.withLock { recorded.append("stop") } }
  }

  private static let liveReport = Self.project("f", .implemented)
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
    live.send(.observation(Self.liveReport, project: "/p"))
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
      Self.project("f", .draft))
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    let recorder = SnapshotRecorder(refresher)
    refresher.startLive()

    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    live.send(.observation(Self.liveReport, project: "/p"))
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

  @Test("only a change of project restarts live updates, with the new path")
  func projectChangeSetsLive() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.updateTarget(projectPath: "/p", featureID: "g")
    refresher.updateTarget(projectPath: "/q r", featureID: "g")
    refresher.updateTarget(projectPath: "/q r", featureID: "h")
    #expect(await eventually { !live.setProjects.isEmpty })
    await releaseUntilIdle(observer, refresher)
    #expect(live.setProjects == ["/q r"])
    #expect(live.calls == ["setProject"])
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
    live.send(.observation(Self.liveReport, project: "/p"))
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
    "in off and notRetried(projectGone), a poll that returns the project calls retryNow once",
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
      ObservationResult.projectFailed(.exit2), .projectFailed(.unreadable),
      .projectFailed(.timedOut), .projectFailed(.launchFailed),
      .projectUnreadable(detail: "d"), .projectFolderMissing,
      .aiDevNotFound,
      .versionUnreadable, .nothingChosen,
    ])
  func failureDoesNotRetry(result: ObservationResult) async {
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(result)
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.startLive()
    live.send(.mode(.notRetried(.projectGone)))
    #expect(await eventually { refresher.snapshot.mode == .notRetried(.projectGone) })
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    try? await Task.sleep(for: .milliseconds(100))
    #expect(!live.calls.contains("retryNow"))
    refresher.stop()
  }

  @Test(
    "while live, a failed read after choosing a feature restarts live updates, so it does not stay",
    arguments: [
      ObservationResult.projectFailed(.timedOut), .projectFailed(.exit2),
      .projectFailed(.unreadable), .projectFailed(.launchFailed), .projectUnreadable(detail: "d"),
    ])
  func failedReadAfterFeatureChange(result: ObservationResult) async {
    let rig = makeMomentRig()
    rig.live.send(.mode(.live))
    #expect(await eventually { rig.refresher.snapshot.mode == .live })
    let known = Self.project([("f", .planned), ("g", .planned)], suggests: true)
    await send(rig, .observation(known, project: "/p"))
    await rig.observer.setResult(result)
    rig.refresher.updateTarget(projectPath: "/p", featureID: "g")
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    #expect(rig.refresher.snapshot.status.state == .unknown)
    #expect(await eventually { rig.live.calls == ["setProject"] })
    await send(rig, .observation(known, project: "/p"))
    #expect(rig.refresher.snapshot.status.state == .suggesting)
    #expect(rig.refresher.snapshot.status.featureID == "g")

    // Any other failed read, or one while not live, leaves them alone (spec 002).
    rig.refresher.requestRefresh()
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    rig.live.send(.mode(.starting))
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    rig.refresher.updateTarget(projectPath: "/p", featureID: "f")
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    try? await Task.sleep(for: .milliseconds(50))
    #expect(rig.live.calls == ["setProject"])
    rig.refresher.stop()
  }

  @Test("in restarting, a poll that returns the project does not call retryNow")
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

  @Test("in notRetried(rejected), even a poll that returns the project never calls retryNow")
  func rejectedNotRetriedByPoll() async {
    // Owner's decision of 2026-12-07: an ai-dev that answers a usage error is not restarted every 30 s.
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(
      Self.liveReport)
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
    #expect(refresher.snapshot.status == Self.liveStatus)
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
      (.projectFailed(.exit2), .live), (.projectUnreadable(detail: nil), .live),
      (.projectFailed(.timedOut), .restarting(attempt: 1)),
      (
        Self.project("f", .implemented),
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
      live.send(.observation(Self.liveReport, project: "/p"))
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

  // MARK: spec 004: Sugerente from a poll and from a live update

  private static let plannedWithNext = project([("f", .planned)], suggests: true)
  private static let suggestingStatus = NEOStatus(
    state: .suggesting, featureID: "f", workflowState: "planned",
    detail: .suggesting(activity: "tasks"))

  @Test("a poll with step_recommended in planned publishes Sugerente with the activity")
  func pollSuggesting() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    await observer.setResult(Self.plannedWithNext)
    let refresher = StatusRefresher(preferences: settings) { await observer.observe($0) }
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(refresher.snapshot.status == Self.suggestingStatus)
  }

  @Test("a live update with step_recommended in planned publishes Sugerente with the activity")
  func liveSuggesting() async {
    let settings = makeSettings()
    let observer = GatedObserver()
    let live = FakeLive()
    let refresher = makeRefresher(settings, observer, live)
    refresher.startLive()
    live.send(.mode(.live))
    live.send(.observation(Self.plannedWithNext, project: "/p"))
    #expect(await eventually { refresher.snapshot.status == Self.suggestingStatus })
    refresher.stop()
  }

  // MARK: spec 004 US3: Indispuesta from a poll

  /// `fixtures/`; this file is `macos/NEOTests/StatusRefresherTests.swift`.
  private static let fixtures = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "fixtures")

  private static func doctor(_ path: String) -> EnvironmentReport? {
    let output = (try? Data(contentsOf: fixtures.appending(path: "\(path)/stdout"))) ?? Data()
    guard
      case .report(let report) = EnvironmentReport.interpret(exitCode: 1, standardOutput: output)
    else { return nil }
    return report
  }

  private func poll(_ observation: ObservationResult) async -> NEOStatus {
    let observer = GatedObserver()
    await observer.setResult(observation)
    let refresher = StatusRefresher(preferences: makeSettings()) { await observer.observe($0) }
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    return refresher.snapshot.status
  }

  @Test("a poll with only codex-integration failing never publishes Indispuesta (SC-004)")
  func codexOnlyPoll() async throws {
    let environment = try #require(Self.doctor("ai-dev/v0.7.0/doctor/codex-integration-only"))
    let status = await poll(Self.project([("f", .approved)], environment: environment))
    #expect(status == NEOStatus(state: .idle, featureID: "f", workflowState: "approved"))
  }

  @Test("a poll with both integrations failing publishes Indispuesta naming the first")
  func bothIntegrationsPoll() async throws {
    let environment = try #require(
      Self.doctor("fake-ai-dev/synthetic/doctor/both-integrations-fail"))
    let first = try #require(environment.firstCountingFailure)
    let status = await poll(Self.project([("f", .approved)], environment: environment))
    #expect(status == NEOStatus(state: .unwell, detail: .unwell(checkName: first.name)))
  }

  // MARK: spec 004 US4: Celebración and the single moment wake

  /// A clock the test moves by hand.
  @MainActor private final class TestClock {
    var now: ContinuousClock.Instant
    init(_ now: ContinuousClock.Instant) { self.now = now }
  }

  /// A sleeper that never waits: it records each requested instant and suspends until the test fires
  /// it or its task is cancelled.
  private actor FakeSleeper {
    private(set) var requested: [ContinuousClock.Instant] = []
    private var waiters: [Int: Waiter] = [:]
    private var nextID = 0

    var waiting: Int { waiters.count }

    func sleep(until instant: ContinuousClock.Instant) async throws {
      requested.append(instant)
      let id = nextID
      nextID += 1
      try await withTaskCancellationHandler {
        try await withCheckedThrowingContinuation { (continuation: Waiter) in
          store(id, continuation)
        }
      } onCancel: {
        Task { await self.cancel(id) }
      }
    }

    private typealias Waiter = CheckedContinuation<Void, any Error>

    private func store(_ id: Int, _ continuation: Waiter) {
      if Task.isCancelled {
        continuation.resume(throwing: CancellationError())
      } else {
        waiters[id] = continuation
      }
    }

    private func cancel(_ id: Int) {
      waiters.removeValue(forKey: id)?.resume(throwing: CancellationError())
    }

    func fireAll() {
      let all = waiters
      waiters = [:]
      for continuation in all.values { continuation.resume() }
    }
  }

  /// A live state of the moment rig's feature "f", in its project "/p".
  private static func liveState(_ state: WorkflowState) -> LiveUpdate {
    .observation(project("f", state), project: "/p")
  }

  private struct MomentRig {
    let settings: FakePreferences
    let observer: GatedObserver
    let live: FakeLive
    let clock: TestClock
    let sleeper: FakeSleeper
    let refresher: StatusRefresher
  }

  private func makeMomentRig() -> MomentRig {
    let settings = FakePreferences(projectPath: "/p", featureID: "f")
    let observer = GatedObserver()
    let live = FakeLive()
    let clock = TestClock(.now)
    let sleeper = FakeSleeper()
    let refresher = StatusRefresher(
      preferences: settings, observe: { await observer.observe($0) }, live: live,
      now: { clock.now }, sleep: { try await sleeper.sleep(until: $0) })
    refresher.startLive()
    return MomentRig(
      settings: settings, observer: observer, live: live, clock: clock, sleeper: sleeper,
      refresher: refresher)
  }

  /// Sends a recorded approval of `feature` and the observation of the same event, as the live updater
  /// does; the project has the approved features "f" and "g".
  private func approve(
    _ rig: MomentRig, _ feature: String = "f", project: String = "/p"
  ) async {
    rig.live.send(.recordedApproval(feature: feature, project: project))
    await send(rig, .observation(Self.bothApproved, project: "/p"))
  }

  private static let bothApproved = project([("f", .approved), ("g", .approved)])

  private func send(_ rig: MomentRig, _ update: LiveUpdate) async {
    let before = rig.refresher.snapshot.publishCount
    rig.live.send(update)
    _ = await eventually { rig.refresher.snapshot.publishCount > before }
  }

  @Test("a recorded approval celebrates for 10 s with one wake, then NEO rests")
  func celebrates() async {
    let rig = makeMomentRig()
    let start = rig.clock.now
    await approve(rig)
    #expect(rig.refresher.snapshot.status.state == .celebrating)
    #expect(rig.refresher.snapshot.status.changesAt == start + .seconds(10))
    #expect(await eventually { await rig.sleeper.waiting == 1 })
    #expect(await rig.sleeper.requested == [start + .seconds(10)])
    rig.clock.now = start + .seconds(10)
    let before = rig.refresher.snapshot.publishCount
    await rig.sleeper.fireAll()
    #expect(await eventually { rig.refresher.snapshot.publishCount > before })
    #expect(
      rig.refresher.snapshot.status
        == NEOStatus(state: .idle, featureID: "f", workflowState: "approved"))
    try? await Task.sleep(for: .milliseconds(50))
    #expect(await rig.sleeper.waiting == 0)
    #expect(await rig.sleeper.requested.count == 1)
    rig.refresher.stop()
  }

  @Test("an approval of another feature of the project celebrates, naming it (spec 006 FR-004)")
  func otherFeatureApproval() async {
    let rig = makeMomentRig()
    await approve(rig, "g")
    #expect(rig.refresher.snapshot.status.state == .celebrating)
    #expect(rig.refresher.snapshot.status.featureID == "g")
    #expect(rig.refresher.snapshot.target.featureID == "f")
    rig.refresher.stop()
  }

  /// The old watch process can yield one before a project change takes effect (spec 004 code review).
  @Test("an approval in another project is ignored, even of a feature with the same id")
  func otherProjectApproval() async {
    let rig = makeMomentRig()
    await approve(rig, project: "/q")
    #expect(rig.refresher.snapshot.status.state == .idle)
    #expect(rig.refresher.snapshot.status.changesAt == nil)
    #expect(await rig.sleeper.requested.isEmpty)
    rig.refresher.stop()
  }

  @Test("choosing another feature keeps the approval; choosing another project forgets it")
  func approvalAndTarget() async {
    let rig = makeMomentRig()
    await approve(rig)
    await rig.observer.setResult(Self.bothApproved)
    rig.refresher.updateTarget(projectPath: "/p", featureID: "g")
    #expect(rig.refresher.snapshot.status.state == .celebrating)
    #expect(rig.refresher.snapshot.status.featureID == "f")
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    #expect(rig.refresher.snapshot.status.state == .celebrating)

    rig.refresher.updateTarget(projectPath: "/q", featureID: "f")
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    #expect(
      rig.refresher.snapshot.status
        == NEOStatus(state: .idle, featureID: "f", workflowState: "approved"))
    rig.refresher.stop()
  }

  // MARK: spec 008: an approval NEO ran, and the reading after it

  @Test("an approval NEO ran celebrates without live updates, from the next reading")
  func ownApproval() async {
    let rig = makeMomentRig()
    await rig.observer.setResult(Self.bothApproved)
    rig.refresher.recordApproval(of: "f", project: "/p")
    let reading = Task { await rig.refresher.readAgain() }
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await reading.value
    #expect(rig.refresher.snapshot.status.state == .celebrating)
    rig.refresher.stop()
  }

  @Test("the same approval from the command and from live updates celebrates once, in both orders")
  func oneCelebration() async {
    for commandFirst in [true, false] {
      let rig = makeMomentRig()
      let start = rig.clock.now
      if commandFirst {
        rig.refresher.recordApproval(of: "f", project: "/p")
      } else {
        await approve(rig)
      }
      rig.clock.now = start + .seconds(4)
      if commandFirst {
        await approve(rig)
      } else {
        rig.refresher.recordApproval(of: "f", project: "/p")
        await send(rig, .observation(Self.bothApproved, project: "/p"))
      }
      #expect(rig.refresher.snapshot.status.state == .celebrating)
      #expect(rig.refresher.snapshot.status.changesAt == start + .seconds(10))
      rig.refresher.stop()
    }
  }

  @Test("an approval NEO ran in a project that is no longer the current one is ignored")
  func ownApprovalElsewhere() async {
    let rig = makeMomentRig()
    rig.refresher.recordApproval(of: "f", project: "/q")
    await send(rig, .observation(Self.bothApproved, project: "/p"))
    #expect(rig.refresher.snapshot.status.state == .idle)
    rig.refresher.stop()
  }

  @Test("reading again ends only after a reading that started later, also if one was running")
  func readsAgain() async {
    let rig = makeMomentRig()
    rig.refresher.requestRefresh()
    await waitForWaiting(rig.observer, 1)
    var ended = false
    let reading = Task {
      await rig.refresher.readAgain()
      ended = true
    }
    await Task.yield()
    await rig.observer.releaseOne()
    await waitForWaiting(rig.observer, 1)
    #expect(await rig.observer.targets.count == 2)
    #expect(!ended)
    await rig.observer.releaseOne()
    await reading.value
    #expect(ended)
    #expect(await rig.observer.targets.count == 2)
    rig.refresher.stop()
  }

  // MARK: spec 006: the project and the chosen feature

  @Test("choosing another feature re-runs the engine at once, then reads once")
  func featureChange() async {
    let rig = makeMomentRig()
    let known = Self.project([("f", .planned), ("g", .planned)], suggests: true)
    await rig.observer.setResult(known)
    await send(rig, .observation(known, project: "/p"))
    #expect(rig.refresher.snapshot.status.featureID == "f")
    let before = rig.refresher.snapshot

    rig.refresher.updateTarget(projectPath: "/p", featureID: "g")
    // Before any read: from what NEO already knows.
    #expect(rig.refresher.snapshot.status.state == .suggesting)
    #expect(rig.refresher.snapshot.status.featureID == "g")
    #expect(rig.refresher.snapshot.project == before.project)
    #expect(rig.refresher.snapshot.publishCount == before.publishCount + 1)
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    #expect(await rig.observer.targets.count == 1)
    #expect(!rig.live.calls.contains("setProject"))
    rig.refresher.stop()
  }

  @Test("a poll that ends after a change of feature only is published for the new one")
  func pollAcrossFeatureChange() async {
    let rig = makeMomentRig()
    await rig.observer.setResult(
      Self.project([("f", .planned), ("g", .planned)], suggests: true))
    rig.refresher.requestRefresh()
    await waitForWaiting(rig.observer, 1)
    rig.refresher.updateTarget(projectPath: "/p", featureID: "g")
    await rig.observer.releaseOne()
    #expect(await eventually { rig.refresher.snapshot.publishCount == 1 })
    #expect(rig.refresher.snapshot.status.featureID == "g")
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    rig.refresher.stop()
  }

  @Test(
    "the snapshot carries the project with its status; a failed read or another project clears it")
  func snapshotProject() async {
    let rig = makeMomentRig()
    #expect(rig.refresher.snapshot.project == nil)
    #expect(!rig.refresher.snapshot.isObserved)
    func poll(_ result: ObservationResult) async {
      await rig.observer.setResult(result)
      rig.refresher.requestRefresh()
      await waitForWaiting(rig.observer, 1)
      await rig.observer.releaseOne()
      await rig.refresher.waitUntilIdle()
    }
    guard case .project(let expected) = Self.bothApproved else { return }
    await poll(Self.bothApproved)
    #expect(rig.refresher.snapshot.project == expected)
    #expect(rig.refresher.snapshot.isObserved)
    await poll(.projectUnreadable(detail: "d"))
    #expect(rig.refresher.snapshot.project == nil)
    #expect(rig.refresher.snapshot.isObserved)
    #expect(rig.refresher.snapshot.status.reason == .projectUnreadable(detail: "d"))
    await poll(Self.bothApproved)
    rig.refresher.updateTarget(projectPath: "/q", featureID: "f")
    #expect(rig.refresher.snapshot.project == nil)
    #expect(!rig.refresher.snapshot.isObserved)
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    #expect(rig.refresher.snapshot.project == expected)
    rig.refresher.stop()
  }

  @Test("with a project and no feature chosen, NEO shows the project's most urgent state")
  func noFeature() async {
    let observer = GatedObserver()
    await observer.setResult(Self.project([("a", .draft), ("b", .implemented)], suggests: true))
    let refresher = StatusRefresher(preferences: FakePreferences(projectPath: "/p", featureID: nil))
    { await observer.observe($0) }
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(refresher.snapshot.status.state == .awaitingReview)
    #expect(refresher.snapshot.status.featureID == "b")
  }

  // MARK: Late results of the previous project (spec 002 notes/late-results-of-previous-target.md)

  @Test("a live observation of the previous project that arrives after a change is ignored")
  func lateLiveObservation() async {
    let rig = makeMomentRig()
    await rig.observer.setResult(Self.project("f", .draft))
    let recorder = SnapshotRecorder(rig.refresher)
    rig.refresher.updateTarget(projectPath: "/q", featureID: "f")
    await waitForWaiting(rig.observer, 1)
    // The old watch process published this before `setProject` reached the updater. The mode after it
    // shows that both were consumed.
    rig.live.send(Self.liveState(.implemented))
    rig.live.send(.mode(.starting))
    #expect(await eventually { rig.refresher.snapshot.mode == .starting })
    #expect(rig.refresher.snapshot.publishCount == 0)
    // It does not discard the new project's first poll either.
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    let status = NEOStatus(state: .idle, featureID: "f", workflowState: "draft")
    #expect(rig.refresher.snapshot.status == status)
    #expect(await eventually { recorder.published == [status] })
    rig.refresher.stop()
  }

  @Test("a poll of the previous project that ends after a change is not published")
  func latePoll() async {
    let rig = makeMomentRig()
    await rig.observer.setResult(Self.project("f", .implemented))
    let recorder = SnapshotRecorder(rig.refresher)
    rig.refresher.requestRefresh()
    await waitForWaiting(rig.observer, 1)
    rig.refresher.updateTarget(projectPath: "/q", featureID: "f")
    await rig.observer.releaseOne()
    // Once the new project's poll runs, the first one is done.
    #expect(await eventually { await rig.observer.targets.count == 2 })
    #expect(rig.refresher.snapshot.publishCount == 0)
    await rig.observer.setResult(Self.project("f", .draft))
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    #expect(await rig.observer.targets.last == ObservationTarget(projectPath: "/q", featureID: "f"))
    let status = NEOStatus(state: .idle, featureID: "f", workflowState: "draft")
    #expect(rig.refresher.snapshot.status == status)
    #expect(await eventually { recorder.published == [status] })
    rig.refresher.stop()
  }

  @Test("a higher state hides the moment, which resumes only while its 10 s last")
  func higherStateWins() async {
    let rig = makeMomentRig()
    let start = rig.clock.now
    await approve(rig)
    rig.clock.now = start + .seconds(3)
    await send(rig, Self.liveState(.implemented))
    #expect(rig.refresher.snapshot.status.state == .awaitingReview)
    #expect(rig.refresher.snapshot.status.changesAt == start + .seconds(10))
    rig.clock.now = start + .seconds(5)
    await send(rig, Self.liveState(.approved))
    #expect(rig.refresher.snapshot.status.state == .celebrating)
    rig.clock.now = start + .seconds(12)
    await send(rig, Self.liveState(.approved))
    #expect(rig.refresher.snapshot.status.state == .idle)
    #expect(rig.refresher.snapshot.status.changesAt == nil)
    // Every reschedule asked for the same end; the last publish left no wake.
    #expect(await rig.sleeper.requested.allSatisfy { $0 == start + .seconds(10) })
    #expect(await eventually { await rig.sleeper.waiting == 0 })
    rig.refresher.stop()
  }

  @Test("a poll that finds approved never celebrates")
  func pollNeverCelebrates() async {
    let rig = makeMomentRig()
    await rig.observer.setResult(
      Self.project("f", .approved))
    rig.refresher.requestRefresh()
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    #expect(rig.refresher.snapshot.status.state == .idle)
    #expect(await rig.sleeper.requested.isEmpty)
    rig.refresher.stop()
  }

  @Test("a second approval, of another feature, restarts the 10 s")
  func secondApprovalRestarts() async {
    let rig = makeMomentRig()
    let start = rig.clock.now
    await approve(rig)
    rig.clock.now = start + .seconds(6)
    await approve(rig, "g")
    #expect(rig.refresher.snapshot.status.state == .celebrating)
    #expect(rig.refresher.snapshot.status.changesAt == start + .seconds(16))
    #expect(await eventually { await rig.sleeper.waiting == 1 })
    rig.refresher.stop()
  }

  @Test("after a sleep past the moment, the wake's poll rests and schedules no wake (edge Sleep)")
  func sleepPastMoment() async {
    let rig = makeMomentRig()
    let start = rig.clock.now
    await approve(rig)
    #expect(rig.refresher.snapshot.status.state == .celebrating)
    await rig.observer.setResult(
      Self.project("f", .approved))
    rig.clock.now = start + .seconds(15)
    rig.refresher.handleWake()
    await waitForWaiting(rig.observer, 1)
    await rig.observer.releaseOne()
    await rig.refresher.waitUntilIdle()
    #expect(rig.refresher.snapshot.status.state == .idle)
    #expect(rig.refresher.snapshot.status.changesAt == nil)
    #expect(await eventually { await rig.sleeper.waiting == 0 })
    #expect(await rig.sleeper.requested.count == 1)
    rig.refresher.stop()
  }

  // MARK: spec 004 US5: the app gives no agent-run input until ANP-24

  @Test("every engine input the app builds has agentRun .none (FR-008)")
  func agentRunAlwaysNone() async {
    let rig = makeMomentRig()
    let observations: [ObservationResult] = [
      .nothingChosen,
      Self.project("f", .tasked),
    ]
    for observation in observations {
      #expect(rig.refresher.engineInputs(for: observation).agentRun == .none)
    }
    await approve(rig)
    #expect(
      rig.refresher.engineInputs(for: observations[1]).agentRun == .none)
    #expect(rig.refresher.engineInputs(for: observations[1]).approval?.feature == "f")
    #expect(rig.refresher.engineInputs(for: observations[1]).chosenFeature == "f")
    rig.refresher.stop()
  }
}

import Foundation
import NEOCore
import Testing

@testable import AIDevClient

/// Spec 002 data-model.md (*LiveUpdater*), research W5, US1 part: the fake ai-dev with short timings
/// and the test's own registry.
struct LiveUpdaterTests {
  /// A project, a `bin` with a copy of the fake, a watch cases directory, an argv log, a registry.
  private struct Harness {
    let root: URL
    let cases: URL
    let registry = ChildProcessRegistry()
    var project: URL { root.appending(path: "project") }
    var otherProject: URL { root.appending(path: "other project") }
    var bin: URL { root.appending(path: "bin") }
    var log: URL { root.appending(path: "argv.log") }
    var installed: URL { bin.appending(path: "ai-dev") }

    init() throws {
      root = try TestSupport.temporaryDirectory("neo-live")
      cases = try TestSupport.temporaryDirectory("neo-live-case")
      try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
      try FileManager.default.createDirectory(at: otherProject, withIntermediateDirectories: true)
      try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
      try FileManager.default.copyItem(at: TestSupport.fake, to: installed)
    }

    /// The case every live process of this harness replays.
    private var watchCase: URL { cases.appending(path: "project") }

    func stage(_ name: String, droppingFinalStop: Bool = false) throws {
      try stage(
        TestSupport.syntheticWatchCases.appending(path: name), droppingFinalStop: droppingFinalStop)
    }

    func stageReal(_ name: String, droppingFinalStop: Bool = false) throws {
      try stage(
        TestSupport.realWatchCases.appending(path: name), droppingFinalStop: droppingFinalStop)
    }

    func stage(_ directory: URL, droppingFinalStop: Bool = false) throws {
      try TestSupport.stageWatchCase(
        directory, as: "project", in: cases, droppingFinalStop: droppingFinalStop)
    }

    func updater(
      lineDelay: String? = nil, hold: Bool = true, watchHelpCase: URL = TestSupport.watchHelpCase,
      versionCase: URL = TestSupport.versionCase,
      timing: LiveUpdater.Timing = LiveUpdater.Timing(
        stall: .seconds(30), killGrace: .milliseconds(500))
    ) -> LiveUpdater {
      updaterAndClient(
        lineDelay: lineDelay, hold: hold, watchHelpCase: watchHelpCase, versionCase: versionCase,
        timing: timing
      ).updater
    }

    /// The updater and the client it uses, for tests that change the ai-dev in use.
    func updaterAndClient(
      lineDelay: String? = nil, hold: Bool = true, watchHelpCase: URL = TestSupport.watchHelpCase,
      versionCase: URL = TestSupport.versionCase,
      timing: LiveUpdater.Timing = LiveUpdater.Timing(
        stall: .seconds(30), killGrace: .milliseconds(500))
    ) -> (updater: LiveUpdater, client: AIDevClient) {
      let client = AIDevClient(
        runner: ProcessRunner(timeout: .seconds(20), registry: registry),
        locator: AIDevLocator(searchPath: bin.path, homeDirectory: root.path, fixedDirectories: []),
        environment: TestSupport.fakeEnvironment(
          versionCase: versionCase, argvLog: log, watchHelpCase: watchHelpCase,
          projectWatchCase: watchCase, lineDelay: lineDelay, watchHold: hold))
      return (LiveUpdater(client: client, timing: timing, registry: registry), client)
    }

    /// A copy of the fake outside the search list.
    func manualCopy() throws -> URL {
      let directory = root.appending(path: "manual")
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let copy = directory.appending(path: "ai-dev")
      try FileManager.default.copyItem(at: TestSupport.fake, to: copy)
      return copy
    }

    var runs: [[String]] { TestSupport.runs(in: log) }

    func cleanUp() {
      registry.terminateAll()
      TestSupport.cleanUp(root)
      TestSupport.cleanUp(cases)
    }
  }

  /// The observation of a project whose only feature is `id`, as `stateOnly` reduces it.
  private func report(_ id: String, _ state: FeatureState) -> LiveUpdate {
    Self.reduced([(id, state)])
  }

  private static func reduced(_ features: [(String, FeatureState)]) -> LiveUpdate {
    let project = ProjectSnapshot(
      features: features.map {
        ProjectFeature(
          id: $0.0, state: $0.1,
          next: NextStepReport(featureID: $0.0, outcome: .featureUnknown))
      },
      setup: SetupReport(
        outcome: .notConfigured, source: .builtIn, agents: [], roles: [], warnings: [], reasons: []),
      environment: EnvironmentReport(ready: true, checks: []))
    return .observation(.project(project!), project: "")
  }

  private func inUse(_ harness: Harness) -> LiveUpdate {
    .inUse(
      AIDevInUse(path: harness.installed.path, version: "v0.5.2", source: .automatic, usable: true))
  }

  /// An update with only the ids and states of its observation, so most tests compare just those;
  /// `raw` keeps everything.
  private static func stateOnly(_ update: LiveUpdate) -> LiveUpdate {
    guard case .observation(.project(let project), _) = update else { return update }
    return reduced(project.features.map { ($0.id, $0.state) })
  }

  /// The projects published, in order.
  private func projects(_ updates: [LiveUpdate]) -> [ProjectSnapshot] {
    updates.compactMap {
      if case .observation(.project(let project), _) = $0 { return project }
      return nil
    }
  }

  /// Collects updates, with the time each arrived, until `count` arrived or `limit` passed. A wait ends
  /// as soon as its updates arrive; the limit only ends a broken test, so it leaves room for a busy CI
  /// runner.
  /// `updates` and `timed` hold only the states of each observation; `raw` holds all of it.
  private final class Collector: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [(update: LiveUpdate, at: ContinuousClock.Instant)] = []
    private var task: Task<Void, Never>?

    init(_ updates: AsyncStream<LiveUpdate>) {
      task = Task { [weak self] in
        for await update in updates {
          self?.append(update)
        }
      }
    }

    private func append(_ update: LiveUpdate) {
      lock.withLock { items.append((update, .now)) }
    }

    var raw: [LiveUpdate] { lock.withLock { items.map(\.update) } }
    var updates: [LiveUpdate] { raw.map(LiveUpdaterTests.stateOnly) }
    var timed: [(update: LiveUpdate, at: ContinuousClock.Instant)] {
      lock.withLock { items.map { (LiveUpdaterTests.stateOnly($0.update), $0.at) } }
    }

    func wait(for count: Int, within limit: Duration = .seconds(30)) async -> [LiveUpdate] {
      let deadline = ContinuousClock.now + limit
      while ContinuousClock.now < deadline, updates.count < count {
        try? await Task.sleep(for: .milliseconds(20))
      }
      return updates
    }

    func wait(
      within limit: Duration = .seconds(30), until condition: ([LiveUpdate]) -> Bool
    ) async -> [LiveUpdate] {
      let deadline = ContinuousClock.now + limit
      while ContinuousClock.now < deadline, !condition(updates) {
        try? await Task.sleep(for: .milliseconds(20))
      }
      return updates
    }

    deinit { task?.cancel() }
  }

  private func isRunning(_ pid: pid_t) -> Bool { kill(pid, 0) == 0 }

  @Test("approval-live held: in use, starting, the snapshot, live, then the approval")
  func approvalLive() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("approval-live", droppingFinalStop: true)
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    let updates = await collector.wait(for: 6)
    // Spec 004 T031: the recorded approval comes just before its observation.
    #expect(
      Array(updates.prefix(6)) == [
        inUse(harness),
        .mode(.starting),
        report("implemented", .stateReported(.implemented)),
        .mode(.live),
        .recordedApproval(feature: "implemented", project: harness.project.path),
        report("implemented", .stateReported(.approved)),
      ])
    // No read while live.
    #expect(!harness.runs.contains { $0.contains("--once") })
    await updater.stop()
  }

  @Test("next-step-changed: observations carry the whole project")
  func nextStepChanged() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("next-step-changed")
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    _ = await collector.wait { projects($0).count >= 4 }
    let planned = projects(collector.raw).map { $0.feature("planned") }
    #expect(
      planned.map { $0?.state } == [
        .stateReported(.specified), .stateReported(.planned), .stateReported(.planned),
        .stateReported(.planned),
      ])
    #expect(
      planned.first??.next.outcome == .stepRecommended(state: .specified, activity: "plan"))
    #expect(planned.last??.next.outcome == .stepRecommended(state: .planned, activity: "tasks"))
    #expect(projects(collector.raw).last?.environment.ready == true)
    await updater.stop()
  }

  @Test("environment-changed: Reposo, then Indispuesta naming Git, then Reposo (spec 004 T025)")
  func environmentChanged() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("environment-changed")
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    _ = await collector.wait { projects($0).count >= 3 }
    let now = ContinuousClock.now
    let states = projects(collector.raw).map {
      StateEngine.status(
        for: EngineInputs(observation: .project($0), chosenFeature: "approved", now: now))
    }
    #expect(states.map(\.state) == [.idle, .unwell, .idle])
    #expect(states.dropFirst().first?.detail == .unwell(checkName: "Git"))
    await updater.stop()
  }

  /// The `.recordedApproval` updates and the observation right after each.
  private func approvals(in updates: [LiveUpdate]) -> [(String, LiveUpdate?)] {
    updates.enumerated().compactMap { index, update in
      guard case .recordedApproval(let feature, _) = update else { return nil }
      return (feature, updates.indices.contains(index + 1) ? updates[index + 1] : nil)
    }
  }

  @Test(
    "approval-live yields recordedApproval just before the approved observation (spec 004 T030)")
  func recordedApproval() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("approval-live", droppingFinalStop: true)
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    let updates = await collector.wait { !approvals(in: $0).isEmpty && $0.count >= 7 }
    let found = approvals(in: updates)
    #expect(found.count == 1)
    #expect(found.first?.0 == "implemented")
    #expect(found.first?.1 == report("implemented", .stateReported(.approved)))
    await updater.stop()
  }

  @Test(
    "approval-without-gate and approval-abandonment yield no recordedApproval",
    arguments: ["approval-without-gate", "approval-abandonment"])
  func noRecordedApproval(name: String) async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage(name, droppingFinalStop: true)
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    let updates = await collector.wait { updates in
      updates.filter {
        if case .observation = $0 { return true }
        return false
      }.count >= 2
    }
    // Let the rest of the case arrive.
    try await Task.sleep(for: .milliseconds(200))
    #expect(approvals(in: collector.updates).isEmpty)
    #expect(
      updates.contains(
        report(
          "implemented", .stateReported(name == "approval-abandonment" ? .abandoned : .approved))))
    await updater.stop()
  }

  @Test("each observation arrives within 2 s of its line (FR-006)")
  func latency() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("approval-without-gate")
    let updater = harness.updater(lineDelay: "1")
    let collector = Collector(updater.updates)
    let begun = ContinuousClock.now
    await updater.setProject(harness.project.path)
    _ = await collector.wait(for: 5)
    let observations = collector.timed.filter {
      if case .observation = $0.update { return true }
      return false
    }
    try #require(observations.count == 2)
    // The second line is printed 1 s after the first; its observation follows within 2 s of it.
    #expect(observations[1].at - observations[0].at < .seconds(3))
    // The fake sleeps 1 s before each line, so the second line exists 2 s after `begun` at the
    // earliest. Anchored on `begun` (taken before the child exists), this holds however late the
    // collector receives either update; a bound between two arrivals failed on a busy CI runner.
    #expect(observations[1].at - begun >= .seconds(2))
    await updater.stop()
  }

  @Test("one process watches the whole project, with exactly watch --format json")
  func liveArgv() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage(TestSupport.projectSnapshot)
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    _ = await collector.wait { $0.contains(.mode(.live)) }
    #expect(projects(collector.raw) == [try TestSupport.project(TestSupport.projectSnapshot)])
    #expect(
      harness.runs.filter { $0.first == "watch" && $0 != ["watch", "--help"] } == [Self.argv])
    #expect(harness.registry.identifiers.count == 1)
    await updater.stop()
  }

  private static let argv = ["watch", "--format", "json"]

  @Test("a new project stops the first process; nothing of the old one is published after the call")
  func newProject() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("approval-live", droppingFinalStop: true)
    let updater = harness.updater(lineDelay: "0.5")
    let collector = Collector(updater.updates)
    let (first, second) = (harness.project.path, harness.otherProject.path)
    await updater.setProject(first)
    _ = await collector.wait { !projects($0).isEmpty }
    let firstPIDs = harness.registry.identifiers
    await updater.setProject(second)
    _ = await collector.wait { updates in
      guard let start = updates.lastIndex(of: .mode(.starting)), start > 2 else { return false }
      return approvals(in: Array(updates[start...])).count == 1
    }
    try? await Task.sleep(for: .milliseconds(300))
    // The boundary is the second `starting`, published before the call returns. The number of updates
    // collected at that moment is not one: on a slow runner the collector is behind the stream, and
    // updates published before the call are still on their way (CI flake on dev after PR #16).
    let updates = collector.raw
    let starts = updates.indices.filter { updates[$0] == .mode(.starting) }
    try #require(starts.count == 2)
    #expect(firstPIDs.allSatisfy { !isRunning($0) })
    // Each observation and approval carries the project its process was started for.
    func owners(_ updates: ArraySlice<LiveUpdate>) -> Set<String> {
      Set(
        updates.compactMap {
          switch $0 {
          case .observation(_, let project), .recordedApproval(_, let project): project
          default: nil
          }
        })
    }
    #expect(owners(updates[..<starts[1]]) == [first])
    #expect(owners(updates[starts[1]...]) == [second])
    await updater.stop()
  }

  @Test("stop() leaves no fake process running")
  func stopLeavesNothing() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("approval-without-gate")
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    _ = await collector.wait { $0.contains(.mode(.live)) }
    let pids = harness.registry.identifiers
    #expect(pids.count == 1)
    await updater.stop()
    let deadline = ContinuousClock.now + .seconds(20)
    // The child leaves the registry just after it is gone, so wait for both.
    while ContinuousClock.now < deadline,
      pids.contains(where: isRunning) || !harness.registry.identifiers.isEmpty
    {
      try? await Task.sleep(for: .milliseconds(20))
    }
    #expect(!pids.contains(where: isRunning))
    #expect(harness.registry.identifiers.isEmpty)
  }

  @Test("unsupported publishes the mode and starts no live process")
  func unsupported() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("approval-without-gate")
    let helpCase = harness.root.appending(path: "help-unsupported")
    try FileManager.default.createDirectory(at: helpCase, withIntermediateDirectories: true)
    try Data().write(to: helpCase.appending(path: "stdout"))
    try Data().write(to: helpCase.appending(path: "stderr"))
    try Data("2\n".utf8).write(to: helpCase.appending(path: "exit"))
    let updater = harness.updater(watchHelpCase: helpCase)
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    let updates = await collector.wait { $0.contains(.mode(.unsupported)) }
    #expect(updates.contains(.mode(.unsupported)))
    try? await Task.sleep(for: .milliseconds(300))
    #expect(!harness.runs.contains { $0.starts(with: ["watch", "--format"]) })
    #expect(!collector.updates.contains(.mode(.starting)))
  }

  @Test("notReady publishes off and starts no process")
  func notReady() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    let updater = harness.updater(
      versionCase: TestSupport.synthetic.appending(path: "version-too-old"))
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    let updates = await collector.wait { $0.contains(.mode(.off)) }
    #expect(updates.contains(.mode(.off)))
    await updater.setProject(nil)
    try? await Task.sleep(for: .milliseconds(300))
    #expect(collector.updates.filter { $0 == .mode(.off) }.count == 2)
    #expect(!harness.runs.contains { $0.starts(with: ["watch", "--format"]) })
  }

  // MARK: Failures (US2, contracts/ai-dev-watch-consumption.md *End of a session*)

  /// Short timings: backoff 100 ms doubling up to 2 s, stall and kill grace in milliseconds.
  private static func failureTiming(
    stall: Duration = .seconds(30), resetAfter: Duration = .seconds(30)
  ) -> LiveUpdater.Timing {
    LiveUpdater.Timing(
      stall: stall, killGrace: .milliseconds(300),
      backoff: Backoff(initial: .milliseconds(100), maximum: .seconds(2), resetAfter: resetAfter))
  }

  private func isRestarting(_ update: LiveUpdate) -> Bool {
    if case .mode(.restarting) = update { return true }
    return false
  }

  private func attempt(_ update: LiveUpdate) -> Int? {
    if case .mode(.restarting(let attempt)) = update { return attempt }
    return nil
  }

  /// The arrival time of each `starting` that follows a `restarting`.
  private func restartStarts(_ collector: Collector) -> [ContinuousClock.Instant] {
    var starts: [ContinuousClock.Instant] = []
    var restarting = false
    for (update, at) in collector.timed {
      if isRestarting(update) {
        restarting = true
      } else if update == .mode(.starting), restarting {
        starts.append(at)
        restarting = false
      }
    }
    return starts
  }

  /// Every observation is a valid report: a failure never publishes one of its own.
  private func observationsAreReports(_ updates: [LiveUpdate]) -> Bool {
    updates.allSatisfy {
      guard case .observation(let observation, _) = $0 else { return true }
      if case .project = observation { return true }
      return false
    }
  }

  /// Stages `name` (synthetic unless `real`) or `output`, and checks three restarts with attempts
  /// 1, 2, 3 and growing delays.
  private func expectRestarts(
    synthetic name: String? = nil, real: String? = nil, output: Data? = nil, hold: Bool = false
  ) async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    if let name { try harness.stage(name) }
    if let real { try harness.stageReal(real) }
    if let output { try TestSupport.writeWatchCase(output, as: "project", in: harness.cases) }
    let updater = harness.updater(hold: hold, timing: Self.failureTiming())
    let collector = Collector(updater.updates)
    let begun = ContinuousClock.now
    await updater.setProject(harness.project.path)
    let updates = await collector.wait {
      $0.filter { self.isRestarting($0) }.count >= 3
        && $0.filter { $0 == .mode(.starting) }.count >= 4
    }
    await updater.stop()
    let label = name ?? real ?? "generated"
    #expect(updates.compactMap { attempt($0) }.prefix(3) == [1, 2, 3], "\(label)")
    // The k-th restart's `starting` follows k backoff waits of 100, 200 and 400 ms, all after
    // `begun`: at least 100, 300 and 700 ms after it, however late the collector receives an update.
    // A constant 100 ms wait would reach only 300 ms by the third, so this also shows the growth.
    let starts = restartStarts(collector)
    #expect(starts.count >= 3, "\(label)")
    for (index, least) in [100, 300, 700].enumerated() where index < starts.count {
      #expect(starts[index] - begun >= .milliseconds(least), "\(label)")
    }
    #expect(observationsAreReports(updates), "\(label)")
    // `starting` is published just before a process logs its argv, so the last one may not show.
    #expect(
      harness.runs.filter { $0 == Self.argv }.count
        >= 3, "\(label)")
  }

  @Test(
    "an ending that is a failure restarts after a growing backoff",
    arguments: [
      "other-feature", "project-unknown-feature-event", "not-json", "other-schema",
      "no-snapshot-first", "internal-error",
    ])
  func restartsAfterFailure(name: String) async throws {
    try await expectRestarts(synthetic: name)
  }

  @Test("a signal stop NEO did not cause restarts (approval-live as captured)")
  func unexpectedSignal() async throws {
    try await expectRestarts(real: "approval-live")
  }

  @Test("a line over 1 MiB restarts")
  func lineTooLong() async throws {
    let snapshot = try Data(
      contentsOf: TestSupport.syntheticWatchCases.appending(path: "seq-gap/stdout")
    ).split(separator: UInt8(ascii: "\n")).first.map { Data($0) }
    var output = try #require(snapshot) + Data("\n".utf8)
    output += Data(repeating: UInt8(ascii: "x"), count: 1024 * 1024 + 10) + Data("\n".utf8)
    try await expectRestarts(output: output, hold: true)
  }

  @Test("watch_unavailable gives ai-dev's detail and remedy verbatim and is retried")
  func watchUnavailable() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("watch-unavailable")
    let updater = harness.updater(hold: false, timing: Self.failureTiming())
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    let unavailable = LiveUpdate.mode(
      .unavailable(
        detail: "inotify watch limit reached (fs.inotify.max_user_watches)",
        remedy: "sudo sysctl fs.inotify.max_user_watches=524288"))
    let updates = await collector.wait { $0.filter { $0 == unavailable }.count >= 2 }
    await updater.stop()
    #expect(updates.filter { $0 == unavailable }.count >= 2)
    #expect(updates.filter { $0 == .mode(.starting) }.count >= 2)
    #expect(!updates.contains { if case .observation = $0 { return true } else { return false } })
  }

  @Test("project_gone is not retried until retryNow or setProject")
  func projectGone() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("project-gone")
    let updater = harness.updater(hold: false, timing: Self.failureTiming())
    let collector = Collector(updater.updates)
    let gone = LiveUpdate.mode(.notRetried(.projectGone))
    await updater.setProject(harness.project.path)
    _ = await collector.wait { $0.contains(gone) }
    let starts = { collector.updates.filter { $0 == .mode(.starting) }.count }
    #expect(starts() == 1)
    // No restart within 10 × the initial backoff.
    try? await Task.sleep(for: .seconds(1))
    #expect(starts() == 1)
    await updater.retryNow()
    _ = await collector.wait { $0.filter { $0 == gone }.count >= 2 }
    #expect(starts() == 2)
    await updater.setProject(harness.project.path)
    _ = await collector.wait { $0.filter { $0 == gone }.count >= 3 }
    #expect(starts() == 3)
    await updater.stop()
  }

  @Test("exit 2 with no line (a usage error) is not retried until retryNow")
  func rejected() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("usage")
    let updater = harness.updater(hold: false, timing: Self.failureTiming())
    let collector = Collector(updater.updates)
    let rejected = LiveUpdate.mode(.notRetried(.rejected))
    await updater.setProject(harness.project.path)
    _ = await collector.wait { $0.contains(rejected) }
    #expect(collector.updates.contains(rejected))
    try? await Task.sleep(for: .seconds(1))
    #expect(collector.updates.filter { $0 == .mode(.starting) }.count == 1)
    await updater.retryNow()
    _ = await collector.wait { $0.filter { $0 == rejected }.count >= 2 }
    #expect(collector.updates.filter { $0 == .mode(.starting) }.count == 2)
    #expect(harness.runs.contains(Self.argv))
    await updater.stop()
  }

  @Test("a stall restarts after the injected stall time")
  func stall() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("snapshot-implemented")
    // Long enough for the fake to print its snapshot first, also on a busy CI runner.
    let updater = harness.updater(hold: true, timing: Self.failureTiming(stall: .seconds(2)))
    let collector = Collector(updater.updates)
    let begun = ContinuousClock.now
    await updater.setProject(harness.project.path)
    let updates = await collector.wait { $0.filter { self.isRestarting($0) }.count >= 2 }
    await updater.stop()
    #expect(updates.compactMap { attempt($0) }.prefix(2) == [1, 2])
    let live = collector.timed.first { $0.update == .mode(.live) }?.at
    let failed = collector.timed.first { isRestarting($0.update) }?.at
    if let live, let failed {
      // The stall timer starts after `begun`, so its restart cannot arrive sooner than 2 s after
      // it, however late the collector receives `live`.
      #expect(failed - begun >= .seconds(2))
      // Far below the default stall time of 45 s, which would mean the injected one was ignored.
      #expect(failed - live < .seconds(20))
    } else {
      Issue.record("no live or no restart: \(updates)")
    }
  }

  @Test("a session that ran longer than resetAfter resets the next delay")
  func resetAfterLongSession() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("snapshot-implemented")
    let updater = harness.updater(
      hold: true,
      timing: Self.failureTiming(stall: .milliseconds(500), resetAfter: .milliseconds(300)))
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    let updates = await collector.wait { $0.filter { self.isRestarting($0) }.count >= 3 }
    await updater.stop()
    #expect(updates.compactMap { attempt($0) }.prefix(3) == [1, 1, 1])
  }

  @Test("seq-gap restarts at the gap and never publishes the change after it (G9 finding 3)")
  func seqGapRestarts() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("seq-gap")
    let updater = harness.updater(lineDelay: "0.3", hold: true, timing: Self.failureTiming())
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    let updates = await collector.wait {
      $0.contains { self.isRestarting($0) }
    }
    await updater.stop()
    let firstRestart = try #require(updates.firstIndex { self.isRestarting($0) })
    #expect(
      updates[..<firstRestart].filter { if case .observation = $0 { true } else { false } } == [
        report("implemented", .stateReported(.tasked)),
        report("implemented", .stateReported(.implemented)),
      ])
    #expect(!updates.contains(report("implemented", .stateReported(.approved))))
  }

  @Test("resync publishes nothing between resync_required and the next snapshot")
  func gapAndResync() async throws {
    for name in ["resync"] {
      let harness = try Harness()
      defer { harness.cleanUp() }
      try harness.stage(name)
      let updater = harness.updater(lineDelay: "0.3", hold: true, timing: Self.failureTiming())
      let collector = Collector(updater.updates)
      let begun = ContinuousClock.now
      await updater.setProject(harness.project.path)
      let expected: [LiveUpdate] =
        name == "seq-gap"
        ? [
          report("implemented", .stateReported(.tasked)),
          report("implemented", .stateReported(.implemented)),
          report("implemented", .stateReported(.approved)),
        ]
        : [
          report("implemented", .stateReported(.tasked)),
          report("implemented", .stateReported(.implemented)),
        ]
      _ = await collector.wait {
        $0.filter { if case .observation = $0 { true } else { false } }.count >= expected.count
      }
      try? await Task.sleep(for: .milliseconds(300))
      await updater.stop()
      let observations = collector.timed.filter {
        if case .observation = $0.update { return true }
        return false
      }
      #expect(observations.map(\.update) == expected, "\(name)")
      #expect(!collector.updates.contains { self.isRestarting($0) }, "\(name)")
      // The state after the gap comes with the snapshot (line 4 or 5), not with an ignored line.
      if observations.count == expected.count {
        // The fake sleeps 0.3 s before each line: the ignored line exists 0.9 s after `begun` at the
        // earliest, the snapshot (line 4) 1.2 s. Anchored on `begun`, not on another arrival.
        let last = observations[observations.count - 1].at - begun
        #expect(last >= .milliseconds(1200), "\(name)")
      }
    }
  }

  // MARK: The ai-dev in use changes (spec 002 US3, T040)

  @Test("aiDevChanged stops the running process and starts again with the manual ai-dev")
  func aiDevChangedRestarts() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("approval-live", droppingFinalStop: true)
    let (updater, client) = harness.updaterAndClient()
    let collector = Collector(updater.updates)
    await updater.setProject(harness.project.path)
    _ = await collector.wait { $0.contains(.mode(.live)) }
    let firstPIDs = harness.registry.identifiers
    #expect(!firstPIDs.isEmpty)
    let copy = try harness.manualCopy()
    await client.setManualPath(copy.path)
    // Only the manual copy can start now.
    try FileManager.default.removeItem(at: harness.installed)
    let afterCall = collector.updates.count
    await updater.aiDevChanged()
    let manual = LiveUpdate.inUse(
      AIDevInUse(path: copy.path, version: "v0.5.2", source: .manual(path: copy.path), usable: true)
    )
    let later = await collector.wait {
      let tail = $0.dropFirst(afterCall)
      return tail.contains(manual) && tail.contains(.mode(.live))
    }.dropFirst(afterCall)
    #expect(later.contains(manual))
    #expect(later.contains(.mode(.live)))
    #expect(firstPIDs.allSatisfy { !isRunning($0) })
    #expect(
      harness.runs.filter { $0 == Self.argv }
        .count == 2)
    await updater.stop()
  }

  @Test("aiDevChanged leaves notRetried")
  func aiDevChangedLeavesNotRetried() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("project-gone")
    let (updater, client) = harness.updaterAndClient(hold: false, timing: Self.failureTiming())
    let collector = Collector(updater.updates)
    let gone = LiveUpdate.mode(.notRetried(.projectGone))
    await updater.setProject(harness.project.path)
    _ = await collector.wait { $0.contains(gone) }
    await client.setManualPath(try harness.manualCopy().path)
    await updater.aiDevChanged()
    _ = await collector.wait { $0.filter { $0 == gone }.count >= 2 }
    #expect(collector.updates.filter { $0 == .mode(.starting) }.count == 2)
    await updater.stop()
  }

  // MARK: Code review G9 (2026-12-07)

  @Test("overlapping project changes and retries leave exactly one live process (G9 finding 1)")
  func overlappingRestarts() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("approval-live", droppingFinalStop: true)
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await withTaskGroup(of: Void.self) { group in
      for index in 0..<30 {
        group.addTask {
          switch index % 3 {
          case 0: await updater.setProject(harness.project.path)
          case 1: await updater.setProject(harness.otherProject.path)
          default: await updater.retryNow()
          }
        }
      }
    }
    await updater.setProject(harness.project.path)
    // The last process is live once a `live` follows the last `starting`; its snapshot observation
    // may come after it, so `last == live` alone could wait the full 10 s.
    _ = await collector.wait {
      ($0.lastIndex(of: .mode(.live)) ?? -1) > ($0.lastIndex(of: .mode(.starting)) ?? .max)
    }
    try? await Task.sleep(for: .seconds(1))
    let watchers = harness.registry.identifiers.filter { isRunning($0) }
    #expect(watchers.count == 1, "\(watchers)")
    await updater.stop()
  }
}

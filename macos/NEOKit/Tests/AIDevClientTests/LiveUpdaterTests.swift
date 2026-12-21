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
    var bin: URL { root.appending(path: "bin") }
    var log: URL { root.appending(path: "argv.log") }
    var installed: URL { bin.appending(path: "ai-dev") }

    init() throws {
      root = try TestSupport.temporaryDirectory("neo-live")
      cases = try TestSupport.watchCasesDirectory()
      try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
      try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
      try FileManager.default.copyItem(at: TestSupport.fake, to: installed)
    }

    func stage(
      _ name: String, as featureID: String = "implemented", droppingFinalStop: Bool = false
    )
      throws
    {
      try TestSupport.stageWatchCase(
        TestSupport.syntheticWatchCases.appending(path: name), as: featureID, in: cases,
        droppingFinalStop: droppingFinalStop)
    }

    func stageReal(_ name: String, as featureID: String, droppingFinalStop: Bool = false) throws {
      try TestSupport.stageWatchCase(
        TestSupport.realWatchCases.appending(path: name), as: featureID, in: cases,
        droppingFinalStop: droppingFinalStop)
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
        runner: ProcessRunner(timeout: .seconds(5), registry: registry),
        locator: AIDevLocator(searchPath: bin.path, homeDirectory: root.path, fixedDirectories: []),
        environment: TestSupport.fakeEnvironment(
          versionCase: versionCase, argvLog: log, watchHelpCase: watchHelpCase, watchCases: cases,
          lineDelay: lineDelay, watchHold: hold))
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

    func target(_ id: String) -> ObservationTarget {
      ObservationTarget(projectPath: project.path, featureID: id)
    }

    var runs: [[String]] { TestSupport.runs(in: log) }

    func cleanUp() {
      registry.terminateAll()
      TestSupport.cleanUp(root)
      TestSupport.cleanUp(cases)
    }
  }

  private func report(_ id: String, _ outcome: WorkflowStateReport.Outcome) -> LiveUpdate {
    .observation(
      .queried(
        featureID: id,
        FeatureReads(state: .report(WorkflowStateReport(featureID: id, outcome: outcome)))),
      target: Self.anyProject(id))
  }

  /// The target `stateOnly` gives every observation, whose project is a temporary folder.
  private static func anyProject(_ id: String) -> ObservationTarget {
    ObservationTarget(projectPath: nil, featureID: id)
  }

  private func inUse(_ harness: Harness) -> LiveUpdate {
    .inUse(
      AIDevInUse(path: harness.installed.path, version: "v0.5.2", source: .automatic, usable: true))
  }

  /// An update with its observation's `next` and `environment` left out, so spec 002's tests compare
  /// only the workflow state (spec 004 adds the other two; `raw` keeps them, and the target).
  private static func stateOnly(_ update: LiveUpdate) -> LiveUpdate {
    guard case .observation(.queried(let id, let reads), _) = update else { return update }
    return .observation(
      .queried(featureID: id, FeatureReads(state: reads.state)), target: anyProject(id))
  }

  /// Collects updates, with the time each arrived, until `count` arrived or `limit` passed.
  /// `updates` and `timed` hold only the workflow state of each observation; `raw` holds all of it.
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

    func wait(for count: Int, within limit: Duration = .seconds(10)) async -> [LiveUpdate] {
      let deadline = ContinuousClock.now + limit
      while ContinuousClock.now < deadline, updates.count < count {
        try? await Task.sleep(for: .milliseconds(20))
      }
      return updates
    }

    func wait(
      within limit: Duration = .seconds(10), until condition: ([LiveUpdate]) -> Bool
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
    try harness.stageReal("approval-live", as: "implemented", droppingFinalStop: true)
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setTarget(harness.target("implemented"))
    let updates = await collector.wait(for: 6)
    // Spec 004 T031: the recorded approval comes just before its observation.
    #expect(
      Array(updates.prefix(6)) == [
        inUse(harness),
        .mode(.starting),
        report("implemented", .stateReported(.implemented)),
        .mode(.live),
        .recordedApproval(target: harness.target("implemented")),
        report("implemented", .stateReported(.approved)),
      ])
    // No workflow state read while live.
    #expect(!harness.runs.contains { $0.first == "workflow" })
    await updater.stop()
  }

  @Test("next-step-changed: observations carry the next step and environment (spec 004 T018)")
  func nextStepChanged() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("next-step-changed", as: "planned")
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setTarget(harness.target("planned"))
    _ = await collector.wait { updates in
      updates.filter {
        if case .observation = $0 { return true }
        return false
      }.count >= 3
    }
    let reads: [FeatureReads] = collector.raw.compactMap {
      if case .observation(.queried(_, let reads), _) = $0 { return reads }
      return nil
    }
    #expect(reads.count == 3)
    #expect(
      reads.first?.next
        == .report(
          NextStepReport(
            featureID: "planned", outcome: .stepRecommended(state: .specified, activity: "plan"))))
    #expect(
      reads.last?.next
        == .report(
          NextStepReport(
            featureID: "planned", outcome: .stepRecommended(state: .planned, activity: "tasks"))))
    #expect(
      reads.last?.state
        == .report(WorkflowStateReport(featureID: "planned", outcome: .stateReported(.planned))))
    guard case .report(let environment) = reads.last?.environment else {
      Issue.record("no environment")
      await updater.stop()
      return
    }
    #expect(environment.ready)
    await updater.stop()
  }

  @Test("environment-changed: Reposo, then Indispuesta naming Git, then Reposo (spec 004 T025)")
  func environmentChanged() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("environment-changed", as: "approved")
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setTarget(harness.target("approved"))
    let observations: ([LiveUpdate]) -> [ObservationResult] = { updates in
      updates.compactMap {
        if case .observation(let observation, _) = $0 { return observation }
        return nil
      }
    }
    _ = await collector.wait { observations($0).count >= 3 }
    let now = ContinuousClock.now
    let states = observations(collector.raw).map {
      StateEngine.status(for: EngineInputs(observation: $0, now: now))
    }
    #expect(states.map(\.state) == [.idle, .unwell, .idle])
    #expect(states.dropFirst().first?.detail == .unwell(checkName: "Git"))
    await updater.stop()
  }

  /// The `.recordedApproval` updates and the observation right after each.
  private func approvals(in updates: [LiveUpdate]) -> [(ObservationTarget, LiveUpdate?)] {
    updates.enumerated().compactMap { index, update in
      guard case .recordedApproval(let target) = update else { return nil }
      return (target, updates.indices.contains(index + 1) ? updates[index + 1] : nil)
    }
  }

  @Test(
    "approval-live yields recordedApproval just before the approved observation (spec 004 T030)")
  func recordedApproval() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("approval-live", as: "implemented", droppingFinalStop: true)
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setTarget(harness.target("implemented"))
    let updates = await collector.wait { !approvals(in: $0).isEmpty && $0.count >= 7 }
    let found = approvals(in: updates)
    #expect(found.count == 1)
    #expect(found.first?.0 == harness.target("implemented"))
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
    await updater.setTarget(harness.target("implemented"))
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
    await updater.setTarget(harness.target("implemented"))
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

  @Test("other-feature publishes only the snapshot observation")
  func otherFeature() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("other-feature")
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setTarget(harness.target("implemented"))
    _ = await collector.wait(for: 4)
    try? await Task.sleep(for: .milliseconds(500))
    let observations = collector.updates.filter {
      if case .observation = $0 { return true }
      return false
    }
    #expect(observations == [report("implemented", .stateReported(.implemented))])
    await updater.stop()
  }

  @Test("the live argv is watch --format json --feature <id>, also for --help")
  func liveArgv() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("snapshot-option-like-id", as: "--help")
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setTarget(harness.target("--help"))
    let updates = await collector.wait(for: 4)
    #expect(updates.contains(report("--help", .featureUnknown)))
    #expect(harness.runs.contains(["watch", "--format", "json", "--feature", "--help"]))
    await updater.stop()
  }

  @Test("a new target stops the first process; nothing of the old one is published after the call")
  func newTarget() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("approval-without-gate")
    try harness.stage("other-feature", as: "planned")
    let updater = harness.updater(lineDelay: "0.5")
    let collector = Collector(updater.updates)
    await updater.setTarget(harness.target("implemented"))
    _ = await collector.wait { $0.contains(report("implemented", .stateReported(.implemented))) }
    let firstPIDs = harness.registry.identifiers
    await updater.setTarget(harness.target("planned"))
    _ = await collector.wait { $0.contains(report("planned", .featureUnknown)) }
    try? await Task.sleep(for: .seconds(1))
    // The boundary is the second `starting`, published before the call returns. The number of updates
    // collected at that moment is not one: on a slow runner the collector is behind the stream, and
    // updates published before the call are still on their way (CI flake on dev after PR #16).
    let updates = collector.updates
    let starts = updates.indices.filter { updates[$0] == .mode(.starting) }
    try #require(starts.count == 2)
    let later = updates[starts[1]...]
    #expect(
      !later.contains {
        if case .observation(.queried(let id, _), _) = $0 { return id == "implemented" }
        return false
      })
    #expect(firstPIDs.allSatisfy { !isRunning($0) })
    // Each observation carries the target its process was started for, so a late one can be told
    // apart, also when only the project differs.
    let targets = collector.raw.compactMap { update -> ObservationTarget? in
      if case .observation(_, let target) = update { return target }
      return nil
    }
    #expect(targets.first == harness.target("implemented"))
    #expect(targets.last == harness.target("planned"))
    await updater.stop()
  }

  @Test("stop() leaves no fake process running")
  func stopLeavesNothing() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("approval-without-gate")
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await updater.setTarget(harness.target("implemented"))
    _ = await collector.wait { $0.contains(.mode(.live)) }
    let pids = harness.registry.identifiers
    #expect(pids.count == 1)
    await updater.stop()
    let deadline = ContinuousClock.now + .seconds(3)
    while ContinuousClock.now < deadline, pids.contains(where: isRunning) {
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
    await updater.setTarget(harness.target("implemented"))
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
    await updater.setTarget(harness.target("implemented"))
    let updates = await collector.wait { $0.contains(.mode(.off)) }
    #expect(updates.contains(.mode(.off)))
    await updater.setTarget(ObservationTarget(projectPath: nil, featureID: nil))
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
      if case .queried(_, let reads) = observation, case .report = reads.state { return true }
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
    if let real { try harness.stageReal(real, as: "implemented") }
    if let output { try TestSupport.writeWatchCase(output, as: "implemented", in: harness.cases) }
    let updater = harness.updater(hold: hold, timing: Self.failureTiming())
    let collector = Collector(updater.updates)
    let begun = ContinuousClock.now
    await updater.setTarget(harness.target("implemented"))
    let updates = await collector.wait(within: .seconds(10)) {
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
      harness.runs.filter { $0 == ["watch", "--format", "json", "--feature", "implemented"] }.count
        >= 3, "\(label)")
  }

  @Test(
    "an ending that is a failure restarts after a growing backoff",
    arguments: ["other-feature", "not-json", "other-schema", "no-snapshot-first", "internal-error"])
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
    await updater.setTarget(harness.target("implemented"))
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

  @Test("project_gone is not retried until retryNow or setTarget")
  func projectGone() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stage("project-gone")
    let updater = harness.updater(hold: false, timing: Self.failureTiming())
    let collector = Collector(updater.updates)
    let gone = LiveUpdate.mode(.notRetried(.projectGone))
    await updater.setTarget(harness.target("implemented"))
    _ = await collector.wait { $0.contains(gone) }
    let starts = { collector.updates.filter { $0 == .mode(.starting) }.count }
    #expect(starts() == 1)
    // No restart within 10 × the initial backoff.
    try? await Task.sleep(for: .seconds(1))
    #expect(starts() == 1)
    await updater.retryNow()
    _ = await collector.wait { $0.filter { $0 == gone }.count >= 2 }
    #expect(starts() == 2)
    await updater.setTarget(harness.target("implemented"))
    _ = await collector.wait { $0.filter { $0 == gone }.count >= 3 }
    #expect(starts() == 3)
    await updater.stop()
  }

  @Test("exit 2 with no line (an id ai-dev rejects) is not retried until retryNow")
  func rejected() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    let updater = harness.updater(hold: false, timing: Self.failureTiming())
    let collector = Collector(updater.updates)
    let rejected = LiveUpdate.mode(.notRetried(.rejected))
    await updater.setTarget(harness.target(".."))
    _ = await collector.wait { $0.contains(rejected) }
    #expect(collector.updates.contains(rejected))
    try? await Task.sleep(for: .seconds(1))
    #expect(collector.updates.filter { $0 == .mode(.starting) }.count == 1)
    await updater.retryNow()
    _ = await collector.wait { $0.filter { $0 == rejected }.count >= 2 }
    #expect(collector.updates.filter { $0 == .mode(.starting) }.count == 2)
    #expect(harness.runs.contains(["watch", "--format", "json", "--feature", ".."]))
    await updater.stop()
  }

  @Test("a stall restarts after the injected stall time")
  func stall() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("snapshot-implemented", as: "implemented")
    let updater = harness.updater(hold: true, timing: Self.failureTiming(stall: .milliseconds(400)))
    let collector = Collector(updater.updates)
    let begun = ContinuousClock.now
    await updater.setTarget(harness.target("implemented"))
    let updates = await collector.wait { $0.filter { self.isRestarting($0) }.count >= 2 }
    await updater.stop()
    #expect(updates.compactMap { attempt($0) }.prefix(2) == [1, 2])
    let live = collector.timed.first { $0.update == .mode(.live) }?.at
    let failed = collector.timed.first { isRestarting($0.update) }?.at
    if let live, let failed {
      // The stall timer starts after `begun`, so its restart cannot arrive sooner than 400 ms after
      // it, however late the collector receives `live`.
      #expect(failed - begun >= .milliseconds(400))
      #expect(failed - live < .seconds(3))
    } else {
      Issue.record("no live or no restart: \(updates)")
    }
  }

  @Test("a session that ran longer than resetAfter resets the next delay")
  func resetAfterLongSession() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("snapshot-implemented", as: "implemented")
    let updater = harness.updater(
      hold: true,
      timing: Self.failureTiming(stall: .milliseconds(500), resetAfter: .milliseconds(300)))
    let collector = Collector(updater.updates)
    await updater.setTarget(harness.target("implemented"))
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
    await updater.setTarget(harness.target("implemented"))
    let updates = await collector.wait(within: .seconds(5)) {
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
      await updater.setTarget(harness.target("implemented"))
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
      _ = await collector.wait(within: .seconds(5)) {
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
    try harness.stageReal("approval-live", as: "implemented", droppingFinalStop: true)
    let (updater, client) = harness.updaterAndClient()
    let collector = Collector(updater.updates)
    await updater.setTarget(harness.target("implemented"))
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
      harness.runs.filter { $0 == ["watch", "--format", "json", "--feature", "implemented"] }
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
    await updater.setTarget(harness.target("implemented"))
    _ = await collector.wait { $0.contains(gone) }
    await client.setManualPath(try harness.manualCopy().path)
    await updater.aiDevChanged()
    _ = await collector.wait { $0.filter { $0 == gone }.count >= 2 }
    #expect(collector.updates.filter { $0 == .mode(.starting) }.count == 2)
    await updater.stop()
  }

  // MARK: Code review G9 (2026-12-07)

  @Test("overlapping target changes and retries leave exactly one live process (G9 finding 1)")
  func overlappingRestarts() async throws {
    let harness = try Harness()
    defer { harness.cleanUp() }
    try harness.stageReal("approval-live", as: "implemented", droppingFinalStop: true)
    try harness.stageReal("approval-live", as: "planned", droppingFinalStop: true)
    let updater = harness.updater()
    let collector = Collector(updater.updates)
    await withTaskGroup(of: Void.self) { group in
      for index in 0..<30 {
        group.addTask {
          switch index % 3 {
          case 0: await updater.setTarget(harness.target("implemented"))
          case 1: await updater.setTarget(harness.target("planned"))
          default: await updater.retryNow()
          }
        }
      }
    }
    await updater.setTarget(harness.target("implemented"))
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

import Foundation
import Testing

@testable import AIDevClient

/// Spec 002 research W3, data-model.md (*StreamingProcess*), against the fake ai-dev.
struct StreamingProcessTests {
  private static let liveArguments = ["watch", "--format", "json", "--feature", "implemented"]

  /// A working directory, a per-test watch cases directory and an argv log.
  private struct Setup {
    let root: URL
    let cases: URL
    var workingDirectory: URL { root.appending(path: "work") }
    var log: URL { root.appending(path: "argv.log") }
    let registry = ChildProcessRegistry()

    init() throws {
      root = try TestSupport.temporaryDirectory("neo-stream")
      cases = try TestSupport.watchCasesDirectory()
      try FileManager.default.createDirectory(
        at: workingDirectory, withIntermediateDirectories: true)
    }

    func environment(lineDelay: String? = nil, hold: Bool = false) -> [String: String] {
      TestSupport.fakeEnvironment(
        argvLog: log, watchCases: cases, lineDelay: lineDelay, watchHold: hold)
    }

    func cleanUp() {
      TestSupport.cleanUp(root)
      TestSupport.cleanUp(cases)
    }
  }

  private func collect(_ stream: AsyncStream<StreamEvent>) async -> [StreamEvent] {
    var events: [StreamEvent] = []
    for await event in stream { events.append(event) }
    return events
  }

  private func expectedLines(_ caseDirectory: URL) throws -> [StreamEvent] {
    let output = try Data(contentsOf: caseDirectory.appending(path: "stdout"))
    var lines = output.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
    if lines.last?.isEmpty == true { lines.removeLast() }
    return lines.map { .line(Data($0)) }
  }

  private func isRunning(_ pid: pid_t) -> Bool { kill(pid, 0) == 0 }

  /// Waits up to `limit` for `condition`.
  private func eventually(
    within limit: Duration = .seconds(20), _ condition: () -> Bool
  ) async -> Bool {
    let deadline = ContinuousClock.now + limit
    while ContinuousClock.now < deadline {
      if condition() { return true }
      try? await Task.sleep(for: .milliseconds(20))
    }
    return condition()
  }

  @Test("each line arrives without its newline, in order, then the exit code last")
  func linesInOrder() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let source = TestSupport.syntheticWatchCases.appending(path: "seq-gap")
    try TestSupport.stageWatchCase(source, as: "implemented", in: setup.cases)
    let process = StreamingProcess(registry: setup.registry)
    let stream = try #require(
      await process.start(
        executable: TestSupport.fake, arguments: Self.liveArguments,
        currentDirectory: setup.workingDirectory, environment: setup.environment()))
    let events = await collect(stream)
    #expect(events == (try expectedLines(source)) + [.exited(0)])
    // The argv log shows exactly the five elements.
    #expect(TestSupport.runs(in: setup.log) == [Self.liveArguments])
    // The working directory is unchanged and empty.
    #expect(try TestSupport.listing(setup.workingDirectory).isEmpty)
    #expect(setup.registry.identifiers.isEmpty)
  }

  @Test("a non-zero exit code is delivered")
  func exitCode() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let source = TestSupport.syntheticWatchCases.appending(path: "project-gone")
    try TestSupport.stageWatchCase(source, as: "implemented", in: setup.cases)
    let process = StreamingProcess(registry: setup.registry)
    let stream = try #require(
      await process.start(
        executable: TestSupport.fake, arguments: Self.liveArguments,
        currentDirectory: setup.workingDirectory, environment: setup.environment()))
    #expect(await collect(stream) == (try expectedLines(source)) + [.exited(1)])
  }

  @Test("standard input is /dev/null: a child reading it gets end of file at once")
  func standardInput() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let process = StreamingProcess(registry: setup.registry)
    let stream = try #require(
      await process.start(
        executable: URL(fileURLWithPath: "/bin/cat"), arguments: [],
        currentDirectory: setup.workingDirectory, environment: nil))
    // `cat` exits 0 only at end of file. If it waited for input, the watchdog would end it with
    // SIGTERM, which is another exit code; no elapsed time is needed.
    let watchdog = Task {
      try await Task.sleep(for: .seconds(20))
      await process.stop()
    }
    #expect(await collect(stream) == [.exited(0)])
    watchdog.cancel()
  }

  @Test("a line over the cap gives lineTooLong, then the exit; no partial line is delivered")
  func lineTooLong() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let first = Data(#"{"schema_version":"ai-dev.watch/v1","seq":1}"#.utf8)
    var output = first + Data("\n".utf8)
    output += Data(repeating: UInt8(ascii: "x"), count: 4096) + Data("\n".utf8)
    output += Data("after\n".utf8)
    try TestSupport.writeWatchCase(output, as: "implemented", in: setup.cases)
    let process = StreamingProcess(
      lineLimit: 1024, killGrace: .milliseconds(200), registry: setup.registry)
    let stream = try #require(
      await process.start(
        executable: TestSupport.fake, arguments: Self.liveArguments,
        currentDirectory: setup.workingDirectory, environment: setup.environment(hold: true)))
    let pid = try #require(await process.processIdentifier)
    let events = await collect(stream)
    #expect(events.first == .line(first))
    #expect(events.dropFirst().first == .lineTooLong)
    #expect(events.count == 3)
    if case .exited = events.last {} else { Issue.record("expected exited last: \(events)") }
    #expect(await eventually { !isRunning(pid) })
    #expect(setup.registry.identifiers.isEmpty)
  }

  @Test("the default cap is 1 MiB")
  func defaultCap() async {
    #expect(await StreamingProcess().lineLimit == 1024 * 1024)
  }

  @Test("stop() sends SIGTERM; a held fake answers watch_stopped signal and exits 0")
  func stopHeld() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let source = TestSupport.syntheticWatchCases.appending(path: "approval-without-gate")
    try TestSupport.stageWatchCase(source, as: "implemented", in: setup.cases)
    let process = StreamingProcess(registry: setup.registry)
    let stream = try #require(
      await process.start(
        executable: TestSupport.fake, arguments: Self.liveArguments,
        currentDirectory: setup.workingDirectory, environment: setup.environment(hold: true)))
    let pid = try #require(await process.processIdentifier)
    #expect(setup.registry.identifiers == [pid])
    var events: [StreamEvent] = []
    for await event in stream {
      events.append(event)
      if events.count == 2 { await process.stop() }
    }
    #expect(events.count == 4)
    let stop = try #require(
      {
        if case .line(let data) = events[2] { return String(decoding: data, as: UTF8.self) }
        return nil
      }())
    #expect(stop.contains(#""type":"watch_stopped""#))
    #expect(stop.contains(#""reason":"signal""#))
    #expect(stop.contains(#""seq":3"#))
    #expect(events.last == .exited(0))
    #expect(!isRunning(pid))
    #expect(setup.registry.identifiers.isEmpty)
  }

  @Test("a child that ignores SIGTERM is killed after the grace")
  func killAfterGrace() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let process = StreamingProcess(killGrace: .milliseconds(300), registry: setup.registry)
    let stream = try #require(
      await process.start(
        executable: TestSupport.ignoreTerm, arguments: [],
        currentDirectory: setup.workingDirectory, environment: nil))
    let pid = try #require(await process.processIdentifier)
    var events: [StreamEvent] = []
    let start = ContinuousClock.now
    // Without NEO's SIGKILL the child would never end. The watchdog ends it past the limit below, so the
    // test fails instead of hanging.
    let watchdog = Task {
      try await Task.sleep(for: .seconds(20))
      kill(pid, SIGKILL)
    }
    var stoppedAt: ContinuousClock.Instant?
    for await event in stream {
      events.append(event)
      // Stop only after the helper printed its line, so its SIGTERM trap is in place.
      if events.count == 1 {
        stoppedAt = .now
        await process.stop()
      }
    }
    watchdog.cancel()
    #expect(events.first == .line(Data("ignoring SIGTERM".utf8)))
    #expect(events.last == .exited(128 + SIGKILL))
    let stopped = try #require(stoppedAt)
    #expect(ContinuousClock.now - stopped >= .milliseconds(250))
    #expect(ContinuousClock.now - start < .seconds(20))
    #expect(await eventually { !isRunning(pid) })
  }

  @Test("an unterminated last line is never delivered")
  func unterminatedLastLine() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let output = Data("first\nsecond\nno-newline".utf8)
    try TestSupport.writeWatchCase(output, as: "implemented", in: setup.cases)
    let process = StreamingProcess(registry: setup.registry)
    let stream = try #require(
      await process.start(
        executable: TestSupport.fake, arguments: Self.liveArguments,
        currentDirectory: setup.workingDirectory, environment: setup.environment()))
    #expect(
      await collect(stream) == [.line(Data("first".utf8)), .line(Data("second".utf8)), .exited(0)])
  }

  @Test("lines are delivered as they are printed, not when the child exits")
  func incremental() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let source = TestSupport.syntheticWatchCases.appending(path: "seq-gap")
    try TestSupport.stageWatchCase(source, as: "implemented", in: setup.cases)
    let process = StreamingProcess(registry: setup.registry)
    // With hold the child keeps running after its last line until it is stopped, so receiving every
    // line before this test stops it proves they arrive as printed. Comparing arrival times instead
    // failed on a busy CI runner, which can read the first line late.
    let stream = try #require(
      await process.start(
        executable: TestSupport.fake, arguments: Self.liveArguments,
        currentDirectory: setup.workingDirectory,
        environment: setup.environment(lineDelay: "0.2", hold: true)))
    let start = ContinuousClock.now
    // Only so a broken stream cannot hang the test; the lines come within about 1 s.
    let watchdog = Task {
      try? await Task.sleep(for: .seconds(30))
      await process.stop()
    }
    var lines: [StreamEvent] = []
    var allLinesAt: Duration?
    for await event in stream {
      guard case .line = event else { continue }
      lines.append(event)
      if lines.count == 4 {
        allLinesAt = ContinuousClock.now - start
        await process.stop()
      }
    }
    watchdog.cancel()
    #expect(Array(lines.prefix(4)) == (try expectedLines(source)))
    let arrival = try #require(allLinesAt)
    #expect(arrival < .seconds(20), "the lines came only after the watchdog stopped the child")
  }

  @Test("stop() before start() makes start return nil and spawn no child (G9 finding 1 race)")
  func stopBeforeStart() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let source = TestSupport.syntheticWatchCases.appending(path: "approval-without-gate")
    try TestSupport.stageWatchCase(source, as: "implemented", in: setup.cases)
    let process = StreamingProcess(registry: setup.registry)
    await process.stop()
    #expect(
      await process.start(
        executable: TestSupport.fake, arguments: Self.liveArguments,
        currentDirectory: setup.workingDirectory, environment: setup.environment(hold: true))
        == nil)
    #expect(await process.processIdentifier == nil)
    #expect(setup.registry.identifiers.isEmpty)
    #expect(TestSupport.runs(in: setup.log).isEmpty)
  }

  @Test("a process that was stopped never starts again")
  func noStartAfterStop() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let source = TestSupport.syntheticWatchCases.appending(path: "approval-without-gate")
    try TestSupport.stageWatchCase(source, as: "implemented", in: setup.cases)
    let process = StreamingProcess(registry: setup.registry)
    let stream = try #require(
      await process.start(
        executable: TestSupport.fake, arguments: Self.liveArguments,
        currentDirectory: setup.workingDirectory, environment: setup.environment(hold: true)))
    let pid = try #require(await process.processIdentifier)
    await process.stop()
    // Exit 0 or 128 + SIGTERM, depending on whether the fake had set its trap yet.
    let last = await collect(stream).last
    #expect(last == .exited(0) || last == .exited(128 + SIGTERM))
    #expect(
      await process.start(
        executable: TestSupport.fake, arguments: Self.liveArguments,
        currentDirectory: setup.workingDirectory, environment: setup.environment(hold: true))
        == nil)
    // Still the first child: the refused start launched none.
    #expect(await process.processIdentifier == pid)
    #expect(setup.registry.identifiers.isEmpty)
  }

  @Test("a path that cannot run makes start return nil")
  func launchFailure() async throws {
    let setup = try Setup()
    defer { setup.cleanUp() }
    let process = StreamingProcess(registry: setup.registry)
    let notExecutable = setup.root.appending(path: "not-executable")
    try Data("not a program\n".utf8).write(to: notExecutable)
    #expect(
      await process.start(
        executable: notExecutable, arguments: [], currentDirectory: setup.workingDirectory,
        environment: nil) == nil)
    #expect(
      await process.start(
        executable: setup.root.appending(path: "missing"), arguments: [],
        currentDirectory: setup.workingDirectory, environment: nil) == nil)
    #expect(setup.registry.identifiers.isEmpty)
  }
}

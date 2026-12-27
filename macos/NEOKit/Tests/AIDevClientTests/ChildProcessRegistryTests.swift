import Foundation
import Testing

@testable import AIDevClient

/// Spec 002 research W10, data-model.md (*ChildProcessRegistry*). Every test uses its own registry,
/// never `shared`, so parallel tests never end each other's processes.
struct ChildProcessRegistryTests {
  private func isRunning(_ pid: pid_t) -> Bool { kill(pid, 0) == 0 }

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

  /// Starts a held fake `watch` and waits for its first line, so its SIGTERM trap is in place.
  private func startHeld(
    _ registry: ChildProcessRegistry, cases: URL, directory: URL
  ) async throws -> (StreamingProcess, AsyncStream<StreamEvent>.Iterator, pid_t) {
    let process = StreamingProcess(registry: registry)
    let stream = try #require(
      await process.start(
        executable: TestSupport.fake,
        arguments: ["watch", "--format", "json", "--feature", "implemented"],
        currentDirectory: directory,
        environment: TestSupport.fakeEnvironment(watchCases: cases, watchHold: true)))
    var iterator = stream.makeAsyncIterator()
    _ = await iterator.next()
    let pid = try #require(await process.processIdentifier)
    return (process, iterator, pid)
  }

  @Test("terminateAll returns at once and every registered child exits")
  func terminateAll() async throws {
    let registry = ChildProcessRegistry()
    let directory = try TestSupport.temporaryDirectory("neo-registry")
    let cases = try TestSupport.watchCasesDirectory()
    defer {
      TestSupport.cleanUp(directory)
      TestSupport.cleanUp(cases)
    }
    try TestSupport.stageWatchCase(
      TestSupport.syntheticWatchCases.appending(path: "approval-without-gate"), as: "implemented",
      in: cases)
    let (first, firstLines, firstPID) = try await startHeld(
      registry, cases: cases, directory: directory)
    let (second, secondLines, secondPID) = try await startHeld(
      registry, cases: cases, directory: directory)
    #expect(registry.identifiers == [firstPID, secondPID])

    let start = ContinuousClock.now
    registry.terminateAll()
    // It only signals and does not wait; 500 ms leaves room for a busy CI runner to preempt it.
    #expect(ContinuousClock.now - start < .milliseconds(500))
    // A held fake never exits by itself, so the wait only has to outlast a busy CI runner.
    #expect(await eventually { !isRunning(firstPID) && !isRunning(secondPID) })
    #expect(await eventually { registry.identifiers.isEmpty })
    _ = (first, second, firstLines, secondLines)
  }

  @Test("register and unregister keep the set; terminateAll on an empty registry does nothing")
  func registerUnregister() {
    let registry = ChildProcessRegistry()
    registry.terminateAll()
    #expect(registry.identifiers.isEmpty)
    // Identifiers that are not real children: unregister them before terminateAll could signal them.
    registry.register(999_991)
    registry.register(999_992)
    #expect(registry.identifiers == [999_991, 999_992])
    registry.unregister(999_991)
    #expect(registry.identifiers == [999_992])
    registry.unregister(999_992)
    registry.unregister(999_993)
    #expect(registry.identifiers.isEmpty)
    registry.terminateAll()
  }

  @Test("a ProcessRunner child is registered while it runs, unregistered at the end")
  func processRunnerRegisters() async throws {
    let registry = ChildProcessRegistry()
    let directory = try TestSupport.temporaryDirectory("neo-registry")
    defer { TestSupport.cleanUp(directory) }
    let runner = ProcessRunner(timeout: .seconds(10), registry: registry)
    let run = Task {
      await runner.run(
        executable: TestSupport.fake, arguments: ["version", "--format", "json"],
        currentDirectory: directory, environment: TestSupport.fakeEnvironment(delay: "0.5"))
    }
    #expect(await eventually { registry.identifiers.count == 1 })
    let result = await run.value
    if case .completed(let exitCode, _, _) = result {
      #expect(exitCode == 0)
    } else {
      Issue.record("expected completed: \(result)")
    }
    #expect(registry.identifiers.isEmpty)
  }

  @Test("terminateAll ends a running ProcessRunner child")
  func processRunnerTerminated() async throws {
    let registry = ChildProcessRegistry()
    let directory = try TestSupport.temporaryDirectory("neo-registry")
    defer { TestSupport.cleanUp(directory) }
    let runner = ProcessRunner(timeout: .seconds(30), registry: registry)
    let run = Task {
      await runner.run(
        executable: TestSupport.fake, arguments: ["version", "--format", "json"],
        currentDirectory: directory, environment: TestSupport.fakeEnvironment(delay: "30"))
    }
    #expect(await eventually { registry.identifiers.count == 1 })
    let pid = try #require(registry.identifiers.first)
    let start = ContinuousClock.now
    registry.terminateAll()
    _ = await run.value
    // At most about 1 s, draining the pipes an orphaned `sleep` may hold; waiting for it takes 30 s.
    #expect(ContinuousClock.now - start < .seconds(20))
    #expect(!isRunning(pid))
    #expect(registry.identifiers.isEmpty)
  }
}

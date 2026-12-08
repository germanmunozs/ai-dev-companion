import Foundation
import Testing

@testable import AIDevClient

/// Research R7, data-model *ProcessResult*, contracts/ai-dev-consumption.md.
struct ProcessRunnerTests {
  private let fakeVersionArgs = ["version", "--format", "json"]

  @Test("argv reaches the child exactly, one element per argument")
  func argvExact() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let log = directory.appending(path: "argv.log")
    let ids = [
      "with space", "it's \"quoted\"", "..", "--format", "a\\b", "$HOME", "*", "ünï", "-x",
    ]
    let runner = ProcessRunner()
    for id in ids {
      _ = await runner.run(
        executable: TestSupport.fake,
        arguments: ["workflow", "state", "--format", "json", "--", id],
        currentDirectory: directory,
        environment: TestSupport.fakeEnvironment(argvLog: log))
    }
    #expect(
      TestSupport.runs(in: log) == ids.map { ["workflow", "state", "--format", "json", "--", $0] })
  }

  @Test("an argument with a newline reaches the child as one element")
  func argvNewline() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    // printf '%s|' "$@" shows the element boundaries without a shell building the command.
    let result = await ProcessRunner().run(
      executable: URL(fileURLWithPath: "/usr/bin/printf"),
      arguments: ["%s|", "a\nb", "c d"],
      currentDirectory: directory)
    #expect(
      result
        == .completed(exitCode: 0, standardOutput: Data("a\nb|c d|".utf8), standardError: Data()))
  }

  @Test("the working directory is the requested folder")
  func workingDirectory() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let result = await ProcessRunner().run(
      executable: URL(fileURLWithPath: "/bin/pwd"), arguments: [], currentDirectory: directory)
    #expect(
      result
        == .completed(
          exitCode: 0, standardOutput: Data((directory.path + "\n").utf8), standardError: Data()))
  }

  @Test("standard input is /dev/null")
  func standardInput() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let start = ContinuousClock.now
    let result = await ProcessRunner().run(
      executable: URL(fileURLWithPath: "/bin/cat"), arguments: [], currentDirectory: directory)
    #expect(result == .completed(exitCode: 0, standardOutput: Data(), standardError: Data()))
    #expect(ContinuousClock.now - start < .seconds(2))
  }

  @Test("the exit code and standard error are captured")
  func exitCodeAndStandardError() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let result = await ProcessRunner().run(
      executable: TestSupport.fake,
      arguments: ["workflow", "state", "--format", "json", "--", "usage-whitespace-id"],
      currentDirectory: directory,
      environment: TestSupport.fakeEnvironment())
    let expected = try Data(
      contentsOf: TestSupport.workflowCases.appending(path: "usage-whitespace-id/stderr"))
    #expect(result == .completed(exitCode: 2, standardOutput: Data(), standardError: expected))
  }

  @Test("a run past the timeout ends as timedOut, the child is gone, and the runner returns soon")
  func timeout() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let log = directory.appending(path: "argv.log")
    let runner = ProcessRunner(timeout: .milliseconds(500))
    let start = ContinuousClock.now
    let result = await runner.run(
      executable: TestSupport.fake,
      arguments: fakeVersionArgs,
      currentDirectory: directory,
      environment: TestSupport.fakeEnvironment(argvLog: log, delay: "30"))
    let elapsed = ContinuousClock.now - start
    #expect(result == .timedOut)
    // 0.5 s timeout + SIGTERM ends sh at once + at most 1 s draining the pipes the orphaned
    // `sleep` still holds: about 1.5 s, far from the fake's 30 s.
    #expect(elapsed < .seconds(4), "took \(elapsed)")
    #expect(await runner.lastProcessIdentifier.map { kill($0, 0) != 0 } == true)
  }

  /// Waits until `runner` reports a started process and returns its identifier.
  private func startedProcess(_ runner: ProcessRunner) async -> pid_t? {
    for _ in 0..<500 {
      if let pid = await runner.lastProcessIdentifier { return pid }
      try? await Task.sleep(for: .milliseconds(2))
    }
    return nil
  }

  @Test("a child that does not end on SIGTERM is killed after the grace period")
  func killAfterGrace() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let runner = ProcessRunner(timeout: .milliseconds(300), killGrace: .milliseconds(300))
    let start = ContinuousClock.now
    let run = Task {
      await runner.run(
        executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["30"],
        currentDirectory: directory)
    }
    // A stopped process keeps SIGTERM pending; only SIGKILL ends it.
    let pid = try #require(await startedProcess(runner))
    #expect(kill(pid, SIGSTOP) == 0)
    #expect(await run.value == .timedOut)
    #expect(ContinuousClock.now - start < .seconds(4))
    #expect(kill(pid, 0) != 0)
  }

  @Test("standard output over the cap ends as outputTooLarge")
  func outputCap() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let big = directory.appending(path: "big")
    try Data(repeating: 0x61, count: 2 * 1024 * 1024).write(to: big)
    let result = await ProcessRunner().run(
      executable: URL(fileURLWithPath: "/bin/cat"), arguments: [big.path],
      currentDirectory: directory)
    #expect(result == .outputTooLarge)
  }

  @Test("output exactly at the cap is accepted")
  func outputAtCap() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let file = directory.appending(path: "exact")
    try Data(repeating: 0x61, count: 1024 * 1024).write(to: file)
    let result = await ProcessRunner().run(
      executable: URL(fileURLWithPath: "/bin/cat"), arguments: [file.path],
      currentDirectory: directory)
    guard case .completed(let code, let output, _) = result else {
      Issue.record("\(result)")
      return
    }
    #expect(code == 0 && output.count == 1024 * 1024)
  }

  @Test("a signal the runner did not send is exit code 128 + signal number")
  func foreignSignal() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let runner = ProcessRunner()
    let run = Task {
      await runner.run(
        executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["30"],
        currentDirectory: directory)
    }
    let pid = try #require(await startedProcess(runner))
    #expect(kill(pid, SIGUSR1) == 0)
    #expect(
      await run.value
        == .completed(exitCode: 128 + SIGUSR1, standardOutput: Data(), standardError: Data()))
  }

  @Test("a missing or non-executable path ends as launchFailed")
  func launchFailed() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let plain = directory.appending(path: "not-executable")
    try "placeholder\n".write(to: plain, atomically: true, encoding: .utf8)
    let runner = ProcessRunner()
    #expect(
      await runner.run(
        executable: directory.appending(path: "missing"), arguments: [], currentDirectory: directory
      )
        == .launchFailed)
    #expect(
      await runner.run(executable: plain, arguments: [], currentDirectory: directory)
        == .launchFailed)
  }

  @Test("no file is created in the working directory")
  func noFileCreated() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    try "x".write(to: directory.appending(path: "existing"), atomically: true, encoding: .utf8)
    let before = try TestSupport.listing(directory)
    let runner = ProcessRunner()
    _ = await runner.run(
      executable: TestSupport.fake, arguments: fakeVersionArgs, currentDirectory: directory,
      environment: TestSupport.fakeEnvironment())
    _ = await runner.run(
      executable: TestSupport.fake,
      arguments: ["workflow", "state", "--format", "json", "--", "draft"],
      currentDirectory: directory, environment: TestSupport.fakeEnvironment())
    #expect(try TestSupport.listing(directory) == before)
  }
}

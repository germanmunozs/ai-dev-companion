import Foundation

/// What a long-lived child produced (spec 002 data-model.md, *StreamingProcess*).
public enum StreamEvent: Sendable, Equatable {
  /// One line of standard output, without its `\n`.
  case line(Data)
  /// A line over the cap; no line follows, and the child is being stopped.
  case lineTooLong
  /// The child exited; always the last event. A child ended by a signal has `128 + signal number`.
  case exited(Int32)
}

/// One run of a long-lived child such as `ai-dev watch` (spec 002 research W3): absolute executable,
/// exact argv, no shell, standard input `/dev/null`, standard output delivered line by line as it
/// arrives, no timeout. `ProcessRunner` cannot serve it: it collects output until exit, with a timeout.
public actor StreamingProcess {
  /// The longest accepted line, without its `\n`.
  public let lineLimit: Int
  /// Time between SIGTERM and SIGKILL in `stop()`.
  public let killGrace: Duration
  /// After the child exits, how long to wait for standard output to close (a grandchild may hold it).
  public let drainGrace: Duration
  /// How much of standard error is kept for the log.
  public static let standardErrorLimit = 4096

  private let registry: ChildProcessRegistry
  private var process: Process?
  private var output: Output?
  /// Set by `stop()`, even before any child started: a stopped `StreamingProcess` never starts one,
  /// so a `start` that runs after its owner already stopped it cannot leave an untracked child.
  private var stopRequested = false

  /// The running child's identifier, for the registry and tests.
  public var processIdentifier: pid_t? { process?.processIdentifier }

  /// The first 4 KiB of the last child's standard error, for the log.
  public var standardError: Data { output?.standardError ?? Data() }

  public init(
    lineLimit: Int = 1024 * 1024,
    killGrace: Duration = .seconds(2),
    drainGrace: Duration = .seconds(1),
    registry: ChildProcessRegistry = .shared
  ) {
    self.lineLimit = lineLimit
    self.killGrace = killGrace
    self.drainGrace = drainGrace
    self.registry = registry
  }

  /// Splits standard output into lines and ends the stream once, shared with the pipe handlers.
  private final class Output: @unchecked Sendable {
    private let lock = NSLock()
    private let continuation: AsyncStream<StreamEvent>.Continuation
    private let registry: ChildProcessRegistry
    private let lineLimit: Int
    private var buffer = Data()
    private var errorBuffer = Data()
    private var tooLong = false
    private var endOfFile = false
    private var exitCode: Int32?
    private var finished = false
    private var registered: pid_t?

    init(
      continuation: AsyncStream<StreamEvent>.Continuation, registry: ChildProcessRegistry,
      lineLimit: Int
    ) {
      self.continuation = continuation
      self.registry = registry
      self.lineLimit = lineLimit
    }

    /// Registers the child unless it already ended.
    func started(_ processIdentifier: pid_t) {
      lock.withLock {
        guard !finished else { return }
        registry.register(processIdentifier)
        registered = processIdentifier
      }
    }

    /// Appends output; true when a line went over the cap just now.
    func append(_ data: Data) -> Bool {
      lock.withLock {
        guard !tooLong, !finished else { return false }
        buffer.append(data)
        while let newline = buffer.firstIndex(of: UInt8(ascii: "\n")) {
          let line = buffer[buffer.startIndex..<newline]
          if line.count > lineLimit { return overflow() }
          continuation.yield(.line(Data(line)))
          buffer.removeSubrange(buffer.startIndex...newline)
        }
        if buffer.count > lineLimit { return overflow() }
        return false
      }
    }

    private func overflow() -> Bool {
      tooLong = true
      buffer = Data()
      continuation.yield(.lineTooLong)
      return true
    }

    func appendError(_ data: Data) {
      lock.withLock {
        let room = max(0, StreamingProcess.standardErrorLimit - errorBuffer.count)
        errorBuffer.append(data.prefix(room))
      }
    }

    var standardError: Data { lock.withLock { errorBuffer } }

    /// Standard output closed; an unterminated last line is discarded.
    func closed() {
      lock.withLock {
        endOfFile = true
        buffer = Data()
        finishIfDone(force: false)
      }
    }

    /// The child exited: it leaves the registry now, so `terminateAll()` never signals a reused
    /// identifier while a grandchild still holds standard output.
    func exited(_ code: Int32) {
      lock.withLock {
        exitCode = code
        if let registered { registry.unregister(registered) }
        registered = nil
        finishIfDone(force: false)
      }
    }

    /// The drain grace after exit passed.
    func drainExpired() {
      lock.withLock { finishIfDone(force: true) }
    }

    private func finishIfDone(force: Bool) {
      guard !finished, let exitCode, endOfFile || force else { return }
      finished = true
      if let registered { registry.unregister(registered) }
      continuation.yield(.exited(exitCode))
      continuation.finish()
    }
  }

  /// Starts the child; nil when it cannot start. A second `start` while a child runs is refused, and
  /// so is any `start` after `stop()`.
  public func start(
    executable: URL,
    arguments: [String],
    currentDirectory: URL,
    environment: [String: String]? = nil
  ) -> AsyncStream<StreamEvent>? {
    guard !stopRequested else { return nil }
    if let process, process.isRunning { return nil }
    guard let standardInput = FileHandle(forReadingAtPath: "/dev/null") else { return nil }
    defer { try? standardInput.close() }

    let process = Process()
    process.executableURL = executable
    process.arguments = arguments
    process.currentDirectoryURL = currentDirectory
    if let environment { process.environment = environment }
    let outputPipe = Pipe()
    let errorPipe = Pipe()
    process.standardInput = standardInput
    process.standardOutput = outputPipe
    process.standardError = errorPipe

    let (stream, continuation) = AsyncStream<StreamEvent>.makeStream()
    let output = Output(continuation: continuation, registry: registry, lineLimit: lineLimit)
    let drainGrace = drainGrace

    outputPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
      let data = handle.availableData
      if data.isEmpty {
        handle.readabilityHandler = nil
        output.closed()
      } else if output.append(data) {
        Task { await self?.stop() }
      }
    }
    errorPipe.fileHandleForReading.readabilityHandler = { handle in
      let data = handle.availableData
      if data.isEmpty {
        handle.readabilityHandler = nil
      } else {
        output.appendError(data)
      }
    }
    process.terminationHandler = { finished in
      let code: Int32 =
        finished.terminationReason == .uncaughtSignal
        ? 128 + finished.terminationStatus : finished.terminationStatus
      output.exited(code)
      Task {
        try? await Task.sleep(for: drainGrace)
        output.drainExpired()
      }
    }

    do {
      try process.run()
    } catch {
      outputPipe.fileHandleForReading.readabilityHandler = nil
      errorPipe.fileHandleForReading.readabilityHandler = nil
      continuation.finish()
      return nil
    }
    output.started(process.processIdentifier)
    // The parent keeps only the read ends, so end of file arrives when the child side closes.
    try? outputPipe.fileHandleForWriting.close()
    try? errorPipe.fileHandleForWriting.close()
    self.process = process
    self.output = output
    return stream
  }

  /// Sends SIGTERM, then SIGKILL after `killGrace` if the child still runs; no child starts afterwards.
  public func stop() {
    stopRequested = true
    guard let process, process.isRunning else { return }
    process.terminate()
    let grace = killGrace
    let processIdentifier = process.processIdentifier
    Task {
      try? await Task.sleep(for: grace)
      self.killIfRunning(processIdentifier)
    }
  }

  private func killIfRunning(_ processIdentifier: pid_t) {
    guard let process, process.processIdentifier == processIdentifier, process.isRunning else {
      return
    }
    kill(processIdentifier, SIGKILL)
  }
}

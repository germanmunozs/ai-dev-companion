import Foundation

/// The result of one run (data-model.md, *ProcessResult*).
public enum ProcessResult: Sendable, Equatable {
  /// The child exited. A child ended by a signal the runner did not send has exit code
  /// `128 + signal number`.
  case completed(exitCode: Int32, standardOutput: Data, standardError: Data)
  /// The process could not be started.
  case launchFailed
  /// No answer within the timeout; the child was sent SIGTERM, then SIGKILL.
  case timedOut
  /// Standard output or standard error exceeded the cap.
  case outputTooLarge
}

/// Runs an executable without a shell (research R7, CLAUDE.md rule 2): absolute executable URL, exact
/// argv, a working directory, standard input from `/dev/null`, standard output and error read
/// concurrently and capped, and a timeout.
public actor ProcessRunner {
  public let timeout: Duration
  public let outputLimit: Int
  /// Time between SIGTERM and SIGKILL after a timeout.
  public let killGrace: Duration
  /// After the child exits, how long to wait for the pipes to close (a grandchild may hold them).
  public let drainGrace: Duration

  /// The process identifier of the last run that started, for tests.
  private(set) var lastProcessIdentifier: pid_t?
  /// Every child is registered while it runs, so quitting NEO can end it (spec 002 research W10).
  private let registry: ChildProcessRegistry

  public init(
    timeout: Duration = .seconds(10),
    outputLimit: Int = 1024 * 1024,
    killGrace: Duration = .seconds(1),
    drainGrace: Duration = .seconds(1),
    registry: ChildProcessRegistry = .shared
  ) {
    self.timeout = timeout
    self.outputLimit = outputLimit
    self.killGrace = killGrace
    self.drainGrace = drainGrace
    self.registry = registry
  }

  private enum Event: Sendable {
    case exited
    case endOfFile(Stream)
    case overflow
    case timeout
    case killNow
    case drainExpired
  }

  private enum Stream: Sendable {
    case output
    case error
  }

  /// Captured bytes of both streams, shared with the pipes' handlers.
  private final class Buffers: @unchecked Sendable {
    private let lock = NSLock()
    private var output = Data()
    private var error = Data()
    private let limit: Int

    init(limit: Int) { self.limit = limit }

    /// Appends `data`; false when the stream is now over the limit. Bytes past the limit plus one
    /// byte are dropped, so a child (or a grandchild holding the pipe) cannot grow memory without
    /// bound while the run ends.
    func append(_ data: Data, to stream: Stream) -> Bool {
      lock.withLock {
        switch stream {
        case .output: Self.append(data, to: &output, limit: limit)
        case .error: Self.append(data, to: &error, limit: limit)
        }
      }
    }

    private static func append(_ data: Data, to buffer: inout Data, limit: Int) -> Bool {
      let room = max(0, limit + 1 - buffer.count)
      buffer.append(data.prefix(room))
      return buffer.count <= limit
    }

    var contents: (output: Data, error: Data) {
      lock.withLock { (output, error) }
    }
  }

  /// Runs `executable` with exactly `arguments` in `currentDirectory`. `environment` nil inherits
  /// NEO's own environment unchanged.
  public func run(
    executable: URL,
    arguments: [String],
    currentDirectory: URL,
    environment: [String: String]? = nil
  ) async -> ProcessResult {
    guard let standardInput = FileHandle(forReadingAtPath: "/dev/null") else {
      return .launchFailed
    }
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

    let buffers = Buffers(limit: outputLimit)
    let (events, continuation) = AsyncStream<Event>.makeStream()

    for (pipe, stream) in [(outputPipe, Stream.output), (errorPipe, Stream.error)] {
      pipe.fileHandleForReading.readabilityHandler = { handle in
        let data = handle.availableData
        if data.isEmpty {
          handle.readabilityHandler = nil
          continuation.yield(.endOfFile(stream))
        } else if !buffers.append(data, to: stream) {
          continuation.yield(.overflow)
        }
      }
    }
    process.terminationHandler = { _ in continuation.yield(.exited) }

    do {
      try process.run()
    } catch {
      outputPipe.fileHandleForReading.readabilityHandler = nil
      errorPipe.fileHandleForReading.readabilityHandler = nil
      continuation.finish()
      return .launchFailed
    }
    lastProcessIdentifier = process.processIdentifier
    registry.register(process.processIdentifier)
    // The loop below ends only after the child exited.
    defer { registry.unregister(process.processIdentifier) }
    // The parent keeps only the read ends, so end of file arrives when the child side closes.
    try? outputPipe.fileHandleForWriting.close()
    try? errorPipe.fileHandleForWriting.close()

    var timers: [Task<Void, Never>] = []
    func after(_ delay: Duration, send event: Event) {
      timers.append(
        Task {
          try? await Task.sleep(for: delay)
          if !Task.isCancelled { continuation.yield(event) }
        })
    }
    after(timeout, send: .timeout)

    var failure: ProcessResult?
    var exited = false
    var openStreams: Set<Stream> = [.output, .error]
    loop: for await event in events {
      switch event {
      case .exited:
        exited = true
        after(drainGrace, send: .drainExpired)
      case .endOfFile(let stream):
        openStreams.remove(stream)
      case .overflow:
        if failure == nil {
          failure = .outputTooLarge
          if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        }
      case .timeout:
        if !exited && failure == nil {
          failure = .timedOut
          process.terminate()
          after(killGrace, send: .killNow)
        }
      case .killNow:
        if process.isRunning { kill(process.processIdentifier, SIGKILL) }
      case .drainExpired:
        break loop
      }
      if exited && openStreams.isEmpty { break loop }
    }

    for timer in timers { timer.cancel() }
    outputPipe.fileHandleForReading.readabilityHandler = nil
    errorPipe.fileHandleForReading.readabilityHandler = nil
    try? outputPipe.fileHandleForReading.close()
    try? errorPipe.fileHandleForReading.close()
    continuation.finish()

    if let failure { return failure }
    let (output, error) = buffers.contents
    let exitCode: Int32 =
      process.terminationReason == .uncaughtSignal
      ? 128 + process.terminationStatus : process.terminationStatus
    return .completed(exitCode: exitCode, standardOutput: output, standardError: error)
  }
}

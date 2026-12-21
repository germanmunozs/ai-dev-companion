import Foundation
import NEOCore
import os

/// What the live updater publishes (spec 002 data-model.md, *LiveUpdater*).
public enum LiveUpdate: Sendable, Equatable {
  /// A state from the live process, in the shape of a poll, so `StateEngine` is reused unchanged.
  /// `target` is the target the watch process was started for. The receiver ignores the update unless
  /// it is still its own: an update yielded before a target change can arrive after it.
  case observation(ObservationResult, target: ObservationTarget)
  case mode(UpdateMode)
  case inUse(AIDevInUse?)
  /// A recorded human approval (CLAUDE.md §3 rule 4) of the feature of `target`, the target the
  /// watch process was started for, yielded just before the observation of the same event (spec 004
  /// research E8). The receiver takes the instant, and ignores it unless `target` is still its own,
  /// as for an observation.
  case recordedApproval(target: ObservationTarget)
}

/// Supervises one `ai-dev watch --format json --feature <id>` process for the observed target
/// (spec 002 research W5, contracts/ai-dev-watch-consumption.md *End of a session*). Anything from an
/// older process is dropped (generation rule).
public actor LiveUpdater {
  public struct Timing: Sendable {
    /// No accepted line for this long is a stall.
    public var stall: Duration
    /// Time between SIGTERM and SIGKILL when a process is stopped.
    public var killGrace: Duration
    /// Restart delays.
    public var backoff: Backoff

    public init(
      stall: Duration = .seconds(45), killGrace: Duration = .seconds(2),
      backoff: Backoff = Backoff()
    ) {
      self.stall = stall
      self.killGrace = killGrace
      self.backoff = backoff
    }
  }

  public nonisolated let updates: AsyncStream<LiveUpdate>
  private let continuation: AsyncStream<LiveUpdate>.Continuation
  private let client: AIDevClient
  private let timing: Timing
  private let registry: ChildProcessRegistry

  private var target: ObservationTarget?
  /// Increases with every start, stop and failure; events and timers of an older generation are
  /// dropped.
  private var generation = 0
  private var process: StreamingProcess?
  private var reader: Task<Void, Never>?
  private var session: LiveSession?
  private var mode: UpdateMode = .off
  private var backoff: Backoff
  /// When the current process started, for the backoff's reset rule.
  private var startedAt: ContinuousClock.Instant?
  /// Whether the current process printed an accepted line.
  private var acceptedLine = false
  private var stallTimer: Task<Void, Never>?
  private var scheduledRestart: Task<Void, Never>?

  private static let log = Logger(subsystem: "io.github.germanmunozs.neo", category: "live")

  public init(
    client: AIDevClient, timing: Timing = Timing(), registry: ChildProcessRegistry = .shared
  ) {
    self.client = client
    self.timing = timing
    self.registry = registry
    backoff = timing.backoff
    (updates, continuation) = AsyncStream<LiveUpdate>.makeStream()
  }

  /// Stops the current process, then prepares and starts one for `target`.
  public func setTarget(_ target: ObservationTarget) async {
    self.target = target
    backoff.reset()
    await restart()
  }

  /// The ai-dev in use changed: same as a new target.
  public func aiDevChanged() async {
    backoff.reset()
    await restart()
  }

  /// Restarts at once unless live updates are running or starting, including from `notRetried`.
  public func retryNow() async {
    switch mode {
    case .live, .starting: return
    default: await restart()
    }
  }

  /// Stops the process with no restart (quit).
  public func stop() async {
    generation += 1
    await stopProcess()
  }

  private func restart() async {
    generation += 1
    let current = generation
    await stopProcess()
    guard let target else {
      publishMode(.off)
      return
    }
    let preparation = await client.prepareLive(target)
    let inUse = await client.inUse
    // A newer setTarget, aiDevChanged, retryNow or stop took over while preparing (checked after the
    // last await, so a stale restart never starts a process: code review G9).
    guard current == generation else { return }
    continuation.yield(.inUse(inUse))
    switch preparation {
    case .notReady:
      publishMode(.off)
    case .unsupported:
      publishMode(.unsupported)
    case .ready(let executable, let project, let featureID, _):
      publishMode(.starting)
      start(
        executable: executable, project: project, featureID: featureID, target: target,
        generation: current)
    }
  }

  private func start(
    executable: URL, project: URL, featureID: String, target: ObservationTarget,
    generation current: Int
  ) {
    let process = StreamingProcess(killGrace: timing.killGrace, registry: registry)
    self.process = process
    session = LiveSession(featureID: featureID)
    startedAt = .now
    acceptedLine = false
    armStallTimer(generation: current)
    reader = Task { [weak self] in
      guard
        let stream = await process.start(
          executable: executable,
          // The id is one argv element of its own, read as the value of --feature.
          arguments: ["watch", "--format", "json", "--feature", featureID],
          currentDirectory: project,
          environment: self?.client.environment)
      else {
        await self?.ended(.failure("the live process did not start"), generation: current)
        return
      }
      for await event in stream {
        await self?.handle(event, featureID: featureID, target: target, generation: current)
      }
    }
  }

  private func handle(
    _ event: StreamEvent, featureID: String, target: ObservationTarget, generation current: Int
  ) async {
    guard current == generation else { return }
    switch event {
    case .line(let line):
      guard let watchEvent = WatchEvent.decode(line: line) else {
        await ended(.failure("rejected line"), generation: current)
        return
      }
      acceptedLine = true
      armStallTimer(generation: current)
      guard var session else { return }
      let step = session.apply(watchEvent)
      self.session = session
      switch step {
      case .state(let state, let recordedApproval):
        // The session's next step and environment travel with the state (spec 004 research E5).
        let observation = ObservationResult.queried(
          featureID: featureID,
          FeatureReads(
            state: .report(WorkflowStateReport(featureID: featureID, outcome: state)),
            next: session.next.map { .report($0) },
            environment: session.environment.map { .report($0) }))
        Self.log.info(
          "Live observation seq \(watchEvent.seq, privacy: .public) at \(Date.now.timeIntervalSince1970, privacy: .public)"
        )
        if recordedApproval { continuation.yield(.recordedApproval(target: target)) }
        continuation.yield(.observation(observation, target: target))
        if mode != .live { publishMode(.live) }
      case .nothing:
        break
      case .ended(.watchUnavailable, let detail, let remedy):
        await ended(.unavailable(detail: detail, remedy: remedy), generation: current)
      case .ended(.projectGone, _, _):
        await ended(.notRetried(.projectGone), generation: current)
      case .ended(let reason, _, _):
        // `signal` here was not caused by NEO: NEO's own stops end the generation first.
        await ended(.failure("watch_stopped \(reason)"), generation: current)
      case .protocolError:
        await ended(.failure("protocol error"), generation: current)
      }
    case .lineTooLong:
      await ended(.failure("line over the size cap"), generation: current)
    case .exited(let code):
      if code == 2 && !acceptedLine {
        await ended(.notRetried(.rejected), generation: current)
      } else {
        await ended(.failure("exit \(code) without watch_stopped"), generation: current)
      }
    }
  }

  /// How a session ended (contracts/ai-dev-watch-consumption.md, *End of a session*).
  private enum Ending {
    /// Restart after the backoff, mode `restarting`.
    case failure(String)
    /// Restart after the backoff, mode `unavailable`.
    case unavailable(detail: String?, remedy: String?)
    /// No restart until `retryNow`, `setTarget` or `aiDevChanged`.
    case notRetried(NotRetriedCause)
  }

  private func ended(_ ending: Ending, generation current: Int) async {
    guard current == generation else { return }
    generation += 1
    let ended = generation
    let ranFor = startedAt.map { ContinuousClock.now - $0 } ?? .zero
    await stopProcess()
    // A newer setTarget, aiDevChanged, retryNow or stop took over while stopping (code review G9).
    guard ended == generation else { return }
    switch ending {
    case .failure(let why):
      let delay = backoff.nextDelay(ranFor: ranFor)
      Self.log.notice(
        "Live process failed (\(why, privacy: .public)); restart in \(delay, privacy: .public)")
      publishMode(.restarting(attempt: backoff.failures))
      scheduleRestart(after: delay)
    case .unavailable(let detail, let remedy):
      let delay = backoff.nextDelay(ranFor: ranFor)
      Self.log.notice("Live updates unavailable; retry in \(delay, privacy: .public)")
      publishMode(.unavailable(detail: detail, remedy: remedy))
      scheduleRestart(after: delay)
    case .notRetried(let cause):
      Self.log.notice("Live updates not retried: \(String(describing: cause), privacy: .public)")
      publishMode(.notRetried(cause))
    }
  }

  private func scheduleRestart(after delay: Duration) {
    let current = generation
    scheduledRestart = Task { [weak self] in
      try? await Task.sleep(for: delay)
      guard !Task.isCancelled else { return }
      await self?.restartIfCurrent(current)
    }
  }

  private func restartIfCurrent(_ scheduled: Int) async {
    guard scheduled == generation else { return }
    await restart()
  }

  /// A stall: no accepted line for `timing.stall`. Reset by every accepted line.
  private func armStallTimer(generation current: Int) {
    stallTimer?.cancel()
    let stall = timing.stall
    stallTimer = Task { [weak self] in
      try? await Task.sleep(for: stall)
      guard !Task.isCancelled else { return }
      await self?.ended(.failure("no event for \(stall)"), generation: current)
    }
  }

  private func stopProcess() async {
    stallTimer?.cancel()
    stallTimer = nil
    scheduledRestart?.cancel()
    scheduledRestart = nil
    let process = self.process
    self.process = nil
    session = nil
    // The reader may not have reached `process.start` yet; `stop()` below makes that start refuse,
    // so no child outlives its generation (CI flake on PR #10, G9 finding 1).
    reader?.cancel()
    reader = nil
    startedAt = nil
    await process?.stop()
  }

  private func publishMode(_ newMode: UpdateMode) {
    mode = newMode
    continuation.yield(.mode(newMode))
  }
}

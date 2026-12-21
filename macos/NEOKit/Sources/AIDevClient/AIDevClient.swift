import Foundation
import NEOCore
import os

/// NEO's only door to ai-dev in this feature (contracts/ai-dev-consumption.md): it runs
/// `ai-dev version`, `ai-dev workflow state`, `ai-dev workflow next` and `ai-dev doctor` read-only
/// (spec 004 contracts/ai-dev-next-doctor-consumption.md), never through a shell, and never reads a
/// file inside the project.
public actor AIDevClient {
  private let runner: ProcessRunner
  private var locator: AIDevLocator
  /// The environment ai-dev runs with; nil is NEO's own. The live process uses the same.
  public nonisolated let environment: [String: String]?
  private var executable: URL?
  /// How `executable` was found.
  private var source: AIDevSource = .automatic
  /// Counts `setManualPath` calls, so a preparation overtaken by one does not publish its `inUse`.
  private var manualPathChanges = 0
  private var versionCache: (key: InstallationKey, check: VersionCheck, text: String?)?
  /// Whether `watch --help` succeeded, per installation (spec 002 research W7).
  private var probeCache: (key: InstallationKey, supported: Bool)?

  /// The ai-dev in use after the last observation or preparation, for the menu (spec 002 FR-015).
  public private(set) var inUse: AIDevInUse?

  private static let log = Logger(subsystem: "io.github.germanmunozs.neo", category: "aidev")
  /// Standard error is logged only on failure, cut to this many bytes (research R19).
  private static let standardErrorLogLimit = 512

  /// The version cache key (data-model.md, *AIDevInstallation*; research R9).
  private struct InstallationKey: Equatable {
    var path: String
    var size: UInt64
    var modificationDate: Date
  }

  /// `environment` nil runs ai-dev with NEO's own environment unchanged; tests pass the fake's.
  public init(
    runner: ProcessRunner = ProcessRunner(),
    locator: AIDevLocator = AIDevLocator(),
    environment: [String: String]? = nil
  ) {
    self.runner = runner
    self.locator = locator
    self.environment = environment
  }

  /// Sets or clears (nil) the ai-dev chosen by hand (spec 002 research W8), and forgets the remembered
  /// executable, the version and probe caches and the ai-dev in use, so the next observation or
  /// preparation locates and checks it again.
  public func setManualPath(_ path: String?) {
    locator.manualPath = path
    manualPathChanges += 1
    executable = nil
    source = .automatic
    versionCache = nil
    probeCache = nil
    inUse = nil
  }

  /// One refresh: Target → Locate → Version → Query; the first failing step ends it. After a state
  /// report, the query also reads `workflow next` and `doctor` (spec 004).
  public func observe(_ target: ObservationTarget) async -> ObservationResult {
    let ready: (project: URL, featureID: String, executable: URL)
    switch await prepare(target) {
    case .failure(let observation): return observation
    case .success(let prepared): ready = prepared
    }
    let (project, featureID, executable) = ready

    // Query.
    let result = await runner.run(
      executable: executable,
      // `--` makes ai-dev read the id as an id even when it starts with `-` (FR-010, FR-011).
      arguments: ["workflow", "state", "--format", "json", "--", featureID],
      currentDirectory: project,
      environment: environment)
    let query: QueryResult
    switch result {
    case .completed(let exitCode, let output, let error):
      query = QueryResult.interpret(
        exitCode: exitCode, standardOutput: output, requestedID: featureID)
      if case .report = query {
      } else {
        logFailure("workflow state", exitCode: exitCode, standardError: error)
      }
    case .launchFailed:
      Self.log.error("ai-dev workflow state failed to start; searching again next refresh")
      self.executable = nil
      query = .launchFailed
    case .timedOut:
      Self.log.error("ai-dev workflow state timed out")
      query = .timedOut
    case .outputTooLarge:
      Self.log.error("ai-dev workflow state output exceeded the size cap")
      query = .unreadableOutput
    }
    guard case .report = query else {
      return .queried(featureID: featureID, FeatureReads(state: query))
    }
    let next = Self.nextRead(
      await runner.run(
        executable: executable,
        arguments: ["workflow", "next", "--format", "json", "--", featureID],
        currentDirectory: project,
        environment: environment),
      featureID: featureID)
    let doctor = Self.environmentRead(
      await runner.run(
        executable: executable,
        arguments: ["doctor", "--format", "json"],
        currentDirectory: project,
        environment: environment))
    return .queried(
      featureID: featureID, FeatureReads(state: query, next: next, environment: doctor))
  }

  /// Interprets a `workflow next` run (spec 004 contracts/ai-dev-next-doctor-consumption.md).
  static func nextRead(_ result: ProcessResult, featureID: String) -> ReadResult<NextStepReport> {
    switch result {
    case .completed(let exitCode, let output, let error):
      let read = NextStepReport.interpret(
        exitCode: exitCode, standardOutput: output, requestedID: featureID)
      if case .failed = read {
        logFailure("workflow next", exitCode: exitCode, standardError: error)
      }
      return read
    default:
      return .failed(failure(result, command: "workflow next"))
    }
  }

  /// Interprets a `doctor` run (spec 004 contracts/ai-dev-next-doctor-consumption.md).
  static func environmentRead(_ result: ProcessResult) -> ReadResult<EnvironmentReport> {
    switch result {
    case .completed(let exitCode, let output, let error):
      let read = EnvironmentReport.interpret(exitCode: exitCode, standardOutput: output)
      if case .failed = read { logFailure("doctor", exitCode: exitCode, standardError: error) }
      return read
    default:
      return .failed(failure(result, command: "doctor"))
    }
  }

  /// The failure of a run that did not complete.
  private static func failure(_ result: ProcessResult, command: String) -> ReadFailure {
    switch result {
    case .launchFailed:
      log.error("ai-dev \(command, privacy: .public) failed to start")
      return .launchFailed
    case .timedOut:
      log.error("ai-dev \(command, privacy: .public) timed out")
      return .timedOut
    case .outputTooLarge, .completed:
      log.error("ai-dev \(command, privacy: .public) output exceeded the size cap")
      return .unreadable
    }
  }

  /// Target → Locate → Version, then the `watch --help` probe (spec 002 research W7). `notReady` when
  /// an earlier step fails: the poll shows why.
  public func prepareLive(_ target: ObservationTarget) async -> LivePreparation {
    guard case .success(let (project, featureID, executable)) = await prepare(target),
      let inUse
    else { return .notReady }
    guard await watchSupported(executable: executable, project: project) else {
      return .unsupported(inUse: inUse)
    }
    return .ready(executable: executable, project: project, featureID: featureID, inUse: inUse)
  }

  private enum Prepared {
    case success((project: URL, featureID: String, executable: URL))
    case failure(ObservationResult)
  }

  /// Target → Locate → Version; the first failing step gives its observation.
  private func prepare(_ target: ObservationTarget) async -> Prepared {
    // Target: the only project file-system call.
    guard let (projectPath, featureID) = target.chosen else {
      locateForMenu()
      return .failure(.nothingChosen)
    }
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: projectPath, isDirectory: &isDirectory),
      isDirectory.boolValue
    else {
      Self.log.notice("Project folder not found: \(projectPath, privacy: .private)")
      locateForMenu()
      return .failure(.projectFolderMissing)
    }
    let project = URL(fileURLWithPath: projectPath, isDirectory: true)

    if let failure = locate() { return .failure(failure) }
    guard let executable else { return .failure(.aiDevNotFound) }
    let source = self.source
    let changes = manualPathChanges

    // Version: cached per path, size and modification date.
    let check = await versionCheck(executable: executable, project: project)
    // A `setManualPath` during the version read makes this result stale: leave `inUse` alone.
    if changes == manualPathChanges {
      inUse = AIDevInUse(
        path: executable.path, version: versionCache?.text, source: source, usable: true)
    }
    switch check {
    case .unreadable: return .failure(.versionUnreadable)
    case .tooOld(let found): return .failure(.versionTooOld(found: found))
    case .supported: return .success((project, featureID, executable))
    }
  }

  /// Locate: search again after "not found", a launch failure, or when the remembered file is no
  /// longer an executable (removed or replaced while NEO runs), so the reason is right at once. With a
  /// manual path, only that file is ever considered (spec 002 Q2). Returns the failure, if any, and
  /// keeps `inUse` current for a missing or unusable ai-dev. Runs no process.
  private func locate() -> ObservationResult? {
    if let remembered = executable, !AIDevLocator.isRegularExecutable(remembered.path) {
      executable = nil
    }
    if executable == nil {
      switch locator.resolve() {
      case .found(let url, let foundSource):
        executable = url
        source = foundSource
      case .notFound:
        break
      case .manualUnusable(let path):
        Self.log.notice("The ai-dev set by hand cannot be used: \(path, privacy: .private)")
        inUse = AIDevInUse(path: path, version: nil, source: .manual(path: path), usable: false)
        return .manualAIDevUnusable(path: path)
      }
    }
    guard executable != nil else {
      Self.log.notice("ai-dev was not found")
      inUse = nil
      return .aiDevNotFound
    }
    return nil
  }

  /// With no target to observe, the menu still shows which ai-dev would be used (code review G9): the
  /// Locate step only, and the version already read for that file, if any.
  private func locateForMenu() {
    guard locate() == nil, let executable else { return }
    let key = Self.installationKey(executable)
    let version = (key != nil && versionCache?.key == key) ? versionCache?.text : nil
    inUse = AIDevInUse(path: executable.path, version: version, source: source, usable: true)
  }

  /// `ai-dev watch --help` exits 0; cached per path, size and modification date. Only the exit code
  /// is read.
  private func watchSupported(executable: URL, project: URL) async -> Bool {
    let key = Self.installationKey(executable)
    if let key, let cached = probeCache, cached.key == key { return cached.supported }
    let result = await runner.run(
      executable: executable, arguments: ["watch", "--help"], currentDirectory: project,
      environment: environment)
    switch result {
    case .completed(let exitCode, _, let error):
      let supported = exitCode == 0
      if !supported { logFailure("watch --help", exitCode: exitCode, standardError: error) }
      if let key { probeCache = (key, supported) }
      return supported
    case .launchFailed, .timedOut, .outputTooLarge:
      // Not cached: a probe that did not complete says nothing about this ai-dev (code review G9).
      Self.log.error("ai-dev watch --help did not answer")
      return false
    }
  }

  private func versionCheck(executable: URL, project: URL) async -> VersionCheck {
    let key = Self.installationKey(executable)
    if let key, let cached = versionCache, cached.key == key {
      return cached.check
    }
    versionCache = nil
    let result = await runner.run(
      executable: executable,
      arguments: ["version", "--format", "json"],
      currentDirectory: project,
      environment: environment)
    let check: VersionCheck
    let text: String?
    switch result {
    case .completed(let exitCode, let output, let error):
      check = VersionCheck.evaluate(exitCode: exitCode, standardOutput: output)
      text = exitCode == 0 ? AIDevVersionReport.decode(output)?.versionText : nil
      if check == .unreadable {
        logFailure("version", exitCode: exitCode, standardError: error)
      }
    case .launchFailed:
      Self.log.error("ai-dev version failed to start; searching again next refresh")
      self.executable = nil
      return .unreadable
    case .timedOut, .outputTooLarge:
      Self.log.error("ai-dev version did not answer readably")
      return .unreadable
    }
    if let key { versionCache = (key, check, text) }
    return check
  }

  /// Path, size and modification date of the resolved executable file.
  private static func installationKey(_ executable: URL) -> InstallationKey? {
    let resolved = (executable.path as NSString).resolvingSymlinksInPath
    guard let attributes = try? FileManager.default.attributesOfItem(atPath: resolved),
      let size = attributes[.size] as? NSNumber,
      let date = attributes[.modificationDate] as? Date
    else { return nil }
    return InstallationKey(path: executable.path, size: size.uint64Value, modificationDate: date)
  }

  private func logFailure(_ command: String, exitCode: Int32, standardError: Data) {
    Self.logFailure(command, exitCode: exitCode, standardError: standardError)
  }

  private static func logFailure(_ command: String, exitCode: Int32, standardError: Data) {
    let text = String(decoding: standardError.prefix(standardErrorLogLimit), as: UTF8.self)
    log.error(
      "ai-dev \(command, privacy: .public) exit \(exitCode, privacy: .public): \(text, privacy: .private)"
    )
  }
}

/// Whether NEO can start a live process for a target (spec 002 data-model.md, *AIDevClient*).
public enum LivePreparation: Sendable, Equatable {
  case ready(executable: URL, project: URL, featureID: String, inUse: AIDevInUse)
  /// The `watch --help` probe failed.
  case unsupported(inUse: AIDevInUse)
  /// An earlier step failed; the poll shows why.
  case notReady
}

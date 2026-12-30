import Foundation
import NEOCore
import os

/// NEO's only door to ai-dev: it runs the read-only commands of spec 006
/// contracts/ai-dev-project-consumption.md and, after a person confirms it, one decision (spec 008). Never
/// through a shell, and it never reads a file inside the project.
public actor AIDevClient {
  private let runner: ProcessRunner
  private var locator: AIDevLocator
  /// The environment ai-dev runs with. The live process uses the same.
  public nonisolated let environment: [String: String]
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

  /// `environment` nil runs ai-dev with NEO's own environment plus the known folders in `PATH`; tests pass
  /// the fake's.
  public init(
    runner: ProcessRunner = ProcessRunner(),
    locator: AIDevLocator = AIDevLocator(),
    environment: [String: String]? = nil
  ) {
    self.runner = runner
    self.locator = locator
    self.environment =
      environment ?? locator.childEnvironment(from: ProcessInfo.processInfo.environment)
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

  /// One refresh: Target → Locate → Version → Read; the first failing step ends it. The read is one
  /// `watch --once`, which gives the whole project (spec 006 research P1).
  public func observe(_ target: ObservationTarget) async -> ObservationResult {
    let ready: (project: URL, executable: URL)
    switch await prepare(target.chosenProject) {
    case .failure(let observation): return observation
    case .success(let prepared): ready = prepared
    }
    let result = await runner.run(
      executable: ready.executable, arguments: ["watch", "--format", "json", "--once"],
      currentDirectory: ready.project, environment: environment)
    switch result {
    case .completed(let exitCode, let output, let error):
      let observation = ObservationResult.interpretOnce(exitCode: exitCode, standardOutput: output)
      if case .project = observation {
      } else {
        Self.logFailure("watch --once", exitCode: exitCode, standardError: error)
      }
      return observation
    case .launchFailed:
      Self.log.error("ai-dev watch --once failed to start; searching again next refresh")
      self.executable = nil
      return .projectFailed(.launchFailed)
    case .timedOut:
      Self.log.error("ai-dev watch --once timed out")
      return .projectFailed(.timedOut)
    case .outputTooLarge:
      Self.log.error("ai-dev watch --once output exceeded the size cap")
      return .projectFailed(.unreadable)
    }
  }

  /// ai-dev's guidance for one feature (spec 006 research P5). The id goes after `--`, so it is never read
  /// as an option. When ai-dev or the project cannot be used the guide counts as not started: the
  /// observation says why.
  public func guide(project projectPath: String, featureID: String) async -> ReadResult<GuideReport>
  {
    guard case .success(let (project, executable)) = await prepare(projectPath) else {
      return .failed(.launchFailed)
    }
    let result = await runner.run(
      executable: executable,
      arguments: ["workflow", "guide", "--format", "json", "--", featureID],
      currentDirectory: project, environment: environment)
    switch result {
    case .completed(let exitCode, let output, let error):
      let report = GuideReport.interpret(
        exitCode: exitCode, standardOutput: output, requestedID: featureID)
      if case .failed = report {
        Self.logFailure("workflow guide", exitCode: exitCode, standardError: error)
      }
      return report
    case .launchFailed:
      Self.log.error("ai-dev workflow guide failed to start; searching again next refresh")
      self.executable = nil
      return .failed(.launchFailed)
    case .timedOut:
      Self.log.error("ai-dev workflow guide timed out")
      return .failed(.timedOut)
    case .outputTooLarge:
      Self.log.error("ai-dev workflow guide output exceeded the size cap")
      return .failed(.unreadable)
    }
  }

  /// Runs a decision a person confirmed, exactly as given and once (spec 008 research H3 and H4): nothing is
  /// located, checked or tried again. Only how it ended is logged: ai-dev's text can name the approver.
  public func run(_ command: GateCommand, project projectPath: String) async -> GateRun {
    let result = await runner.run(
      executable: URL(fileURLWithPath: command.executable), arguments: command.arguments,
      currentDirectory: URL(fileURLWithPath: projectPath, isDirectory: true),
      environment: environment)
    switch result {
    case .completed(let exitCode, let output, let error):
      Self.log.notice("ai-dev decision exit \(exitCode, privacy: .public)")
      return GateRun(
        result: .interpret(exitCode: exitCode, standardOutput: output, request: command.request),
        warnings: String(decoding: error, as: UTF8.self))
    case .launchFailed:
      Self.log.error("ai-dev decision failed to start")
      return GateRun(result: .failed(.launchFailed))
    case .timedOut:
      Self.log.error("ai-dev decision timed out")
      return GateRun(result: .failed(.timedOut))
    case .outputTooLarge:
      Self.log.error("ai-dev decision output exceeded the size cap")
      return GateRun(result: .failed(.unreadable))
    }
  }

  /// Target → Locate → Version, then the `watch --help` probe (spec 002 research W7). `notReady` when
  /// an earlier step fails: the poll shows why.
  public func prepareLive(projectPath: String?) async -> LivePreparation {
    guard case .success(let (project, executable)) = await prepare(projectPath),
      let inUse
    else { return .notReady }
    guard await watchSupported(executable: executable, project: project) else {
      return .unsupported(inUse: inUse)
    }
    return .ready(executable: executable, project: project, inUse: inUse)
  }

  private enum Prepared {
    case success((project: URL, executable: URL))
    case failure(ObservationResult)
  }

  /// Target → Locate → Version; the first failing step gives its observation.
  private func prepare(_ projectPath: String?) async -> Prepared {
    // Target: the only project file-system call.
    guard let projectPath, !projectPath.isEmpty else {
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
    case .supported: return .success((project, executable))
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

/// Whether NEO can start a live process for a project (spec 002 data-model.md, *AIDevClient*).
public enum LivePreparation: Sendable, Equatable {
  case ready(executable: URL, project: URL, inUse: AIDevInUse)
  /// The `watch --help` probe failed.
  case unsupported(inUse: AIDevInUse)
  /// An earlier step failed; the poll shows why.
  case notReady
}

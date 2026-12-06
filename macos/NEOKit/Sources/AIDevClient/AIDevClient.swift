import Foundation
import NEOCore
import os

/// NEO's only door to ai-dev in this feature (contracts/ai-dev-consumption.md): it runs
/// `ai-dev version` and `ai-dev workflow state` read-only, never through a shell, and never reads a
/// file inside the project.
public actor AIDevClient {
  private let runner: ProcessRunner
  private let locator: AIDevLocator
  private let environment: [String: String]?
  private var executable: URL?
  private var versionCache: (key: InstallationKey, check: VersionCheck)?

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

  /// One refresh: Target → Locate → Version → Query; the first failing step ends it.
  public func observe(_ target: ObservationTarget) async -> ObservationResult {
    // Target: the only project file-system call.
    guard let (projectPath, featureID) = target.chosen else { return .nothingChosen }
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: projectPath, isDirectory: &isDirectory),
      isDirectory.boolValue
    else {
      Self.log.notice("Project folder not found: \(projectPath, privacy: .private)")
      return .projectFolderMissing
    }
    let project = URL(fileURLWithPath: projectPath, isDirectory: true)

    // Locate: search again after "not found", a launch failure, or when the remembered file is no
    // longer an executable (removed or replaced while NEO runs), so the reason is right at once.
    if let remembered = executable, !AIDevLocator.isRegularExecutable(remembered.path) {
      executable = nil
    }
    if executable == nil { executable = locator.locate() }
    guard let executable else {
      Self.log.notice("ai-dev was not found")
      return .aiDevNotFound
    }

    // Version: cached per path, size and modification date.
    switch await versionCheck(executable: executable, project: project) {
    case .unreadable: return .versionUnreadable
    case .tooOld(let found): return .versionTooOld(found: found)
    case .supported: break
    }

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
    return .queried(featureID: featureID, query)
  }

  private func versionCheck(executable: URL, project: URL) async -> VersionCheck {
    let key = Self.installationKey(executable)
    if let key, let cached = versionCache, cached.key == key {
      return cached.check
    }
    let result = await runner.run(
      executable: executable,
      arguments: ["version", "--format", "json"],
      currentDirectory: project,
      environment: environment)
    let check: VersionCheck
    switch result {
    case .completed(let exitCode, let output, let error):
      check = VersionCheck.evaluate(exitCode: exitCode, standardOutput: output)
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
    if let key { versionCache = (key, check) }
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
    let text = String(decoding: standardError.prefix(Self.standardErrorLogLimit), as: UTF8.self)
    Self.log.error(
      "ai-dev \(command, privacy: .public) exit \(exitCode, privacy: .public): \(text, privacy: .private)"
    )
  }
}

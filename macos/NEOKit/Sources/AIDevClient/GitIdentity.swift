import Foundation
import NEOCore
import os

/// Reads git's `user.email` for one project, to propose the approver (spec 008 research H7). It is NEO's only
/// use of git: one fixed reading, by absolute path and without a shell (gate G5).
public struct GitIdentity: Sendable {
  let runner: ProcessRunner
  private let directories: [String]
  private let environment: [String: String]

  private static let log = Logger(subsystem: "io.github.germanmunozs.neo", category: "git")
  /// Apple's own copies of git: the Command Line Tools' and Xcode's.
  private static let appleDirectories = [
    "/Library/Developer/CommandLineTools/usr/bin",
    "/Applications/Xcode.app/Contents/Developer/usr/bin",
  ]

  public init() {
    self.init(directories: Self.searchDirectories())
  }

  init(
    runner: ProcessRunner = ProcessRunner(timeout: .seconds(3)), directories: [String],
    environment: [String: String] = ProcessInfo.processInfo.environment
  ) {
    self.runner = runner
    self.directories = directories
    // `GIT_…` variables could point to another repository or configuration.
    self.environment = environment.filter { !$0.key.hasPrefix("GIT_") }
  }

  /// Where git is looked for, in order: the same folders as ai-dev, then Apple's copies.
  static func searchDirectories(
    searchPath: String? = ProcessInfo.processInfo.environment["PATH"],
    homeDirectory: String = NSHomeDirectory()
  ) -> [String] {
    AIDevLocator(
      searchPath: searchPath, homeDirectory: homeDirectory,
      fixedDirectories: AIDevLocator.defaultFixedDirectories + appleDirectories
    ).directories
  }

  /// The first executable git. Never the one in `/usr/bin`, nor a link to it: that is a launcher which makes
  /// macOS offer to install the developer tools when they are missing (FR-020).
  func locate() -> URL? {
    for directory in directories {
      let candidate = (directory as NSString).appendingPathComponent("git")
      let resolved = (candidate as NSString).resolvingSymlinksInPath as NSString
      // The disk may not tell upper case from lower case.
      if resolved.deletingLastPathComponent.lowercased() == "/usr/bin" { continue }
      if AIDevLocator.isRegularExecutable(candidate) { return URL(fileURLWithPath: candidate) }
    }
    return nil
  }

  /// The value git gives in the project's folder, its own or the global one, cleaned like typed text. Nil when
  /// there is none, or git is missing, fails or takes too long. Neither the value nor git's text is logged.
  public func userEmail(in projectPath: String) async -> String? {
    guard let git = locate() else {
      Self.log.notice("git was not found")
      return nil
    }
    let result = await runner.run(
      executable: git, arguments: ["config", "--null", "--get", "user.email"],
      currentDirectory: URL(fileURLWithPath: projectPath, isDirectory: true),
      environment: environment)
    switch result {
    case .completed(exitCode: 0, let output, _):
      guard let value = Self.value(output) else {
        Self.log.notice("git config gave no usable value")
        return nil
      }
      return value
    case .completed(let exitCode, _, _):
      // 1 is the usual answer when nothing is configured.
      Self.log.notice("git config exit \(exitCode, privacy: .public)")
    case .launchFailed: Self.log.error("git config failed to start")
    case .timedOut: Self.log.error("git config timed out")
    case .outputTooLarge: Self.log.error("git config output exceeded the size cap")
    }
    return nil
  }

  /// Exactly one value, ended by the zero byte `--null` writes.
  private static func value(_ output: Data) -> String? {
    guard output.last == 0, !output.dropLast().contains(0),
      let text = String(data: output.dropLast(), encoding: .utf8)
    else { return nil }
    let clean = GateText.clean(text)
    return clean.isEmpty ? nil : clean
  }
}

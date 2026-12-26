import Foundation
import NEOCore

/// Paths and helpers shared by the AIDevClient integration tests (research R18).
enum TestSupport {
  /// The repository root: this file is `macos/NEOKit/Tests/AIDevClientTests/TestSupport.swift`.
  static let repositoryRoot: URL = {
    var url = URL(fileURLWithPath: #filePath)
    for _ in 0..<5 { url.deleteLastPathComponent() }
    return url
  }()

  static let fake = repositoryRoot.appending(path: "fixtures/fake-ai-dev/ai-dev")
  static let realFixtures = repositoryRoot.appending(path: "fixtures/ai-dev/v0.5.2")
  static let workflowCases = realFixtures.appending(path: "workflow-state")
  static let versionCase = realFixtures.appending(path: "version")
  static let synthetic = repositoryRoot.appending(path: "fixtures/fake-ai-dev/synthetic")

  // MARK: workflow next and doctor (spec 004, research E10)

  static let realFixturesV070 = repositoryRoot.appending(path: "fixtures/ai-dev/v0.7.0")
  static let nextCases = realFixturesV070.appending(path: "workflow-next")
  static let doctorAllPass = synthetic.appending(path: "doctor/all-pass")

  // MARK: workflow guide (spec 005 and spec 006)

  static let guideCases = realFixturesV070.appending(path: "workflow-guide")

  // MARK: ai-dev watch for the whole project (spec 006)

  static let projectSnapshot = realFixturesV070.appending(path: "watch/project-snapshot")

  // MARK: ai-dev watch (spec 002, contracts/fixtures-and-fake.md)

  static let realWatchCases = realFixtures.appending(path: "watch")
  static let syntheticWatchCases = synthetic.appending(path: "watch")
  static let watchHelpCase = realWatchCases.appending(path: "help")
  /// Ignores SIGTERM until killed; wait for its first line before stopping it.
  static let ignoreTerm = repositoryRoot.appending(path: "fixtures/fake-ai-dev/ignore-term")

  /// A new, empty directory, removed by `cleanUp`.
  static func temporaryDirectory(_ label: String = "neo-test") throws -> URL {
    let url = FileManager.default.temporaryDirectory
      .appending(path: "\(label)-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    // The real path (/var → /private/var), so comparisons with /bin/pwd match. Foundation's
    // resolvingSymlinksInPath() strips /private, so use realpath(3).
    guard let real = realpath(url.path, nil) else { return url }
    defer { free(real) }
    return URL(fileURLWithPath: String(cString: real), isDirectory: true)
  }

  /// The project a case's first line gives.
  static func project(_ caseDirectory: URL) throws -> ProjectSnapshot {
    let output = try Data(contentsOf: caseDirectory.appending(path: "stdout"))
    let line = output.split(separator: UInt8(ascii: "\n")).first.map { Data($0) }
    guard case .snapshot(let project) = line.flatMap(WatchEvent.decode)?.kind else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return project
  }

  static func cleanUp(_ url: URL) {
    try? FileManager.default.removeItem(at: url)
  }

  /// The environment for the fake: the process environment plus the `FAKE_AIDEV_*` variables.
  static func fakeEnvironment(
    versionCase: URL = versionCase,
    cases: URL = workflowCases,
    nextCases: URL = nextCases,
    doctorCase: URL = doctorAllPass,
    argvLog: URL? = nil,
    delay: String? = nil,
    onceDelay: String? = nil,
    watchHelpCase: URL? = watchHelpCase,
    watchCases: URL? = nil,
    projectWatchCase: URL? = nil,
    projectOnceCase: URL? = projectSnapshot,
    guideCase: URL? = nil,
    guideDelay: String? = nil,
    lineDelay: String? = nil,
    watchHold: Bool = false
  ) -> [String: String] {
    var environment = ProcessInfo.processInfo.environment
    environment["FAKE_AIDEV_CASES"] = cases.path
    environment["FAKE_AIDEV_VERSION_CASE"] = versionCase.path
    environment["FAKE_AIDEV_NEXT_CASES"] = nextCases.path
    environment["FAKE_AIDEV_DOCTOR_CASE"] = doctorCase.path
    if let argvLog { environment["FAKE_AIDEV_ARGV_LOG"] = argvLog.path }
    if let delay { environment["FAKE_AIDEV_DELAY"] = delay }
    if let watchHelpCase { environment["FAKE_AIDEV_WATCH_HELP_CASE"] = watchHelpCase.path }
    if let onceDelay { environment["FAKE_AIDEV_ONCE_DELAY"] = onceDelay }
    if let watchCases { environment["FAKE_AIDEV_WATCH_CASES"] = watchCases.path }
    if let projectWatchCase {
      environment["FAKE_AIDEV_PROJECT_WATCH_CASE"] = projectWatchCase.path
    }
    if let projectOnceCase { environment["FAKE_AIDEV_PROJECT_ONCE_CASE"] = projectOnceCase.path }
    if let guideCase { environment["FAKE_AIDEV_GUIDE_CASE"] = guideCase.path }
    if let guideDelay { environment["FAKE_AIDEV_GUIDE_DELAY"] = guideDelay }
    if let lineDelay { environment["FAKE_AIDEV_LINE_DELAY"] = lineDelay }
    if watchHold { environment["FAKE_AIDEV_WATCH_HOLD"] = "1" }
    return environment
  }

  /// A new per-test `FAKE_AIDEV_WATCH_CASES` directory that already holds the `usage` case, which the
  /// fake replays for ids ai-dev rejects. Remove it with `cleanUp`.
  static func watchCasesDirectory() throws -> URL {
    let directory = try temporaryDirectory("neo-watch-cases")
    try stageWatchCase(syntheticWatchCases.appending(path: "usage"), as: "usage", in: directory)
    return directory
  }

  /// Copies the case `caseDirectory` (`stdout`, `stderr`, `exit`) to `<casesDirectory>/<featureID>/`,
  /// where the fake looks for the id it is asked to watch. With `droppingFinalStop`, the last line is
  /// left out when it is a `watch_stopped` event.
  static func stageWatchCase(
    _ caseDirectory: URL, as featureID: String, in casesDirectory: URL,
    droppingFinalStop: Bool = false
  ) throws {
    let target = casesDirectory.appending(path: featureID)
    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    var standardOutput = try Data(contentsOf: caseDirectory.appending(path: "stdout"))
    if droppingFinalStop {
      var lines = standardOutput.split(
        separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
      if lines.last?.isEmpty == true { lines.removeLast() }
      if let last = lines.last,
        String(decoding: last, as: UTF8.self).contains(#""type":"watch_stopped""#)
      {
        lines.removeLast()
      }
      standardOutput = Data(lines.map { Data($0) + Data("\n".utf8) }.joined())
    }
    try standardOutput.write(to: target.appending(path: "stdout"))
    for file in ["stderr", "exit"] {
      try Data(contentsOf: caseDirectory.appending(path: file)).write(
        to: target.appending(path: file))
    }
  }

  /// Writes a plain case directory (`stdout`, empty `stderr`, `exit`) at `directory`.
  static func writeCase(_ standardOutput: Data, exitCode: Int32, at directory: URL) throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try standardOutput.write(to: directory.appending(path: "stdout"))
    try Data().write(to: directory.appending(path: "stderr"))
    try Data("\(exitCode)\n".utf8).write(to: directory.appending(path: "exit"))
  }

  /// Writes a generated case to `<casesDirectory>/<featureID>/` with the given standard output.
  static func writeWatchCase(
    _ standardOutput: Data, as featureID: String, in casesDirectory: URL, exitCode: Int32 = 0
  ) throws {
    let target = casesDirectory.appending(path: featureID)
    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    try standardOutput.write(to: target.appending(path: "stdout"))
    try Data().write(to: target.appending(path: "stderr"))
    try Data("\(exitCode)\n".utf8).write(to: target.appending(path: "exit"))
  }

  /// The runs recorded in an argv log: one array of arguments per run.
  static func runs(in argvLog: URL) -> [[String]] {
    guard let text = try? String(contentsOf: argvLog, encoding: .utf8) else { return [] }
    var runs: [[String]] = []
    var current: [String] = []
    var lines = text.components(separatedBy: "\n")
    if lines.last == "" { lines.removeLast() }
    for line in lines {
      if line.isEmpty {
        runs.append(current)
        current = []
      } else {
        current.append(line)
      }
    }
    return runs
  }

  static func listing(_ directory: URL) throws -> [String] {
    try FileManager.default.subpathsOfDirectory(atPath: directory.path).sorted()
  }
}

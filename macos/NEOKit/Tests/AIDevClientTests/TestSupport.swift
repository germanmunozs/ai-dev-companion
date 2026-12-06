import Foundation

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

  static func cleanUp(_ url: URL) {
    try? FileManager.default.removeItem(at: url)
  }

  /// The environment for the fake: the process environment plus the `FAKE_AIDEV_*` variables.
  static func fakeEnvironment(
    versionCase: URL = versionCase,
    cases: URL = workflowCases,
    argvLog: URL? = nil,
    delay: String? = nil
  ) -> [String: String] {
    var environment = ProcessInfo.processInfo.environment
    environment["FAKE_AIDEV_CASES"] = cases.path
    environment["FAKE_AIDEV_VERSION_CASE"] = versionCase.path
    if let argvLog { environment["FAKE_AIDEV_ARGV_LOG"] = argvLog.path }
    if let delay { environment["FAKE_AIDEV_DELAY"] = delay }
    return environment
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

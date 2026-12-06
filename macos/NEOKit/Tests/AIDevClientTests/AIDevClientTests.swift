import Foundation
import NEOCore
import Testing

@testable import AIDevClient

/// `AIDevClient.observe(_:)` through the fake ai-dev and the real `ProcessRunner`
/// (contracts/ai-dev-consumption.md, SC-004, SC-007).
struct AIDevClientTests {
  /// A project folder, a `bin` folder searched as the only PATH entry, and an argv log.
  private struct Setup {
    let root: URL
    var project: URL { root.appending(path: "project") }
    var bin: URL { root.appending(path: "bin") }
    var log: URL { root.appending(path: "argv.log") }
    var installed: URL { bin.appending(path: "ai-dev") }

    init(installFake: Bool = true) throws {
      root = try TestSupport.temporaryDirectory("neo-client")
      try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
      try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
      try "notes\n".write(
        to: project.appending(path: "README.md"), atomically: true, encoding: .utf8)
      if installFake { try install() }
    }

    /// Copies the fake into `bin` (a copy, so touching it does not touch the repository).
    func install() throws {
      try FileManager.default.copyItem(at: TestSupport.fake, to: installed)
    }

    func client(versionCase: URL = TestSupport.versionCase, delay: String? = nil) -> AIDevClient {
      AIDevClient(
        runner: ProcessRunner(timeout: .seconds(2)),
        locator: AIDevLocator(searchPath: bin.path, homeDirectory: root.path, fixedDirectories: []),
        environment: TestSupport.fakeEnvironment(
          versionCase: versionCase, argvLog: log, delay: delay))
    }

    func target(_ id: String) -> ObservationTarget {
      ObservationTarget(projectPath: project.path, featureID: id)
    }

    var runs: [[String]] { TestSupport.runs(in: log) }
  }

  private func report(_ id: String, _ outcome: WorkflowStateReport.Outcome) -> ObservationResult {
    .queried(featureID: id, .report(WorkflowStateReport(featureID: id, outcome: outcome)))
  }

  @Test("every real case comes back as its observation", arguments: Fixtures.allRealCases)
  func realCases(name: String) async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let observation = await setup.client().observe(setup.target(name))
    let expected: ObservationResult =
      switch name {
      case "feature-unknown": report(name, .featureUnknown)
      case "state-invalid": report(name, .stateInvalid)
      case "usage-whitespace-id": .queried(featureID: name, .failed(exitCode: 2))
      default: report(name, .stateReported(WorkflowState(token: name)!))
      }
    #expect(observation == expected)
  }

  @Test("the query's argv is exactly workflow state --format json -- <id>")
  func queryArgv() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    _ = await setup.client().observe(setup.target("implemented"))
    #expect(
      setup.runs == [
        ["version", "--format", "json"],
        ["workflow", "state", "--format", "json", "--", "implemented"],
      ])
  }

  @Test("an id that looks like an option is passed after -- and read as an id")
  func optionLikeID() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    // The real `option-like-id` case, served under the id it was captured with.
    let cases = setup.root.appending(path: "cases")
    try FileManager.default.createDirectory(at: cases, withIntermediateDirectories: true)
    try FileManager.default.copyItem(
      at: TestSupport.workflowCases.appending(path: "option-like-id"),
      to: cases.appending(path: "--help"))
    let client = AIDevClient(
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(cases: cases, argvLog: setup.log))
    #expect(await client.observe(setup.target("--help")) == report("--help", .featureUnknown))
    #expect(setup.runs.last == ["workflow", "state", "--format", "json", "--", "--help"])
  }

  @Test("too old, (devel) and plain-text versions")
  func versions() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let target = setup.target("draft")
    #expect(
      await setup.client(versionCase: TestSupport.synthetic.appending(path: "version-too-old"))
        .observe(target) == .versionTooOld(found: "v0.3.0"))
    #expect(
      await setup.client(versionCase: TestSupport.synthetic.appending(path: "version-devel"))
        .observe(target) == .versionUnreadable)
    #expect(
      await setup.client(versionCase: TestSupport.synthetic.appending(path: "not-json"))
        .observe(target) == .versionUnreadable)
  }

  @Test("plain-text and exit-mismatch workflow outputs are unreadable")
  func unreadableQueries() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    // The synthetic cases are served through a cases directory of their own.
    let cases = setup.root.appending(path: "cases")
    try FileManager.default.createDirectory(at: cases, withIntermediateDirectories: true)
    for name in ["not-json", "state-exit-mismatch"] {
      try FileManager.default.copyItem(
        at: TestSupport.synthetic.appending(path: name), to: cases.appending(path: name))
    }
    try FileManager.default.copyItem(
      at: TestSupport.workflowCases.appending(path: "feature-unknown"),
      to: cases.appending(path: "feature-unknown"))
    var environment = TestSupport.fakeEnvironment(cases: cases)
    environment["FAKE_AIDEV_CASES"] = cases.path
    let client = AIDevClient(
      runner: ProcessRunner(timeout: .seconds(2)),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: environment)
    #expect(
      await client.observe(setup.target("not-json"))
        == .queried(featureID: "not-json", .unreadableOutput))
    #expect(
      await client.observe(setup.target("state-exit-mismatch"))
        == .queried(featureID: "state-exit-mismatch", .unreadableOutput))
  }

  @Test("an id with no case comes back as the feature-unknown replay, whose id differs: unreadable")
  func idMismatch() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    #expect(
      await setup.client().observe(setup.target("no-such-feature"))
        == .queried(featureID: "no-such-feature", .unreadableOutput))
  }

  @Test("an empty feature id or project path → nothing chosen, no process started")
  func nothingChosen() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
    #expect(
      await client.observe(ObservationTarget(projectPath: setup.project.path, featureID: ""))
        == .nothingChosen)
    #expect(
      await client.observe(ObservationTarget(projectPath: "", featureID: "draft")) == .nothingChosen
    )
    #expect(
      await client.observe(ObservationTarget(projectPath: nil, featureID: nil)) == .nothingChosen)
    #expect(!FileManager.default.fileExists(atPath: setup.log.path))
  }

  @Test("a missing folder or a file instead of a folder → projectFolderMissing, no process started")
  func folderMissing() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
    #expect(
      await client.observe(
        ObservationTarget(projectPath: setup.root.appending(path: "gone").path, featureID: "draft"))
        == .projectFolderMissing)
    #expect(
      await client.observe(
        ObservationTarget(
          projectPath: setup.project.appending(path: "README.md").path, featureID: "draft"))
        == .projectFolderMissing)
    #expect(!FileManager.default.fileExists(atPath: setup.log.path))
  }

  @Test("no ai-dev → not found, and a later observe finds it once it appears")
  func notFoundThenFound() async throws {
    let setup = try Setup(installFake: false)
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
    #expect(await client.observe(setup.target("draft")) == .aiDevNotFound)
    try setup.install()
    #expect(await client.observe(setup.target("draft")) == report("draft", .stateReported(.draft)))
  }

  @Test("ai-dev removed while NEO runs is reported as not found in the same refresh")
  func removedWhileRunning() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
    #expect(await client.observe(setup.target("draft")) == report("draft", .stateReported(.draft)))
    try FileManager.default.removeItem(at: setup.installed)
    #expect(await client.observe(setup.target("draft")) == .aiDevNotFound)
    try setup.install()
    #expect(await client.observe(setup.target("draft")) == report("draft", .stateReported(.draft)))
  }

  @Test("the version is read once per path, size and modification date")
  func versionCached() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
    _ = await client.observe(setup.target("draft"))
    _ = await client.observe(setup.target("tasked"))
    _ = await client.observe(setup.target("implemented"))
    #expect(setup.runs.filter { $0.first == "version" }.count == 1)
    // Touching the file changes its modification date and forces a new read.
    try FileManager.default.setAttributes(
      [.modificationDate: Date(timeIntervalSinceNow: 60)], ofItemAtPath: setup.installed.path)
    _ = await client.observe(setup.target("draft"))
    #expect(setup.runs.filter { $0.first == "version" }.count == 2)
    #expect(setup.runs.count == 6)
  }

  @Test("a query that times out is timedOut")
  func queryTimeout() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = AIDevClient(
      runner: ProcessRunner(timeout: .milliseconds(500)),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(delay: "5"))
    // The version run times out first: unreadable.
    #expect(await client.observe(setup.target("draft")) == .versionUnreadable)
  }

  @Test("the project directory is unchanged afterwards (SC-007)")
  func projectUnchanged() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let before = try TestSupport.listing(setup.project)
    let client = setup.client()
    for name in Fixtures.allRealCases + ["no-such-feature", "../x"] {
      _ = await client.observe(setup.target(name))
    }
    #expect(try TestSupport.listing(setup.project) == before)
    #expect(
      try String(contentsOf: setup.project.appending(path: "README.md"), encoding: .utf8)
        == "notes\n")
  }
}

/// The real case names, shared with NEOCoreTests' list (which this target cannot import).
enum Fixtures {
  static let allRealCases = [
    "draft", "specified", "planned", "tasked", "implemented", "approved", "abandoned",
    "feature-unknown", "state-invalid", "usage-whitespace-id",
  ]
}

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

  /// The observation of a `workflow state` report for `id`, with the `workflow next` the fake replays
  /// for `id` (v0.7.0) and the all-pass doctor report (spec 004).
  private func report(_ id: String, _ outcome: WorkflowStateReport.Outcome) -> ObservationResult {
    .queried(
      featureID: id,
      FeatureReads(
        state: .report(WorkflowStateReport(featureID: id, outcome: outcome)),
        next: Self.expectedNext(id), environment: Self.expectedEnvironment))
  }

  private static func expectedNext(_ id: String) -> ReadResult<NextStepReport> {
    var directory = TestSupport.nextCases.appending(path: id)
    if !FileManager.default.fileExists(atPath: directory.path) {
      directory = TestSupport.nextCases.appending(path: "feature-unknown")
    }
    let output = (try? Data(contentsOf: directory.appending(path: "stdout"))) ?? Data()
    let exitText =
      (try? String(contentsOf: directory.appending(path: "exit"), encoding: .utf8)) ?? ""
    let exitCode = Int32(exitText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? -1
    return NextStepReport.interpret(exitCode: exitCode, standardOutput: output, requestedID: id)
  }

  private static let expectedEnvironment: ReadResult<EnvironmentReport> = {
    let output =
      (try? Data(contentsOf: TestSupport.doctorAllPass.appending(path: "stdout"))) ?? Data()
    return EnvironmentReport.interpret(exitCode: 0, standardOutput: output)
  }()

  @Test("every real case comes back as its observation", arguments: Fixtures.allRealCases)
  func realCases(name: String) async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let observation = await setup.client().observe(setup.target(name))
    let expected: ObservationResult =
      switch name {
      case "feature-unknown": report(name, .featureUnknown)
      case "state-invalid": report(name, .stateInvalid)
      case "usage-whitespace-id":
        .queried(featureID: name, FeatureReads(state: .failed(exitCode: 2)))
      default: report(name, .stateReported(WorkflowState(token: name)!))
      }
    #expect(observation == expected)
  }

  @Test("the query's argv is exactly workflow state --format json -- <id>, then next and doctor")
  func queryArgv() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    _ = await setup.client().observe(setup.target("implemented"))
    #expect(
      setup.runs == [
        ["version", "--format", "json"],
        ["workflow", "state", "--format", "json", "--", "implemented"],
        ["workflow", "next", "--format", "json", "--", "implemented"],
        ["doctor", "--format", "json"],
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
    #expect(
      setup.runs.suffix(3) == [
        ["workflow", "state", "--format", "json", "--", "--help"],
        ["workflow", "next", "--format", "json", "--", "--help"],
        ["doctor", "--format", "json"],
      ])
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
        == .queried(featureID: "not-json", FeatureReads(state: .unreadableOutput)))
    #expect(
      await client.observe(setup.target("state-exit-mismatch"))
        == .queried(featureID: "state-exit-mismatch", FeatureReads(state: .unreadableOutput)))
  }

  @Test("an id with no case comes back as the feature-unknown replay, whose id differs: unreadable")
  func idMismatch() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    #expect(
      await setup.client().observe(setup.target("no-such-feature"))
        == .queried(featureID: "no-such-feature", FeatureReads(state: .unreadableOutput)))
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
    // Two versions, and four refreshes of state, next and doctor.
    #expect(setup.runs.count == 14)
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

  // MARK: prepareLive (spec 002, research W7)

  private func client(_ setup: Setup, watchHelpCase: URL = TestSupport.watchHelpCase) -> AIDevClient
  {
    AIDevClient(
      runner: ProcessRunner(timeout: .seconds(2)),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(argvLog: setup.log, watchHelpCase: watchHelpCase))
  }

  private var automaticInUse: (Setup) -> AIDevInUse {
    { AIDevInUse(path: $0.installed.path, version: "v0.5.2", source: .automatic, usable: true) }
  }

  @Test("ready: the fake's absolute path, the project, the id and the ai-dev in use")
  func prepareLiveReady() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = client(setup)
    guard
      case .ready(let executable, let project, let featureID, let inUse) =
        await client.prepareLive(setup.target("--help"))
    else {
      Issue.record("expected ready")
      return
    }
    #expect(executable.path == setup.installed.path)
    #expect(executable.path.hasPrefix("/"))
    #expect(project.path == setup.project.path)
    #expect(featureID == "--help")
    #expect(inUse == automaticInUse(setup))
    #expect(await client.inUse == automaticInUse(setup))
    #expect(setup.runs == [["version", "--format", "json"], ["watch", "--help"]])
  }

  @Test("the probe runs once per executable, and again when the file changes")
  func probeCached() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = client(setup)
    _ = await client.prepareLive(setup.target("implemented"))
    _ = await client.prepareLive(setup.target("draft"))
    _ = await client.observe(setup.target("draft"))
    #expect(setup.runs.filter { $0 == ["watch", "--help"] }.count == 1)
    try FileManager.default.setAttributes(
      [.modificationDate: Date(timeIntervalSinceNow: 60)], ofItemAtPath: setup.installed.path)
    _ = await client.prepareLive(setup.target("implemented"))
    #expect(setup.runs.filter { $0 == ["watch", "--help"] }.count == 2)
    #expect(setup.runs.filter { $0.first == "version" }.count == 2)
  }

  @Test("a probe that exits 2 gives unsupported")
  func probeUnsupported() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let helpCase = setup.root.appending(path: "help-unsupported")
    try FileManager.default.createDirectory(at: helpCase, withIntermediateDirectories: true)
    try Data().write(to: helpCase.appending(path: "stdout"))
    try Data("ai-dev: unknown command \"watch\"\n".utf8).write(
      to: helpCase.appending(path: "stderr"))
    try Data("2\n".utf8).write(to: helpCase.appending(path: "exit"))
    let client = client(setup, watchHelpCase: helpCase)
    #expect(
      await client.prepareLive(setup.target("implemented"))
        == .unsupported(inUse: automaticInUse(setup)))
  }

  @Test("nothing chosen, a missing project, no ai-dev or a too old one give notReady")
  func prepareLiveNotReady() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = client(setup)
    #expect(
      await client.prepareLive(ObservationTarget(projectPath: nil, featureID: "draft")) == .notReady
    )
    #expect(
      await client.prepareLive(
        ObservationTarget(
          projectPath: setup.root.appending(path: "missing").path, featureID: "draft"))
        == .notReady)
    let tooOld = AIDevClient(
      runner: ProcessRunner(timeout: .seconds(2)),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(
        versionCase: TestSupport.synthetic.appending(path: "version-too-old"), argvLog: setup.log))
    #expect(await tooOld.prepareLive(setup.target("draft")) == .notReady)
    #expect(!setup.runs.contains(["watch", "--help"]))

    let empty = try Setup(installFake: false)
    defer { TestSupport.cleanUp(empty.root) }
    #expect(await self.client(empty).prepareLive(empty.target("draft")) == .notReady)
  }

  // MARK: Manual path (spec 002 research W8, FR-014, FR-015)

  /// A copy of the fake outside the search list.
  private func manualCopy(_ setup: Setup) throws -> URL {
    let directory = setup.root.appending(path: "manual")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let copy = directory.appending(path: "ai-dev")
    try FileManager.default.copyItem(at: TestSupport.fake, to: copy)
    return copy
  }

  @Test("a manual path is used for version and query, and never replaced by another ai-dev")
  func manualUsed() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
    #expect(await client.observe(setup.target("draft")) == report("draft", .stateReported(.draft)))
    let copy = try manualCopy(setup)
    await client.setManualPath(copy.path)
    // The automatic one is gone: only the manual copy can answer.
    try FileManager.default.removeItem(at: setup.installed)
    #expect(await client.observe(setup.target("draft")) == report("draft", .stateReported(.draft)))
    #expect(setup.runs.filter { $0.first == "version" }.count == 2)
    #expect(
      await client.inUse
        == AIDevInUse(
          path: copy.path, version: "v0.5.2", source: .manual(path: copy.path), usable: true))
    // The manual copy removed while NEO runs: unusable, even with an ai-dev back on the search list.
    try setup.install()
    try FileManager.default.removeItem(at: copy)
    #expect(await client.observe(setup.target("draft")) == .manualAIDevUnusable(path: copy.path))
  }

  @Test("a manual copy older than v0.4.0 gives spec 001's aiDevTooOld")
  func manualTooOld() async throws {
    let setup = try Setup(installFake: false)
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client(versionCase: TestSupport.synthetic.appending(path: "version-too-old"))
    let copy = try manualCopy(setup)
    await client.setManualPath(copy.path)
    #expect(await client.observe(setup.target("draft")) == .versionTooOld(found: "v0.3.0"))
    let inUse = await client.inUse
    #expect(inUse?.path == copy.path)
    #expect(inUse?.source == .manual(path: copy.path))
    #expect(inUse?.version == "v0.3.0")
  }

  @Test("a missing manual file is unusable, runs nothing, and the menu says so")
  func manualMissing() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
    let missing = setup.root.appending(path: "nowhere/ai-dev").path
    await client.setManualPath(missing)
    #expect(await client.observe(setup.target("draft")) == .manualAIDevUnusable(path: missing))
    #expect(
      await client.inUse
        == AIDevInUse(path: missing, version: nil, source: .manual(path: missing), usable: false))
    #expect(await client.prepareLive(setup.target("draft")) == .notReady)
    #expect(setup.runs.isEmpty)
  }

  @Test("setManualPath forgets the version and probe caches; nil restores the automatic search")
  func manualForgetsCaches() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = client(setup)
    _ = await client.prepareLive(setup.target("draft"))
    // The same file, set by hand: same cache key, so only forgetting runs version and probe again.
    await client.setManualPath(setup.installed.path)
    _ = await client.prepareLive(setup.target("draft"))
    #expect(setup.runs.filter { $0.first == "version" }.count == 2)
    #expect(setup.runs.filter { $0 == ["watch", "--help"] }.count == 2)
    #expect(await client.inUse?.source == .manual(path: setup.installed.path))
    await client.setManualPath(nil)
    #expect(await client.observe(setup.target("draft")) == report("draft", .stateReported(.draft)))
    #expect(setup.runs.filter { $0.first == "version" }.count == 3)
    #expect(await client.inUse == automaticInUse(setup))
  }

  // MARK: Code review G9 (2026-12-07)

  @Test(
    "a probe that did not complete is not cached; the next preparation probes again (G9 finding 2)")
  func probeFailureNotCached() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    // A help case whose output is over the runner's cap: the probe does not complete.
    let helpCase = setup.root.appending(path: "help-large")
    try FileManager.default.createDirectory(at: helpCase, withIntermediateDirectories: true)
    try Data(repeating: UInt8(ascii: "h"), count: 8192).write(
      to: helpCase.appending(path: "stdout"))
    try Data().write(to: helpCase.appending(path: "stderr"))
    try Data("0\n".utf8).write(to: helpCase.appending(path: "exit"))
    let client = AIDevClient(
      runner: ProcessRunner(timeout: .seconds(2), outputLimit: 4096),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(argvLog: setup.log, watchHelpCase: helpCase))
    guard case .unsupported = await client.prepareLive(setup.target("implemented")) else {
      Issue.record("expected unsupported")
      return
    }
    // The help text is normal again; the file itself did not change.
    try FileManager.default.removeItem(at: helpCase)
    try FileManager.default.copyItem(at: TestSupport.watchHelpCase, to: helpCase)
    guard case .ready = await client.prepareLive(setup.target("implemented")) else {
      Issue.record("expected ready after a probe that completes")
      return
    }
    #expect(setup.runs.filter { $0 == ["watch", "--help"] }.count == 2)
  }

  @Test(
    "with nothing chosen or the folder missing, the ai-dev in use is still located (G9 finding 4)")
  func inUseWithoutTarget() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
    #expect(
      await client.observe(ObservationTarget(projectPath: nil, featureID: nil)) == .nothingChosen)
    #expect(
      await client.inUse
        == AIDevInUse(path: setup.installed.path, version: nil, source: .automatic, usable: true))
    #expect(
      await client.observe(
        ObservationTarget(projectPath: setup.root.appending(path: "gone").path, featureID: "draft"))
        == .projectFolderMissing)
    #expect(await client.inUse?.path == setup.installed.path)
    // No process is run for it.
    #expect(!FileManager.default.fileExists(atPath: setup.log.path))
    // After a version read, the version is kept.
    _ = await client.observe(setup.target("draft"))
    _ = await client.observe(ObservationTarget(projectPath: nil, featureID: nil))
    #expect(await client.inUse == automaticInUse(setup))
    // A manual path that cannot run, with nothing chosen.
    let missing = setup.root.appending(path: "nowhere/ai-dev").path
    await client.setManualPath(missing)
    _ = await client.observe(ObservationTarget(projectPath: nil, featureID: nil))
    #expect(
      await client.inUse
        == AIDevInUse(path: missing, version: nil, source: .manual(path: missing), usable: false))
    // No ai-dev at all.
    await client.setManualPath(nil)
    try FileManager.default.removeItem(at: setup.installed)
    _ = await client.observe(ObservationTarget(projectPath: nil, featureID: nil))
    #expect(await client.inUse == nil)
  }

  @Test(
    "a preparation overtaken by setManualPath does not publish a stale ai-dev in use (G9 finding 5)"
  )
  func setManualPathDuringPreparation() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client(delay: "0.5")
    let copy = try manualCopy(setup)
    await client.setManualPath(copy.path)
    let observing = Task { await client.observe(setup.target("draft")) }
    try? await Task.sleep(for: .milliseconds(200))
    await client.setManualPath(nil)
    _ = await observing.value
    // The old preparation (the manual copy) must not leave its result as the ai-dev in use.
    let inUse = await client.inUse
    #expect(inUse == nil || inUse?.path == setup.installed.path, "\(String(describing: inUse))")
  }
}

/// The real case names, shared with NEOCoreTests' list (which this target cannot import).
enum Fixtures {
  static let allRealCases = [
    "draft", "specified", "planned", "tasked", "implemented", "approved", "abandoned",
    "feature-unknown", "state-invalid", "usage-whitespace-id",
  ]
}

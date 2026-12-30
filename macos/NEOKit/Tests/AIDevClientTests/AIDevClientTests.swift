import Foundation
import NEOCore
import Testing

@testable import AIDevClient

/// `AIDevClient.observe(_:)` through the fake ai-dev and the real `ProcessRunner`
/// (spec 006 contracts/ai-dev-project-consumption.md, spec 001 SC-007).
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

    func client(
      versionCase: URL = TestSupport.versionCase, once: URL = TestSupport.projectSnapshot,
      delay: String? = nil, outputLimit: Int = 1024 * 1024
    ) -> AIDevClient {
      AIDevClient(
        runner: ProcessRunner(timeout: .seconds(20), outputLimit: outputLimit),
        locator: AIDevLocator(searchPath: bin.path, homeDirectory: root.path, fixedDirectories: []),
        environment: TestSupport.fakeEnvironment(
          versionCase: versionCase, argvLog: log, delay: delay, projectOnceCase: once))
    }

    func target(_ id: String) -> ObservationTarget {
      ObservationTarget(projectPath: project.path, featureID: id)
    }

    var runs: [[String]] { TestSupport.runs(in: log) }
  }

  /// What the client gives when the fake replays the default case.
  private static let snapshot = Result { try TestSupport.project(TestSupport.projectSnapshot) }

  private func expectedProject() throws -> ObservationResult { .project(try Self.snapshot.get()) }

  @Test("the project comes back whole, whatever feature is chosen, from exactly one read")
  func project() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
    for id in ["implemented", "--help", "..", "no-such-feature", ""] {
      #expect(await client.observe(setup.target(id)) == (try expectedProject()), "\(id)")
    }
    let read = ["watch", "--format", "json", "--once"]
    #expect(setup.runs == [["version", "--format", "json"]] + Array(repeating: read, count: 5))
  }

  @Test(
    "each --once answer gives its observation",
    arguments: [
      (
        "project-once-stopped",
        ObservationResult.projectUnreadable(
          detail: "cannot read specs: permission denied")
      ),
      ("project-malformed-setup", .projectFailed(.unreadable)),
      ("project-malformed-feature", .projectFailed(.unreadable)),
      ("project-repeated-id", .projectFailed(.unreadable)),
      ("usage", .projectFailed(.exit2)), ("not-json", .projectFailed(.unreadable)),
    ])
  func onceAnswers(name: String, expected: ObservationResult) async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client(once: TestSupport.syntheticWatchCases.appending(path: name))
    #expect(await client.observe(setup.target("f")) == expected)
  }

  @Test("an empty folder is a project without features")
  func emptyProject() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client(
      once: TestSupport.realFixturesV070.appending(path: "watch/project-empty"))
    guard case .project(let project) = await client.observe(setup.target("")) else {
      Issue.record("not a project")
      return
    }
    #expect(project.features.isEmpty)
  }

  @Test("a read that does not end, does not start or prints too much")
  func processFailures() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    // The timeout leaves the version read room on a busy CI runner; the delay is far beyond it.
    let slow = AIDevClient(
      runner: ProcessRunner(timeout: .seconds(3)),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(onceDelay: "30"))
    #expect(await slow.observe(setup.target("f")) == .projectFailed(.timedOut))
    #expect(
      await setup.client(outputLimit: 4096).observe(setup.target("f"))
        == .projectFailed(.unreadable))

    // A process cannot start in a folder it cannot enter. The version is already known.
    let client = setup.client()
    #expect(await client.observe(setup.target("f")) == (try expectedProject()))
    let mode = { (permissions: Int) in
      try FileManager.default.setAttributes(
        [.posixPermissions: permissions], ofItemAtPath: setup.project.path)
    }
    try mode(0o000)
    defer { try? mode(0o755) }
    #expect(await client.observe(setup.target("f")) == .projectFailed(.launchFailed))
    try mode(0o755)
    #expect(await client.observe(setup.target("f")) == (try expectedProject()))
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

  @Test("an empty project path → nothing chosen, no process started")
  func nothingChosen() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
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
    #expect(await client.observe(setup.target("draft")) == (try expectedProject()))
  }

  @Test("ai-dev removed while NEO runs is reported as not found in the same refresh")
  func removedWhileRunning() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = setup.client()
    #expect(await client.observe(setup.target("draft")) == (try expectedProject()))
    try FileManager.default.removeItem(at: setup.installed)
    #expect(await client.observe(setup.target("draft")) == .aiDevNotFound)
    try setup.install()
    #expect(await client.observe(setup.target("draft")) == (try expectedProject()))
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
    // Two versions and four reads.
    #expect(setup.runs.count == 6)
  }

  @Test("a version that times out is unreadable")
  func versionTimeout() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = AIDevClient(
      runner: ProcessRunner(timeout: .milliseconds(500)),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(delay: "5"))
    #expect(await client.observe(setup.target("draft")) == .versionUnreadable)
  }

  @Test("the project directory is unchanged afterwards (SC-007)")
  func projectUnchanged() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let before = try TestSupport.listing(setup.project)
    let client = setup.client()
    for name in ["implemented", "no-such-feature", "../x"] {
      _ = await client.observe(setup.target(name))
    }
    #expect(try TestSupport.listing(setup.project) == before)
    #expect(
      try String(contentsOf: setup.project.appending(path: "README.md"), encoding: .utf8)
        == "notes\n")
  }

  // MARK: guide (spec 006 research P5)

  private func guideClient(
    _ setup: Setup, _ guideCase: URL, delay: String? = nil, timeout: Duration = .seconds(20)
  ) -> AIDevClient {
    AIDevClient(
      runner: ProcessRunner(timeout: timeout),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(
        argvLog: setup.log, guideCase: guideCase, guideDelay: delay))
  }

  @Test("the guide of a feature comes from exactly one command, with the id after --")
  func guide() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = guideClient(setup, TestSupport.guideCases.appending(path: "tasked"))
    let result = await client.guide(project: setup.project.path, featureID: "tasked")
    guard case .report(let report) = result else {
      Issue.record("not a report: \(result)")
      return
    }
    #expect(report.featureID == "tasked")
    #expect(report.outcome == .stepRecommended)
    #expect(
      setup.runs == [
        ["version", "--format", "json"], ["workflow", "guide", "--format", "json", "--", "tasked"],
      ])
  }

  @Test("an id that looks like an option reaches ai-dev as an id")
  func guideOptionLikeID() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let guideCase = setup.root.appending(path: "option-like")
    let arguments = ["workflow", "guide", "--format", "json", "--", "--help"]
    try TestSupport.writeCase(
      Data(
        #"{"schema_version":"ai-dev.workflow-guide/v1","feature_id":"--help","outcome":"feature_unknown","templates":[],"statement":"s"}"#
          .utf8), exitCode: 1, at: guideCase)
    try Data((arguments.joined(separator: "\n") + "\n").utf8)
      .write(to: guideCase.appending(path: "argv"))
    let client = guideClient(setup, guideCase)
    #expect(
      await client.guide(project: setup.project.path, featureID: "--help")
        == .report(
          GuideReport(featureID: "--help", outcome: .featureUnknown, templates: [], statement: "s"))
    )
    #expect(setup.runs.last == arguments)
  }

  @Test("a guide that fails: exit 2, unreadable output, a timeout, no ai-dev")
  func guideFailures() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let project = setup.project.path
    #expect(
      await guideClient(setup, TestSupport.guideCases.appending(path: "usage-whitespace-id"))
        .guide(project: project, featureID: " ") == .failed(.exit2))
    let broken = TestSupport.synthetic.appending(path: "workflow-guide/missing-statement")
    let id = try #require(
      try String(contentsOf: broken.appending(path: "argv"), encoding: .utf8)
        .split(separator: "\n").last)
    #expect(
      await guideClient(setup, broken).guide(project: project, featureID: String(id))
        == .failed(.unreadable))
    let tasked = TestSupport.guideCases.appending(path: "tasked")
    #expect(
      await guideClient(setup, tasked, delay: "30", timeout: .seconds(3))
        .guide(project: project, featureID: "tasked") == .failed(.timedOut))
    try FileManager.default.removeItem(at: setup.installed)
    #expect(
      await guideClient(setup, tasked).guide(project: project, featureID: "tasked")
        == .failed(.launchFailed))
  }

  // MARK: prepareLive (spec 002, research W7)

  private func client(_ setup: Setup, watchHelpCase: URL = TestSupport.watchHelpCase) -> AIDevClient
  {
    AIDevClient(
      runner: ProcessRunner(timeout: .seconds(20)),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(argvLog: setup.log, watchHelpCase: watchHelpCase))
  }

  private var automaticInUse: (Setup) -> AIDevInUse {
    { AIDevInUse(path: $0.installed.path, version: "v0.5.2", source: .automatic, usable: true) }
  }

  @Test("ready: the fake's absolute path, the project and the ai-dev in use")
  func prepareLiveReady() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = client(setup)
    guard
      case .ready(let executable, let project, let inUse) =
        await client.prepareLive(projectPath: setup.project.path)
    else {
      Issue.record("expected ready")
      return
    }
    #expect(executable.path == setup.installed.path)
    #expect(executable.path.hasPrefix("/"))
    #expect(project.path == setup.project.path)
    #expect(inUse == automaticInUse(setup))
    #expect(await client.inUse == automaticInUse(setup))
    #expect(setup.runs == [["version", "--format", "json"], ["watch", "--help"]])
  }

  @Test("the probe runs once per executable, and again when the file changes")
  func probeCached() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = client(setup)
    _ = await client.prepareLive(projectPath: setup.project.path)
    _ = await client.prepareLive(projectPath: setup.project.path)
    _ = await client.observe(setup.target("draft"))
    #expect(setup.runs.filter { $0 == ["watch", "--help"] }.count == 1)
    try FileManager.default.setAttributes(
      [.modificationDate: Date(timeIntervalSinceNow: 60)], ofItemAtPath: setup.installed.path)
    _ = await client.prepareLive(projectPath: setup.project.path)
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
      await client.prepareLive(projectPath: setup.project.path)
        == .unsupported(inUse: automaticInUse(setup)))
  }

  @Test("nothing chosen, a missing project, no ai-dev or a too old one give notReady")
  func prepareLiveNotReady() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = client(setup)
    #expect(
      await client.prepareLive(projectPath: nil) == .notReady
    )
    #expect(
      await client.prepareLive(projectPath: setup.root.appending(path: "missing").path)
        == .notReady)
    let tooOld = AIDevClient(
      runner: ProcessRunner(timeout: .seconds(20)),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(
        versionCase: TestSupport.synthetic.appending(path: "version-too-old"), argvLog: setup.log))
    #expect(await tooOld.prepareLive(projectPath: setup.project.path) == .notReady)
    #expect(!setup.runs.contains(["watch", "--help"]))

    let empty = try Setup(installFake: false)
    defer { TestSupport.cleanUp(empty.root) }
    #expect(await self.client(empty).prepareLive(projectPath: empty.project.path) == .notReady)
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
    #expect(await client.observe(setup.target("draft")) == (try expectedProject()))
    let copy = try manualCopy(setup)
    await client.setManualPath(copy.path)
    // The automatic one is gone: only the manual copy can answer.
    try FileManager.default.removeItem(at: setup.installed)
    #expect(await client.observe(setup.target("draft")) == (try expectedProject()))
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
    #expect(await client.prepareLive(projectPath: setup.project.path) == .notReady)
    #expect(setup.runs.isEmpty)
  }

  @Test("setManualPath forgets the version and probe caches; nil restores the automatic search")
  func manualForgetsCaches() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let client = client(setup)
    _ = await client.prepareLive(projectPath: setup.project.path)
    // The same file, set by hand: same cache key, so only forgetting runs version and probe again.
    await client.setManualPath(setup.installed.path)
    _ = await client.prepareLive(projectPath: setup.project.path)
    #expect(setup.runs.filter { $0.first == "version" }.count == 2)
    #expect(setup.runs.filter { $0 == ["watch", "--help"] }.count == 2)
    #expect(await client.inUse?.source == .manual(path: setup.installed.path))
    await client.setManualPath(nil)
    #expect(await client.observe(setup.target("draft")) == (try expectedProject()))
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
      runner: ProcessRunner(timeout: .seconds(20), outputLimit: 4096),
      locator: AIDevLocator(
        searchPath: setup.bin.path, homeDirectory: setup.root.path, fixedDirectories: []),
      environment: TestSupport.fakeEnvironment(argvLog: setup.log, watchHelpCase: helpCase))
    guard case .unsupported = await client.prepareLive(projectPath: setup.project.path) else {
      Issue.record("expected unsupported")
      return
    }
    // The help text is normal again; the file itself did not change.
    try FileManager.default.removeItem(at: helpCase)
    try FileManager.default.copyItem(at: TestSupport.watchHelpCase, to: helpCase)
    guard case .ready = await client.prepareLive(projectPath: setup.project.path) else {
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

  // MARK: approve and abandon (spec 008 research H3 and H4)

  private func command(
    _ setup: Setup, feature: String = "approve-implemented", state: WorkflowState = .implemented,
    reason: String = "fixture capture"
  ) throws -> GateCommand {
    try #require(
      GateCommand(
        verb: .approve, executable: setup.installed.path, featureID: feature, state: state,
        approver: "fixtures@example.invalid", reason: reason))
  }

  private func gateClient(
    _ setup: Setup, _ approveCase: URL, delay: String? = nil, runner: ProcessRunner? = nil
  ) -> AIDevClient {
    var environment = TestSupport.fakeEnvironment(argvLog: setup.log, delay: delay)
    environment["FAKE_AIDEV_APPROVE_CASE"] = approveCase.path
    return AIDevClient(
      runner: runner
        ?? ProcessRunner(timeout: delay == nil ? .seconds(20) : .milliseconds(500)),
      // Nothing to find: a command carries its own path.
      locator: AIDevLocator(searchPath: "", homeDirectory: setup.root.path, fixedDirectories: []),
      environment: environment)
  }

  private static let approveCases = TestSupport.realFixturesV070.appending(path: "workflow-approve")

  @Test("a decision runs one process: the command's own path and arguments, and nothing else")
  func decision() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let command = try command(setup)
    let run = await gateClient(setup, Self.approveCases.appending(path: "transition-applied"))
      .run(command, project: setup.project.path)
    #expect(run.approvedFeature == "approve-implemented")
    #expect(setup.runs == [command.arguments])
    #expect(try TestSupport.listing(setup.project) == ["README.md"])
  }

  @Test("ai-dev's standard error is kept with a refusal")
  func decisionWarnings() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let command = try command(setup, feature: "persistence-failed")
    let run = await gateClient(
      setup, TestSupport.synthetic.appending(path: "workflow-approve/persistence-failed")
    ).run(command, project: setup.project.path)
    guard case .notApplied(let report) = run.verdict else {
      Issue.record("not a refusal: \(run)")
      return
    }
    #expect(report.outcome == .persistenceFailed)
    #expect(run.warnings.contains("human gate not persisted"))
  }

  @Test("a hostile name is one argument, in the project's folder, and nothing of it is run")
  func hostileDecision() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    // printf shows where each argument ends; pwd shows the folder.
    let hostile = "004-$(touch x)"
    let command = try command(setup, feature: hostile)
    _ = await gateClient(setup, setup.root).run(command, project: setup.project.path)
    #expect(setup.runs == [command.arguments])
    #expect(command.arguments.contains(hostile))
    let folder = try #require(
      GateCommand(
        verb: .approve, executable: "/bin/pwd", featureID: hostile, state: .draft, approver: "a",
        reason: ""))
    _ = await gateClient(setup, setup.root).run(folder, project: setup.project.path)
    #expect(try TestSupport.listing(setup.project) == ["README.md"])
  }

  @Test("no answer in time is unknown; a program that is gone was not run; neither is tried again")
  func decisionFailures() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let applied = Self.approveCases.appending(path: "transition-applied")
    let late = await gateClient(setup, applied, delay: "30")
      .run(try command(setup), project: setup.project.path)
    #expect(late.verdict == .unknown)
    // A busy computer may end the fake before it writes its line.
    let runs = setup.runs.count
    #expect(runs <= 1)
    let command = try command(setup)
    try FileManager.default.removeItem(at: setup.installed)
    let gone = await gateClient(setup, applied).run(command, project: setup.project.path)
    #expect(gone.verdict == .notRun)
    #expect(setup.runs.count == runs)
  }

  @Test("exit code 2 is unknown even after a committed decision, and its message is kept (FR-014)")
  func committedThenExit2() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let command = try command(setup, feature: "committed-then-exit-2")
    let run = await gateClient(
      setup, TestSupport.synthetic.appending(path: "workflow-approve/committed-then-exit-2")
    ).run(command, project: setup.project.path)
    #expect(run.verdict == .unknown)
    #expect(run.approvedFeature == nil)
    #expect(run.warnings.contains("synthetic failure"))
    #expect(setup.runs == [command.arguments])
  }

  @Test(
    "an answer that cannot be read is unknown, with any exit code, and is not asked for again",
    arguments: ["", "not json", "{}", "{\"feature_id\":\"approve-implemented\"}"],
    [0, 1, 143] as [Int32])
  func unreadableDecision(output: String, exitCode: Int32) async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let command = try command(setup)
    let answer = setup.root.appending(path: "answer")
    try TestSupport.writeCase(Data(output.utf8), exitCode: exitCode, at: answer)
    try Data((command.arguments.joined(separator: "\n") + "\n").utf8)
      .write(to: answer.appending(path: "argv"))
    let run = await gateClient(setup, answer).run(command, project: setup.project.path)
    #expect(run.verdict == .unknown)
    #expect(setup.runs == [command.arguments])
  }

  @Test("too much output is unknown, also when the decision was applied")
  func tooMuchDecisionOutput() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let command = try command(setup)
    let run = await gateClient(
      setup, Self.approveCases.appending(path: "transition-applied"),
      runner: ProcessRunner(timeout: .seconds(20), outputLimit: 20)
    ).run(command, project: setup.project.path)
    #expect(run.verdict == .unknown)
    #expect(setup.runs == [command.arguments])
  }

  @Test("a command ended by a signal is unknown")
  func killedDecision() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let command = try command(setup)
    let runner = ProcessRunner(timeout: .seconds(20))
    let client = gateClient(
      setup, Self.approveCases.appending(path: "transition-applied"), delay: "3", runner: runner)
    async let running = client.run(command, project: setup.project.path)
    let deadline = ContinuousClock.now + .seconds(15)
    while setup.runs.isEmpty, ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(10))
    }
    let child = try #require(await runner.lastProcessIdentifier)
    #expect(kill(child, SIGKILL) == 0)
    #expect(await running.verdict == .unknown)
    #expect(setup.runs == [command.arguments])
  }
}

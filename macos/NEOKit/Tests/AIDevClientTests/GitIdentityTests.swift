import Foundation
import Testing

@testable import AIDevClient

/// spec 008 research H7; FR-018 to FR-020.
struct GitIdentityTests {
  private static let fakeDirectory = TestSupport.repositoryRoot.appending(path: "fixtures/fake-git")

  /// What the fake answers with these bytes and exit code.
  private func answer(_ bytes: Data?, exitCode: Int32 = 0) async throws -> String? {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    var environment = ["PATH": "/usr/bin:/bin", "FAKE_GIT_EXIT": "\(exitCode)"]
    if let bytes {
      let output = directory.appending(path: "output")
      try bytes.write(to: output)
      environment["FAKE_GIT_OUTPUT"] = output.path
    }
    return await GitIdentity(
      runner: ProcessRunner(timeout: .seconds(20)), directories: [Self.fakeDirectory.path],
      environment: environment
    ).userEmail(in: directory.path)
  }

  // MARK: Which git

  /// A folder with an executable file called git, or a link to `target`.
  private func folder(_ name: String, in parent: URL, linkTo target: String? = nil) throws -> String
  {
    let folder = parent.appending(path: name)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appending(path: "git").path
    if let target {
      try FileManager.default.createSymbolicLink(atPath: file, withDestinationPath: target)
    } else {
      FileManager.default.createFile(
        atPath: file, contents: Data("never run\n".utf8), attributes: [.posixPermissions: 0o755])
    }
    return folder.path
  }

  @Test("PATH first, then the usual folders, then Apple's own copies")
  func searchOrder() {
    #expect(
      GitIdentity.searchDirectories(searchPath: "/a:relative::/b", homeDirectory: "/home") == [
        "/a", "/b", "/home/.local/bin", "/opt/homebrew/bin", "/usr/local/bin",
        "/Library/Developer/CommandLineTools/usr/bin",
        "/Applications/Xcode.app/Contents/Developer/usr/bin",
      ])
  }

  @Test("the first executable git wins; one that is not executable is skipped")
  func first() throws {
    let root = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(root) }
    let plain = try folder("plain", in: root)
    try FileManager.default.setAttributes(
      [.posixPermissions: 0o644], ofItemAtPath: plain + "/git")
    let one = try folder("one", in: root)
    let two = try folder("two", in: root)
    #expect(GitIdentity(directories: [plain, one, two]).locate()?.path == one + "/git")
    #expect(GitIdentity(directories: [plain, root.path]).locate() == nil)
  }

  @Test(
    "Apple's launcher is never chosen, not even when it is the only one",
    arguments: ["/usr/bin", "/usr/bin/", "/usr//bin", "/usr/local/../bin", "/USR/bin"])
  func launcher(directory: String) {
    #expect(GitIdentity(directories: [directory]).locate() == nil)
  }

  @Test("a link to Apple's launcher is skipped too, and the next git is used")
  func linkedLauncher() throws {
    let root = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(root) }
    let linked = try folder("linked", in: root, linkTo: "/usr/bin/git")
    let real = try folder("real", in: root)
    #expect(GitIdentity(directories: [linked]).locate() == nil)
    #expect(GitIdentity(directories: ["/usr/bin", linked, real]).locate()?.path == real + "/git")
  }

  @Test("without git there is no value")
  func noGit() async throws {
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    #expect(await GitIdentity(directories: []).userEmail(in: directory.path) == nil)
  }

  // MARK: What is run

  @Test("the arguments are fixed, the folder is the project's, and no GIT_ variable gets through")
  func invocation() async throws {
    let project = try TestSupport.temporaryDirectory("neo project")
    defer { TestSupport.cleanUp(project) }
    let log = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(log) }
    let identity = GitIdentity(
      runner: ProcessRunner(timeout: .seconds(20)), directories: [Self.fakeDirectory.path],
      environment: [
        "PATH": "/usr/bin:/bin", "GIT_DIR": "/elsewhere", "GIT_CONFIG_GLOBAL": "/elsewhere",
        "FAKE_GIT_LOG": log.appending(path: "log").path,
      ])
    _ = await identity.userEmail(in: project.path)
    let text = try String(contentsOf: log.appending(path: "log"), encoding: .utf8)
    #expect(
      text == "arg:config\narg:--null\narg:--get\narg:user.email\nfolder:\(project.path)\n")
    #expect(try TestSupport.listing(project).isEmpty)
  }

  @Test("a project folder that is gone gives no value")
  func missingProject() async {
    let identity = GitIdentity(directories: [Self.fakeDirectory.path])
    #expect(await identity.userEmail(in: "/no/such/neo/project") == nil)
  }

  // MARK: What it answers

  @Test("one value is used, cleaned like typed text")
  func value() async throws {
    #expect(try await answer(Data("ana@example.invalid\0".utf8)) == "ana@example.invalid")
    #expect(
      try await answer(Data(" ana\u{202E}\n@example.invalid \0".utf8)) == "ana @example.invalid")
  }

  @Test("no value, a failure, or an answer that is not one readable value gives none")
  func noValue() async throws {
    let value = Data("ana@example.invalid\0".utf8)
    #expect(try await answer(nil, exitCode: 1) == nil)
    for code: Int32 in [1, 2, 128] {
      #expect(try await answer(value, exitCode: code) == nil, "exit \(code)")
    }
    let unreadable: [Data] = [
      Data(), Data("\0".utf8), Data(" \n\0".utf8), Data("ana@example.invalid".utf8),
      Data("a@example.invalid\0b@example.invalid\0".utf8), Data([0xFF, 0xFE, 0x61, 0x00]),
    ]
    for bytes in unreadable {
      #expect(try await answer(bytes) == nil, "\(Array(bytes))")
    }
  }

  @Test("NEO waits 3 s at most")
  func timeout() async throws {
    #expect(await GitIdentity().runner.timeout == .seconds(3))
    let directory = try TestSupport.temporaryDirectory()
    defer { TestSupport.cleanUp(directory) }
    let output = directory.appending(path: "output")
    try Data("ana@example.invalid\0".utf8).write(to: output)
    let identity = GitIdentity(
      runner: ProcessRunner(timeout: .milliseconds(500)), directories: [Self.fakeDirectory.path],
      environment: [
        "PATH": "/usr/bin:/bin", "FAKE_GIT_DELAY": "30", "FAKE_GIT_OUTPUT": output.path,
      ])
    let start = ContinuousClock.now
    #expect(await identity.userEmail(in: directory.path) == nil)
    // Far from the fake's 30 s, also on a busy CI runner.
    #expect(ContinuousClock.now - start < .seconds(20))
  }
}

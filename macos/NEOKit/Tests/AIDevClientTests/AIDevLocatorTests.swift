import Foundation
import Testing

@testable import AIDevClient

/// Research R8, FR-012.
struct AIDevLocatorTests {
  /// A sandbox with directories `p1`, `p2`, a home with `.local/bin`, and fixed `brew`, `local`.
  private struct Sandbox {
    let root: URL
    var p1: URL { root.appending(path: "p1") }
    var p2: URL { root.appending(path: "p2") }
    var home: URL { root.appending(path: "home") }
    var localBin: URL { home.appending(path: ".local/bin") }
    var brew: URL { root.appending(path: "brew") }
    var usrLocal: URL { root.appending(path: "usr-local") }

    init() throws {
      root = try TestSupport.temporaryDirectory("neo-locator")
      for directory in [p1, p2, localBin, brew, usrLocal] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      }
    }

    func locator(path: String?, manualPath: String? = nil) -> AIDevLocator {
      AIDevLocator(
        searchPath: path, homeDirectory: home.path, fixedDirectories: [brew.path, usrLocal.path],
        manualPath: manualPath)
    }

    @discardableResult
    func executable(in directory: URL, mode: Int = 0o755) throws -> URL {
      let file = directory.appending(path: "ai-dev")
      // Never executed: only its type and permissions matter.
      try "placeholder\n".write(to: file, atomically: true, encoding: .utf8)
      try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: file.path)
      return file
    }
  }

  @Test("the process PATH comes first, in order")
  func pathFirst() throws {
    let box = try Sandbox()
    defer { TestSupport.cleanUp(box.root) }
    try box.executable(in: box.p2)
    try box.executable(in: box.localBin)
    #expect(
      box.locator(path: "\(box.p1.path):\(box.p2.path)").locate()?.path
        == box.p2.appending(path: "ai-dev").path)
    try box.executable(in: box.p1)
    #expect(
      box.locator(path: "\(box.p1.path):\(box.p2.path)").locate()?.path
        == box.p1.appending(path: "ai-dev").path)
  }

  @Test("then ~/.local/bin, /opt/homebrew/bin, /usr/local/bin")
  func fixedOrder() throws {
    let box = try Sandbox()
    defer { TestSupport.cleanUp(box.root) }
    try box.executable(in: box.usrLocal)
    #expect(
      box.locator(path: box.p1.path).locate()?.path == box.usrLocal.appending(path: "ai-dev").path)
    try box.executable(in: box.brew)
    #expect(
      box.locator(path: box.p1.path).locate()?.path == box.brew.appending(path: "ai-dev").path)
    try box.executable(in: box.localBin)
    #expect(
      box.locator(path: box.p1.path).locate()?.path == box.localBin.appending(path: "ai-dev").path)
  }

  @Test("the default fixed directories are /opt/homebrew/bin and /usr/local/bin")
  func defaultFixedDirectories() {
    #expect(AIDevLocator.defaultFixedDirectories == ["/opt/homebrew/bin", "/usr/local/bin"])
  }

  @Test("a directory named ai-dev, a non-executable file and a dangling symlink are skipped")
  func skipped() throws {
    let box = try Sandbox()
    defer { TestSupport.cleanUp(box.root) }
    try FileManager.default.createDirectory(
      at: box.p1.appending(path: "ai-dev"), withIntermediateDirectories: true)
    try box.executable(in: box.p2, mode: 0o644)
    try FileManager.default.createSymbolicLink(
      at: box.localBin.appending(path: "ai-dev"),
      withDestinationURL: box.root.appending(path: "gone"))
    let found = try box.executable(in: box.usrLocal)
    #expect(box.locator(path: "\(box.p1.path):\(box.p2.path)").locate()?.path == found.path)
  }

  @Test("a symlink to an executable is accepted, and its own path is returned")
  func symlinkAccepted() throws {
    let box = try Sandbox()
    defer { TestSupport.cleanUp(box.root) }
    let target = try box.executable(in: box.usrLocal)
    let link = box.brew.appending(path: "ai-dev")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
    #expect(box.locator(path: nil).locate()?.path == link.path)
  }

  @Test("empty and relative PATH entries are skipped")
  func relativeSkipped() throws {
    let box = try Sandbox()
    defer { TestSupport.cleanUp(box.root) }
    let found = try box.executable(in: box.p2)
    // A relative entry naming p1 relative to the current directory must not be searched.
    let previous = FileManager.default.currentDirectoryPath
    FileManager.default.changeCurrentDirectoryPath(box.root.path)
    defer { FileManager.default.changeCurrentDirectoryPath(previous) }
    try box.executable(in: box.p1)
    #expect(box.locator(path: "::p1:.:\(box.p2.path)").locate()?.path == found.path)
  }

  @Test("nothing found → nil; the result is an absolute path")
  func nothingFound() throws {
    let box = try Sandbox()
    defer { TestSupport.cleanUp(box.root) }
    #expect(box.locator(path: box.p1.path).locate() == nil)
    try box.executable(in: box.p1)
    let found = try #require(box.locator(path: box.p1.path).locate())
    #expect(found.path.hasPrefix("/"))
  }

  // MARK: Manual path (spec 002 research W8, Q2, FR-014)

  @Test("a manual path to an executable regular file is found, marked as manual")
  func manualFound() throws {
    let box = try Sandbox()
    defer { TestSupport.cleanUp(box.root) }
    let elsewhere = box.root.appending(path: "elsewhere")
    try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
    let manual = try box.executable(in: elsewhere)
    try box.executable(in: box.p1)
    #expect(
      box.locator(path: box.p1.path, manualPath: manual.path).resolve()
        == .found(URL(fileURLWithPath: manual.path), .manual(path: manual.path)))
  }

  @Test(
    "a missing file, a directory, a non-executable file or a relative path is unusable, even with an ai-dev on PATH and in ~/.local/bin"
  )
  func manualUnusable() throws {
    let box = try Sandbox()
    defer { TestSupport.cleanUp(box.root) }
    try box.executable(in: box.p1)
    try box.executable(in: box.localBin)
    let directory = box.root.appending(path: "a-directory")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let notExecutable = box.root.appending(path: "not-executable")
    try FileManager.default.createDirectory(at: notExecutable, withIntermediateDirectories: true)
    let plain = try box.executable(in: notExecutable, mode: 0o644)
    for manual in [
      box.root.appending(path: "missing/ai-dev").path, directory.path, plain.path, "p1/ai-dev",
    ] {
      #expect(
        box.locator(path: box.p1.path, manualPath: manual).resolve() == .manualUnusable(manual),
        "\(manual)")
    }
  }

  @Test("with no manual path, or an empty one, the automatic search is unchanged")
  func automaticUnchanged() throws {
    let box = try Sandbox()
    defer { TestSupport.cleanUp(box.root) }
    #expect(box.locator(path: box.p1.path).resolve() == .notFound)
    let found = try box.executable(in: box.brew)
    for manual in [nil, ""] as [String?] {
      #expect(
        box.locator(path: box.p1.path, manualPath: manual).resolve()
          == .found(URL(fileURLWithPath: found.path), .automatic))
    }
    try box.executable(in: box.p1)
    #expect(
      box.locator(path: box.p1.path).resolve()
        == .found(URL(fileURLWithPath: box.p1.appending(path: "ai-dev").path), .automatic))
  }

  // MARK: The PATH ai-dev receives (spec 006, owner's decision of 2026-12-22)

  private let finder = "/usr/bin:/bin:/usr/sbin:/sbin"

  private func childPath(_ environment: [String: String]) -> String? {
    AIDevLocator(searchPath: nil, homeDirectory: "/Users/me")
      .childEnvironment(from: environment)["PATH"]
  }

  @Test("the three folders go after what PATH already had, each one once")
  func childPathAdded() {
    let added = "/Users/me/.local/bin:/opt/homebrew/bin:/usr/local/bin"
    #expect(childPath(["PATH": finder]) == "\(finder):\(added)")
    #expect(
      childPath(["PATH": "/opt/homebrew/bin:/usr/bin"])
        == "/opt/homebrew/bin:/usr/bin:/Users/me/.local/bin:/usr/local/bin")
    #expect(childPath(["PATH": added]) == added)
  }

  @Test("without a PATH, the system's folders come first")
  func childPathMissing() {
    let expected = "\(finder):/Users/me/.local/bin:/opt/homebrew/bin:/usr/local/bin"
    #expect(childPath([:]) == expected)
    #expect(childPath(["PATH": ""]) == expected)
  }

  @Test("no other variable changes")
  func childOtherVariables() {
    var child = AIDevLocator(searchPath: nil, homeDirectory: "/Users/me")
      .childEnvironment(from: ["HOME": "/Users/me", "LANG": "es", "PATH": "/bin"])
    child["PATH"] = nil
    #expect(child == ["HOME": "/Users/me", "LANG": "es"])
  }

  @Test("the client gives it to every ai-dev process, unless a test sets the whole environment")
  func clientEnvironment() {
    let locator = AIDevLocator(homeDirectory: "/Users/me")
    #expect(
      AIDevClient(locator: locator).environment
        == locator.childEnvironment(from: ProcessInfo.processInfo.environment))
    #expect(AIDevClient(environment: ["PATH": "/x"]).environment == ["PATH": "/x"])
  }
}

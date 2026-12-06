import Foundation
import Testing

/// One fixture case directory: `argv`, `stdout`, `stderr` and `exit`
/// (contracts/fixtures-and-fake.md).
struct FixtureCase: Sendable {
  var name: String
  var argv: [String]
  var standardOutput: Data
  var standardError: Data
  var exitCode: Int32
}

struct FixtureError: Error, CustomStringConvertible {
  var description: String
}

/// Locates and loads the shared fixtures from the repository (research R18).
enum Fixtures {
  /// The repository root: this file is `macos/NEOKit/Tests/NEOCoreTests/Fixtures.swift`.
  static let repositoryRoot: URL = {
    var url = URL(fileURLWithPath: #filePath)
    for _ in 0..<5 { url.deleteLastPathComponent() }
    return url
  }()

  /// Real outputs of ai-dev v0.5.2, captured by `scripts/capture-fixtures.sh`.
  static let real = repositoryRoot.appending(path: "fixtures/ai-dev/v0.5.2")
  /// Hand-written cases a real ai-dev cannot produce on demand.
  static let synthetic = repositoryRoot.appending(path: "fixtures/fake-ai-dev/synthetic")

  /// The nine `workflow state` cases of SC-004 (the seven states, `feature-unknown`, `state-invalid`).
  static let stateCaseNames = [
    "draft", "specified", "planned", "tasked", "implemented", "approved", "abandoned",
  ]
  static let sc004CaseNames = stateCaseNames + ["feature-unknown", "state-invalid"]

  static func load(_ directory: URL) throws -> FixtureCase {
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory),
      isDirectory.boolValue
    else {
      throw FixtureError(
        description:
          "Fixture directory missing: \(directory.path). Capture the real fixtures with "
          + "scripts/capture-fixtures.sh (quickstart §2).")
    }
    func read(_ file: String) throws -> Data {
      do {
        return try Data(contentsOf: directory.appending(path: file))
      } catch {
        throw FixtureError(description: "Fixture file missing: \(directory.path)/\(file)")
      }
    }
    let argvText = String(decoding: try read("argv"), as: UTF8.self)
    var argv = argvText.components(separatedBy: "\n")
    if argv.last == "" { argv.removeLast() }
    let exitText = String(decoding: try read("exit"), as: UTF8.self)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard let exitCode = Int32(exitText) else {
      throw FixtureError(description: "Invalid exit file in \(directory.path): \(exitText)")
    }
    return FixtureCase(
      name: directory.lastPathComponent,
      argv: argv,
      standardOutput: try read("stdout"),
      standardError: try read("stderr"),
      exitCode: exitCode)
  }

  static func workflowState(_ name: String) throws -> FixtureCase {
    try load(real.appending(path: "workflow-state/\(name)"))
  }

  static func version() throws -> FixtureCase {
    try load(real.appending(path: "version"))
  }

  static func synthetic(_ name: String) throws -> FixtureCase {
    try load(synthetic.appending(path: name))
  }
}

struct FixturesTests {
  @Test("the real fixtures have every case of the contract")
  func realCasesPresent() throws {
    for name in Fixtures.sc004CaseNames + ["usage-whitespace-id", "option-like-id"] {
      let fixture = try Fixtures.workflowState(name)
      // FR-010, FR-011: the feature id is the last argument, right after `--`.
      #expect(Array(fixture.argv.dropLast()) == ["workflow", "state", "--format", "json", "--"])
    }
    #expect(try Fixtures.version().argv == ["version", "--format", "json"])
  }

  @Test("a missing fixture directory fails with a clear message")
  func missingDirectory() {
    #expect(throws: FixtureError.self) {
      try Fixtures.load(Fixtures.real.appending(path: "no-such-case"))
    }
  }
}

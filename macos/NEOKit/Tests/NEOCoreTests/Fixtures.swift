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

  // MARK: ai-dev watch (spec 002, contracts/fixtures-and-fake.md)

  /// The real `watch` cases captured from ai-dev v0.5.2.
  static let realWatchCaseNames = [
    "help", "snapshot-implemented", "snapshot-feature-unknown", "snapshot-option-like-id",
    "snapshot-state-invalid", "usage-dotdot", "whitespace-id", "approval-live",
  ]

  /// The hand-written `watch` cases; every one observes the feature id `implemented`, except `usage`,
  /// `next-step-changed` (`planned`) and `environment-changed` (`approved`).
  static let syntheticWatchCaseNames = [
    "seq-gap", "repeat-seq", "resync", "no-snapshot-first", "other-schema", "not-json",
    "unknown-event-and-members", "feature-removed", "other-feature", "watch-unavailable",
    "project-gone", "internal-error", "approval-without-gate", "usage",
    // spec 004
    "next-step-changed", "environment-changed", "approval-abandonment", "next-malformed",
  ]

  /// The whole-project cases (spec 006): `realV070`'s and the hand-written ones.
  static let realProjectCaseNames = ["project-snapshot", "project-empty", "project-approval-live"]
  static let syntheticProjectCaseNames = [
    "project-several", "project-events", "project-unknown-feature-event", "project-malformed-setup",
    "project-malformed-feature", "project-repeated-id", "project-hostile-text",
    "project-once-stopped",
  ]

  static func realWatchV070(_ name: String) throws -> FixtureCase {
    try load(realV070.appending(path: "watch/\(name)"))
  }

  static func realWatch(_ name: String) throws -> FixtureCase {
    try load(real.appending(path: "watch/\(name)"))
  }

  static func syntheticWatch(_ name: String) throws -> FixtureCase {
    try load(synthetic.appending(path: "watch/\(name)"))
  }

  // MARK: workflow next and doctor (spec 004, research E10)

  /// Real outputs of ai-dev v0.7.0, captured by `scripts/capture-fixtures.sh`.
  static let realV070 = repositoryRoot.appending(path: "fixtures/ai-dev/v0.7.0")

  /// The real `workflow next` cases; each requests the feature id of its name, except
  /// `usage-whitespace-id`, which requests `" "`.
  static let realNextCaseNames = [
    "draft", "specified", "planned", "tasked", "implemented", "approved", "abandoned",
    "artifacts-inconsistent", "feature-unknown", "state-invalid", "usage-whitespace-id",
  ]

  static let realDoctorCaseNames = ["codex-integration-only", "not-a-repository"]

  static let syntheticDoctorCaseNames = [
    "all-pass", "both-integrations-fail", "inconsistent", "unknown-check-fails",
  ]

  static func workflowNext(_ name: String) throws -> FixtureCase {
    try load(realV070.appending(path: "workflow-next/\(name)"))
  }

  static func syntheticNext(_ name: String) throws -> FixtureCase {
    try load(synthetic.appending(path: "workflow-next/\(name)"))
  }

  static func doctor(_ name: String) throws -> FixtureCase {
    try load(realV070.appending(path: "doctor/\(name)"))
  }

  static func syntheticDoctor(_ name: String) throws -> FixtureCase {
    try load(synthetic.appending(path: "doctor/\(name)"))
  }

  // MARK: the rest of the adapter (spec 005)

  /// The names of the case directories of `command` under `root` (`realV070` or `synthetic`), sorted.
  static func caseNames(_ root: URL, _ command: String) throws -> [String] {
    try FileManager.default.contentsOfDirectory(
      at: root.appending(path: command), includingPropertiesForKeys: [.isDirectoryKey]
    )
    .filter { try $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true }
    .map(\.lastPathComponent)
    .sorted()
  }

  /// A case with its JSON object changed by `transform`, for one contract violation at a time.
  static func mutated(_ fixture: FixtureCase, _ transform: (inout [String: Any]) -> Void) throws
    -> FixtureCase
  {
    guard
      var object = try JSONSerialization.jsonObject(with: fixture.standardOutput) as? [String: Any]
    else {
      throw FixtureError(description: "Not a JSON object: \(fixture.name)")
    }
    transform(&object)
    var mutated = fixture
    mutated.standardOutput = try JSONSerialization.data(withJSONObject: object)
    return mutated
  }

  /// A case's standard output split into lines without their `\n`. An unterminated last line is kept
  /// as a line; an empty output gives no lines.
  static func lines(of fixture: FixtureCase) -> [Data] {
    var lines = fixture.standardOutput.split(
      separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false
    )
    .map { Data($0) }
    if lines.last?.isEmpty == true { lines.removeLast() }
    return lines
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

  @Test("the watch fixtures have every case of the spec 002 contract")
  func watchCasesPresent() throws {
    for name in Fixtures.realWatchCaseNames {
      let fixture = try Fixtures.realWatch(name)
      #expect(fixture.argv.first == "watch")
    }
    for name in Fixtures.syntheticWatchCaseNames {
      let fixture = try Fixtures.syntheticWatch(name)
      // Every synthetic case is replayed through the live form NEO uses.
      #expect(Array(fixture.argv.dropLast()) == ["watch", "--format", "json", "--feature"])
    }
    #expect(Fixtures.lines(of: try Fixtures.syntheticWatch("seq-gap")).count == 4)
    #expect(Fixtures.lines(of: try Fixtures.syntheticWatch("usage")).isEmpty)
  }

  @Test("the whole-project fixtures have every case, and no other (spec 006)")
  func projectCasesPresent() throws {
    for (root, names) in [
      (Fixtures.realV070, Fixtures.realProjectCaseNames),
      (Fixtures.synthetic, Fixtures.syntheticProjectCaseNames),
    ] {
      let found = try Fixtures.caseNames(root, "watch")
        .filter { $0.hasPrefix("project-") && $0 != "project-gone" }
      #expect(found == names.sorted())
      for name in names {
        let argv = try Fixtures.load(root.appending(path: "watch/\(name)")).argv
        #expect(Array(argv.prefix(3)) == ["watch", "--format", "json"])
        #expect(argv.count == 3 || argv[3...] == ["--once"])
      }
    }
  }

  @Test("a missing fixture directory fails with a clear message")
  func missingDirectory() {
    #expect(throws: FixtureError.self) {
      try Fixtures.load(Fixtures.real.appending(path: "no-such-case"))
    }
  }
}

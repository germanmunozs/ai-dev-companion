import Foundation
import Testing

@testable import AIDevClient

/// The fake ai-dev replays every spec 005 case byte for byte (FR-004, SC-006), and the captured argument
/// lists follow the contracts (FR-008, research F6 and F9). Serialized: it starts about 80 processes, and
/// other suites that run at the same time give theirs 2 seconds.
@Suite(.serialized)
struct FakeAIDevReplayTests {
  /// A command of spec 005: its fixture folder and the variable that names the case to replay.
  struct Command: Sendable, CustomTestStringConvertible {
    var folder: String
    var variable: String
    var testDescription: String { folder }
  }

  static let commands = [
    Command(folder: "workflow-guide", variable: "FAKE_AIDEV_GUIDE_CASE"),
    Command(folder: "setup-show", variable: "FAKE_AIDEV_SETUP_CASE"),
    Command(folder: "agents", variable: "FAKE_AIDEV_AGENTS_CASE"),
    Command(folder: "agent-select", variable: "FAKE_AIDEV_SELECT_CASE"),
    Command(folder: "agent-run", variable: "FAKE_AIDEV_RUN_CASE"),
    Command(folder: "workflow-approve", variable: "FAKE_AIDEV_APPROVE_CASE"),
    Command(folder: "workflow-abandon", variable: "FAKE_AIDEV_ABANDON_CASE"),
  ]

  /// The case directories of `folder` under `root`; none when the folder does not exist.
  private static func cases(_ root: URL, _ folder: String) throws -> [URL] {
    let directory = root.appending(path: folder)
    guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
    return try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
      .filter { !$0.hasPrefix(".") }
      .map { directory.appending(path: $0) }
  }

  private static func arguments(_ directory: URL) throws -> [String] {
    var lines = try String(contentsOf: directory.appending(path: "argv"), encoding: .utf8)
      .components(separatedBy: "\n")
    if lines.last == "" { lines.removeLast() }
    return lines
  }

  private func run(_ arguments: [String], _ variable: String, _ directory: URL) async
    -> ProcessResult
  {
    var environment = TestSupport.fakeEnvironment()
    environment[variable] = directory.path
    return await ProcessRunner().run(
      executable: TestSupport.fake, arguments: arguments,
      currentDirectory: FileManager.default.temporaryDirectory, environment: environment)
  }

  @Test("every case, real and synthetic, is replayed byte for byte", arguments: commands)
  func replay(command: Command) async throws {
    let real = try Self.cases(TestSupport.realFixturesV070, command.folder)
    #expect(!real.isEmpty)
    for directory in real + (try Self.cases(TestSupport.synthetic, command.folder)) {
      func file(_ name: String) throws -> Data {
        try Data(contentsOf: directory.appending(path: name))
      }
      let exit = String(decoding: try file("exit"), as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
      let expected = ProcessResult.completed(
        exitCode: try #require(Int32(exit)), standardOutput: try file("stdout"),
        standardError: try file("stderr"))
      let result = await run(try Self.arguments(directory), command.variable, directory)
      #expect(result == expected, "\(command.folder)/\(directory.lastPathComponent)")
    }
  }

  @Test("other arguments than the case's own get the usage line, exit 2", arguments: commands)
  func otherArguments(command: Command) async throws {
    let directory = try #require(
      try Self.cases(TestSupport.realFixturesV070, command.folder).first)
    let arguments = try Self.arguments(directory)
    for other in [arguments + ["extra"], arguments + [""], Array(arguments.dropLast())] {
      guard
        case .completed(2, let output, let error) = await run(other, command.variable, directory)
      else {
        Issue.record("\(command.folder): \(other) was not refused")
        continue
      }
      #expect(output.isEmpty)
      #expect(String(decoding: error, as: UTF8.self).hasPrefix("Usage: ai-dev (fake)"))
    }
  }

  // MARK: ai-dev watch for the whole project (spec 006, research P1)

  /// The variable that names the case of a whole-project form, from the case's own arguments.
  private static func projectVariable(_ arguments: [String]) -> String? {
    switch arguments {
    case ["watch", "--format", "json"]: "FAKE_AIDEV_PROJECT_WATCH_CASE"
    case ["watch", "--format", "json", "--once"]: "FAKE_AIDEV_PROJECT_ONCE_CASE"
    default: nil
    }
  }

  private static func projectCases(_ root: URL) throws -> [URL] {
    try cases(root, "watch").filter { $0.lastPathComponent.hasPrefix("project-") }
      .filter { $0.lastPathComponent != "project-gone" }
  }

  @Test("every whole-project watch case is replayed byte for byte")
  func projectWatch() async throws {
    let real = try Self.projectCases(TestSupport.realFixturesV070)
    let synthetic = try Self.projectCases(TestSupport.synthetic)
    #expect(real.count == 3)
    #expect(synthetic.count == 8)
    for directory in real + synthetic {
      let name = directory.lastPathComponent
      let arguments = try Self.arguments(directory)
      let variable = try #require(Self.projectVariable(arguments), "\(name)")
      let exit = try String(contentsOf: directory.appending(path: "exit"), encoding: .utf8)
      let expected = ProcessResult.completed(
        exitCode: try #require(Int32(exit.trimmingCharacters(in: .whitespacesAndNewlines))),
        standardOutput: try Data(contentsOf: directory.appending(path: "stdout")),
        standardError: try Data(contentsOf: directory.appending(path: "stderr")))
      #expect(await run(arguments, variable, directory) == expected, "\(name)")
    }
  }

  @Test("a whole-project watch with any other argument gets the usage line, exit 2")
  func projectWatchOtherArguments() async throws {
    let directory = TestSupport.realFixturesV070.appending(path: "watch/project-snapshot")
    for other in [
      ["watch", "--format", "json", ""], ["watch", "--format", "json", "--once", "extra"],
      ["watch", "--format", "text"], ["watch", "--once", "--format", "json"],
    ] {
      for variable in ["FAKE_AIDEV_PROJECT_WATCH_CASE", "FAKE_AIDEV_PROJECT_ONCE_CASE"] {
        guard case .completed(2, let output, let error) = await run(other, variable, directory)
        else {
          Issue.record("\(other) was not refused")
          continue
        }
        #expect(output.isEmpty)
        #expect(String(decoding: error, as: UTF8.self).hasPrefix("Usage: ai-dev (fake)"))
      }
    }
  }

  // MARK: the captured argument lists

  @Test("ids, roles and targets come after --, and nothing else does")
  func separator() throws {
    let expected: [(folder: String, first: [String], options: Set<String>, positionals: Int)] = [
      ("workflow-guide", ["workflow", "guide"], [], 1),
      ("agent-select", ["agent", "select"], [], 1),
      ("workflow-approve", ["workflow", "approve"], ["--approver", "--reason"], 2),
      ("workflow-abandon", ["workflow", "abandon"], ["--approver", "--reason"], 2),
    ]
    for command in expected {
      for root in [TestSupport.realFixturesV070, TestSupport.synthetic] {
        for directory in try Self.cases(root, command.folder) {
          let name = "\(command.folder)/\(directory.lastPathComponent)"
          let arguments = try Self.arguments(directory)
          #expect(Array(arguments.prefix(4)) == command.first + ["--format", "json"], "\(name)")
          let index = try #require(arguments.firstIndex(of: "--"), "\(name)")
          #expect(arguments.count - index - 1 == command.positionals, "\(name)")
          // Between the format and `--`: only known options, each with its value.
          let options = Array(arguments[4..<index])
          #expect(options.count.isMultiple(of: 2), "\(name)")
          for position in stride(from: 0, to: options.count, by: 2) {
            #expect(command.options.contains(options[position]), "\(name)")
          }
        }
      }
    }
  }

  @Test("no real agent run case gives an instruction to an available agent")
  func noAgentStarted() throws {
    struct Listing: Decodable {
      struct Agent: Decodable {
        var id: String
        var availability: String
      }
      var agents: [Agent]
    }
    let listing = try JSONDecoder().decode(
      Listing.self,
      from: Data(
        contentsOf: TestSupport.realFixturesV070.appending(path: "agents/listing/stdout")))
    let available = Set(listing.agents.filter { $0.availability != "unavailable" }.map(\.id))
    #expect(!available.isEmpty)
    for directory in try Self.cases(TestSupport.realFixturesV070, "agent-run") {
      let arguments = try Self.arguments(directory)
      #expect(Array(arguments.prefix(4)) == ["agent", "run", "--format", "json"])
      let hasInstruction = arguments.count > 5
      #expect(
        !hasInstruction || !available.contains(arguments[4]), "\(directory.lastPathComponent)")
    }
  }

  @Test("no argument list holds a home directory")
  func noPersonalPath() throws {
    for command in Self.commands {
      for root in [TestSupport.realFixturesV070, TestSupport.synthetic] {
        for directory in try Self.cases(root, command.folder) {
          for argument in try Self.arguments(directory) {
            #expect(!argument.contains("/Users/") && !argument.contains(NSHomeDirectory()))
          }
        }
      }
    }
  }
}

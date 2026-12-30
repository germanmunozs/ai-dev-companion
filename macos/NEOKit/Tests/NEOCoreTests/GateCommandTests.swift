import Foundation
import Testing

@testable import NEOCore

/// spec 008 data-model.md, *GateCommand*, and research H3.
struct GateCommandTests {
  private func command(
    _ verb: GateRequest.Verb = .approve, executable: String = "/opt/bin/ai-dev",
    feature: String = "001-login", state: WorkflowState = .specified, approver: String = "ana",
    reason: String = ""
  ) -> GateCommand? {
    GateCommand(
      verb: verb, executable: executable, featureID: feature, state: state, approver: approver,
      reason: reason)
  }

  // MARK: Arguments

  /// The state a person decides from to ask for `target`, nil when NEO never asks for it.
  private func origin(_ verb: GateRequest.Verb, _ target: String) -> WorkflowState? {
    switch verb {
    case .approve: WorkflowState.allCases.first { $0.next?.token == target }
    case .abandon: target == "abandoned" ? .draft : nil
    }
  }

  @Test("the arguments are those of every valid case captured from ai-dev")
  func fixtureArguments() throws {
    var compared: [String] = []
    for (name, verb) in [
      ("workflow-approve", GateRequest.Verb.approve), ("workflow-abandon", .abandon),
    ] {
      for caseName in try Fixtures.caseNames(Fixtures.realV070, name)
      where !caseName.hasPrefix("usage-") {
        let argv = try Fixtures.load(Fixtures.realV070.appending(path: "\(name)/\(caseName)")).argv
        // NEO never asks for a state ai-dev does not have.
        guard let state = origin(verb, try #require(argv.last)) else { continue }
        let reason = argv.firstIndex(of: "--reason").map { argv[$0 + 1] } ?? ""
        let command = try #require(
          command(
            verb, feature: argv[argv.count - 2], state: state,
            approver: "fixtures@example.invalid", reason: reason))
        #expect(command.arguments == argv, "\(name)/\(caseName)")
        compared.append("\(name)/\(caseName)")
      }
    }
    // Every case but `target-unsupported` and the usage errors.
    #expect(compared.count == 10, "\(compared)")
  }

  @Test("the request is the one the report must answer")
  func request() throws {
    #expect(
      try #require(command(reason: "ready")).request
        == GateRequest(
          verb: .approve, featureID: "001-login", suppliedTarget: "planned", approver: "ana",
          reason: "ready"))
    #expect(try #require(command()).request.reason == nil)
    #expect(try #require(command(.abandon, reason: "no")).request.suppliedTarget == "abandoned")
  }

  @Test("texts that look like options keep their place")
  func optionLikeTexts() throws {
    let command = try #require(
      command(.abandon, feature: "--help", approver: "--approver", reason: "-x"))
    #expect(
      command.arguments == [
        "workflow", "abandon", "--format", "json", "--approver", "--approver", "--reason", "-x",
        "--", "--help", "abandoned",
      ])
  }

  // MARK: What is missing

  @Test("there is no command without an approver", arguments: ["", "  ", "\n\t", "\u{200B}"])
  func noApprover(approver: String) {
    #expect(command(approver: approver) == nil)
    #expect(command(.abandon, approver: approver, reason: "r") == nil)
  }

  @Test(
    "a reason is needed to abandon, and optional to approve", arguments: ["", " ", "\u{2028}\n"])
  func reason(reason: String) throws {
    #expect(command(.abandon, reason: reason) == nil)
    #expect(try #require(command(reason: reason)).arguments.contains("--reason") == false)
  }

  @Test("there is no command for a final state, whatever the decision")
  func finalStates() {
    for state in [WorkflowState.approved, .abandoned] {
      #expect(command(state: state) == nil)
      #expect(command(.abandon, state: state, reason: "r") == nil)
    }
  }

  @Test("ai-dev must be an absolute path", arguments: ["", "ai-dev", "./ai-dev", "~/ai-dev"])
  func relativeExecutable(path: String) {
    #expect(command(executable: path) == nil)
  }

  // MARK: Typed text

  @Test("typed text is cleaned, and the clean text is both run and shown")
  func cleaned() throws {
    let command = try #require(
      command(approver: " ana\n", reason: "one\r\ntwo\u{202E}  three\u{200B}\u{FEFF}. "))
    #expect(command.request.approver == "ana")
    #expect(command.request.reason == "one two three.")
    #expect(command.arguments.contains("one two three."))
    #expect(command.display.contains("--reason 'one two three.'"))
  }

  @Test("cleaning keeps accents, other scripts and joined emoji")
  func cleanKeeps() {
    for text in ["Razón: está lista", "理由です", "می\u{200C}خواهم", "👩\u{200D}💻 ok"] {
      #expect(GateText.clean(text) == text)
    }
    #expect(GateText.clean("\u{200D}") == "")
  }

  // MARK: What is shown

  @Test("every argument is shown, in order")
  func display() throws {
    let approve = try #require(command())
    #expect(
      approve.display
        == "/opt/bin/ai-dev workflow approve --format json --approver ana -- 001-login planned")
    let abandon = try #require(command(.abandon, approver: "ana@example.com", reason: "no budget"))
    #expect(
      abandon.display
        == "/opt/bin/ai-dev workflow abandon --format json --approver ana@example.com "
        + "--reason 'no budget' -- 001-login abandoned")
  }

  @Test(
    "a text that is not plain is quoted as a shell would",
    arguments: [
      ("004-$(touch x)", "'004-$(touch x)'"), ("a`b`", "'a`b`'"), ("it's", #"'it'\''s'"#),
      ("a\"b", "'a\"b'"), ("a b", "'a b'"), ("", "''"), ("~", "'~'"),
      (#"a\u202Eb"#, #"'a\u202Eb'"#),
      ("día", "'día'"), ("--help", "--help"),
    ])
  func quoted(text: String, shown: String) {
    #expect(GateText.quoted(text) == shown)
  }

  @Test(
    "a character that cannot be seen is shown as a code, apart from the same code written as text",
    arguments: [
      ("a\u{202E}b", #"$'a\u202Eb'"#), ("a\nb", #"$'a\u000Ab'"#), ("a\u{200B}", #"$'a\u200B'"#),
      ("a\u{00A0}b", #"$'a\u00A0b'"#), ("\u{2028}", #"$'\u2028'"#),
      ("\u{E0041}", #"$'\U000E0041'"#),
      ("\u{202E}'", #"$'\u202E\''"#), ("\u{202E}\\u202E", #"$'\u202E\\u202E'"#),
    ])
  func invisible(text: String, shown: String) {
    #expect(GateText.quoted(text) == shown)
  }

  @Test("the project's name is run unchanged, even when it is shown with codes")
  func featureUnchanged() throws {
    let command = try #require(command(feature: "a\u{202E}\nb"))
    #expect(command.arguments[command.arguments.count - 2] == "a\u{202E}\nb")
    #expect(command.display.hasSuffix(#"-- $'a\u202E\u000Ab' planned"#))
  }
}

import Foundation
import NEOCore
import Testing

@testable import AIDevClient

/// spec 004 contracts/ai-dev-next-doctor-consumption.md (*Commands*): a poll reads `workflow state`,
/// then `workflow next` and `doctor`, through the fake ai-dev and the real `ProcessRunner`.
struct AIDevClientNextDoctorTests {
  private struct Setup {
    let root: URL
    var project: URL { root.appending(path: "project") }
    var bin: URL { root.appending(path: "bin") }
    var log: URL { root.appending(path: "argv.log") }

    init() throws {
      root = try TestSupport.temporaryDirectory("neo-client-next")
      try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
      try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
      try FileManager.default.copyItem(at: TestSupport.fake, to: bin.appending(path: "ai-dev"))
    }

    func client(
      nextCases: URL = TestSupport.nextCases, doctorCase: URL = TestSupport.doctorCodexOnly
    ) -> AIDevClient {
      AIDevClient(
        runner: ProcessRunner(timeout: .seconds(2)),
        locator: AIDevLocator(searchPath: bin.path, homeDirectory: root.path, fixedDirectories: []),
        environment: TestSupport.fakeEnvironment(
          nextCases: nextCases, doctorCase: doctorCase, argvLog: log))
    }

    func target(_ id: String) -> ObservationTarget {
      ObservationTarget(projectPath: project.path, featureID: id)
    }

    var runs: [[String]] { TestSupport.runs(in: log) }
  }

  private func reads(_ observation: ObservationResult) throws -> FeatureReads {
    guard case .queried(_, let reads) = observation else {
      throw FixtureMissing(description: "not queried: \(observation)")
    }
    return reads
  }

  private struct FixtureMissing: Error, CustomStringConvertible {
    var description: String
  }

  @Test("observe runs workflow state, then workflow next, then doctor, each with exact argv")
  func order() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let observation = await setup.client().observe(setup.target("planned"))
    #expect(
      setup.runs == [
        ["version", "--format", "json"],
        ["workflow", "state", "--format", "json", "--", "planned"],
        ["workflow", "next", "--format", "json", "--", "planned"],
        ["doctor", "--format", "json"],
      ])
    let result = try reads(observation)
    #expect(
      result.next
        == .report(
          NextStepReport(
            featureID: "planned", outcome: .stepRecommended(state: .planned, activity: "tasks"))))
    guard case .report(let environment) = result.environment else {
      Issue.record("no environment report")
      return
    }
    #expect(environment.ready == false)
    #expect(environment.firstCountingFailure == nil)
  }

  @Test(
    "a state read that is not a report skips the other two",
    arguments: ["usage-whitespace-id", "no-such-feature"])
  func skipped(name: String) async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let result = try reads(await setup.client().observe(setup.target(name)))
    #expect(result.next == nil)
    #expect(result.environment == nil)
    #expect(!setup.runs.contains { $0.first == "doctor" || $0.prefix(2) == ["workflow", "next"] })
  }

  @Test("feature_unknown and state_invalid reports still read next and doctor")
  func negativeReportsRead() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let result = try reads(await setup.client().observe(setup.target("state-invalid")))
    #expect(
      result.next == .report(NextStepReport(featureID: "state-invalid", outcome: .stateInvalid)))
    #expect(result.environment != nil)
  }

  @Test("workflow next exit 2 → .failed(.exit2); unreadable output → .failed(.unreadable)")
  func nextFailures() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let cases = setup.root.appending(path: "next-cases")
    try TestSupport.writeCase(Data(), exitCode: 2, at: cases.appending(path: "draft"))
    try TestSupport.writeCase(
      Data("not json\n".utf8), exitCode: 0, at: cases.appending(path: "planned"))
    try FileManager.default.copyItem(
      at: TestSupport.nextCases.appending(path: "feature-unknown"),
      to: cases.appending(path: "feature-unknown"))
    let client = setup.client(nextCases: cases)
    #expect(try reads(await client.observe(setup.target("draft"))).next == .failed(.exit2))
    #expect(try reads(await client.observe(setup.target("planned"))).next == .failed(.unreadable))
    // No case for tasked: the fake replays feature-unknown, whose id differs.
    #expect(try reads(await client.observe(setup.target("tasked"))).next == .failed(.unreadable))
  }

  @Test("doctor exit 2 → .failed(.exit2); an inconsistent report → .failed(.unreadable)")
  func doctorFailures() async throws {
    let setup = try Setup()
    defer { TestSupport.cleanUp(setup.root) }
    let exit2 = setup.root.appending(path: "doctor-exit2")
    try TestSupport.writeCase(Data(), exitCode: 2, at: exit2)
    #expect(
      try reads(await setup.client(doctorCase: exit2).observe(setup.target("draft"))).environment
        == .failed(.exit2))
    let inconsistent = TestSupport.synthetic.appending(path: "doctor/inconsistent")
    #expect(
      try reads(await setup.client(doctorCase: inconsistent).observe(setup.target("draft")))
        .environment == .failed(.unreadable))
  }

  @Test(
    "every process failure of a read maps to its ReadFailure",
    arguments: [
      (ProcessResult.timedOut, ReadFailure.timedOut), (.launchFailed, .launchFailed),
      (.outputTooLarge, .unreadable),
      (.completed(exitCode: 2, standardOutput: Data(), standardError: Data()), .exit2),
      (.completed(exitCode: 7, standardOutput: Data(), standardError: Data()), .unreadable),
    ])
  func processFailures(result: ProcessResult, failure: ReadFailure) {
    #expect(AIDevClient.nextRead(result, featureID: "f") == .failed(failure))
    #expect(AIDevClient.environmentRead(result) == .failed(failure))
  }
}

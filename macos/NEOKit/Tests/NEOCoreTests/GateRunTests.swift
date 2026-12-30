import Foundation
import Testing

@testable import NEOCore

/// spec 008 data-model.md, *GateRun* (FR-013, FR-014).
struct GateRunTests {
  private func run(_ fixture: FixtureCase) throws -> GateRun {
    let argv = fixture.argv
    func option(_ name: String) -> String? {
      argv.firstIndex(of: name).map { argv[$0 + 1] }
    }
    let request = GateRequest(
      verb: argv[1] == "approve" ? .approve : .abandon, featureID: argv[argv.count - 2],
      suppliedTarget: argv[argv.count - 1], approver: option("--approver") ?? "",
      reason: option("--reason"))
    return GateRun(
      result: .interpret(
        exitCode: fixture.exitCode, standardOutput: fixture.standardOutput, request: request),
      warnings: String(decoding: fixture.standardError, as: UTF8.self))
  }

  private enum Expected {
    case applied, notApplied, unknown
  }

  @Test("every captured and synthetic case has the verdict the spec asks for")
  func fixtures() throws {
    for command in ["workflow-approve", "workflow-abandon"] {
      for root in [Fixtures.realV070, Fixtures.synthetic] {
        guard root == Fixtures.realV070 || command == "workflow-approve" else { continue }
        for name in try Fixtures.caseNames(root, command) {
          let expected: Expected =
            switch name {
            case "transition-applied", "transition-applied-no-reason", "extra-member": .applied
            case "transition-invalid", "artifacts-missing", "target-unsupported", "feature-unknown",
              "state-invalid", "state-conflict", "persistence-failed":
              .notApplied
            default: .unknown
            }
          let run = try run(try Fixtures.load(root.appending(path: "\(command)/\(name)")))
          let matches =
            switch (run.verdict, expected) {
            case (.applied, .applied), (.notApplied, .notApplied), (.unknown, .unknown): true
            default: false
            }
          #expect(matches, "\(command)/\(name): \(run.verdict)")
        }
      }
    }
  }

  @Test("a failure proves nothing, except that a process which did not start did nothing")
  func failures() {
    for failure in [ReadFailure.exit2, .unreadable, .timedOut] {
      #expect(GateRun(result: .failed(failure)).verdict == .unknown)
    }
    #expect(GateRun(result: .outcomeUnknown).verdict == .unknown)
    #expect(GateRun(result: .failed(.launchFailed)).verdict == .notRun)
  }

  @Test("a report that is not of an approval is not celebrated, even with approved as its target")
  func otherDecision() {
    func run(_ decision: GateReport.Decision) -> GateRun {
      GateRun(
        result: .report(
          GateReport(
            featureID: "a", outcome: .transitionApplied, decision: decision, approver: "ana",
            fromState: .implemented, suppliedTarget: "approved", target: .approved)))
    }
    #expect(run(.approval).approvedFeature == "a")
    #expect(run(.abandonment).approvedFeature == nil)
  }

  @Test("only an approval that was applied and reached approved is celebrated")
  func approvedFeature() throws {
    func feature(_ path: String) throws -> String? {
      try run(try Fixtures.load(Fixtures.repositoryRoot.appending(path: "fixtures/\(path)")))
        .approvedFeature
    }
    let real = "ai-dev/v0.7.0"
    #expect(
      try feature("\(real)/workflow-approve/transition-applied") == "approve-implemented")
    for path in [
      "\(real)/workflow-approve/transition-applied-no-reason",
      "\(real)/workflow-approve/transition-invalid",
      "\(real)/workflow-abandon/transition-applied",
      "fake-ai-dev/synthetic/workflow-approve/state-conflict",
      "fake-ai-dev/synthetic/workflow-approve/committed-then-exit-2",
    ] {
      #expect(try feature(path) == nil, "\(path)")
    }
  }

  @Test("ai-dev's warnings are kept verbatim")
  func warnings() throws {
    let run = try run(try Fixtures.synthetic("workflow-approve/persistence-failed"))
    #expect(run.warnings == "ai-dev: warning: human gate not persisted: synthetic failure\n")
  }
}

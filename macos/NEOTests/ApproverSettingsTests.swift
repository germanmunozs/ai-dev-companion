import Foundation
import Testing

@testable import NEO

/// Spec 008 data-model.md, *ApproverSettings* and *ApproverSource*; FR-019, FR-021 and FR-022.
struct ApproverSettingsTests {
  private let key = "approver.byProject"

  /// Runs `body` with an isolated preferences suite.
  private func withDefaults(_ body: (UserDefaults) async throws -> Void) async throws {
    let suite = "neo.tests.approver.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    try await body(defaults)
  }

  @Test("saved per project, also after a restart")
  func perProject() async throws {
    try await withDefaults { defaults in
      let settings = ApproverSettings(defaults: defaults)
      #expect(settings.approver(forProject: "/a") == nil)
      settings.setApprover("ana", forProject: "/a")
      settings.setApprover(" luis\n", forProject: "/b")
      let restarted = ApproverSettings(defaults: defaults)
      #expect(restarted.approver(forProject: "/a") == "ana")
      #expect(restarted.approver(forProject: "/b") == "luis")
      #expect(restarted.approver(forProject: "/a/b") == nil)
    }
  }

  @Test("forgetting one keeps the others, and an empty one is the same as forgetting")
  func forget() async throws {
    try await withDefaults { defaults in
      let settings = ApproverSettings(defaults: defaults)
      settings.setApprover("ana", forProject: "/a")
      settings.setApprover("luis", forProject: "/b")
      settings.setApprover(nil, forProject: "/a")
      #expect(settings.approver(forProject: "/a") == nil)
      #expect(settings.approver(forProject: "/b") == "luis")
      settings.setApprover("  ", forProject: "/b")
      #expect(defaults.object(forKey: key) == nil)
    }
  }

  @Test("a damaged value counts as none, and does not lose the others")
  func damaged() async throws {
    try await withDefaults { defaults in
      let settings = ApproverSettings(defaults: defaults)
      for wrong: Any in ["ana", 7, ["ana"], Data([1])] {
        defaults.set(wrong, forKey: key)
        #expect(settings.approver(forProject: "/a") == nil, "\(wrong)")
      }
      defaults.set(["/a": 7, "/b": "luis", "/c": " \n"] as [String: Any], forKey: key)
      #expect(settings.approver(forProject: "/a") == nil)
      #expect(settings.approver(forProject: "/c") == nil)
      settings.setApprover("eva", forProject: "/c")
      #expect(settings.approver(forProject: "/b") == "luis")
      #expect(settings.approver(forProject: "/c") == "eva")
    }
  }

  /// Records the projects git was asked about.
  private actor Git {
    var asked: [String] = []
    let answer: String?

    init(_ answer: String?) { self.answer = answer }

    func email(_ project: String) -> String? {
      asked.append(project)
      return answer
    }
  }

  @Test("the saved one wins, and git is not asked")
  func savedFirst() async throws {
    try await withDefaults { defaults in
      let settings = ApproverSettings(defaults: defaults)
      settings.setApprover("ana", forProject: "/a")
      let git = Git("git@example.invalid")
      let source = ApproverSource(preferences: settings) { await git.email($0) }
      #expect(await source.approver(forProject: "/a") == Approver(name: "ana", origin: .saved))
      #expect(await git.asked == [])
      #expect(
        await source.approver(forProject: "/b")
          == Approver(name: "git@example.invalid", origin: .git))
      settings.setApprover(nil, forProject: "/a")
      #expect(
        await source.approver(forProject: "/a")
          == Approver(name: "git@example.invalid", origin: .git))
      #expect(await git.asked == ["/b", "/a"])
      // git's value is only proposed: it is not saved.
      #expect(defaults.object(forKey: key) == nil)
    }
  }

  @Test("without either, the approver is empty")
  func none() async throws {
    try await withDefaults { defaults in
      let source = ApproverSource(preferences: ApproverSettings(defaults: defaults)) { _ in nil }
      #expect(await source.approver(forProject: "/a") == Approver(name: "", origin: .none))
    }
  }
}

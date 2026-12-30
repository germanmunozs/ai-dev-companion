import Foundation
import NEOCore

/// Where the approver of each project is kept (spec 008 data-model.md, *ApproverSettings*).
protocol ApproverPreferences: Sendable {
  /// Nil when none is saved for the project.
  func approver(forProject path: String) -> String?
  /// Nil, or a text with nothing to see, forgets the saved one.
  func setApprover(_ approver: String?, forProject path: String)
}

/// The approvers in NEO's own preferences (CLAUDE.md rule 7), never in ai-dev's files nor in the logs. A stored
/// value that is not a text counts as none.
struct ApproverSettings: ApproverPreferences, @unchecked Sendable {
  static let key = "approver.byProject"

  /// `UserDefaults` is thread-safe; tests pass an isolated suite.
  let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  private var stored: [String: Any] { defaults.dictionary(forKey: Self.key) ?? [:] }

  func approver(forProject path: String) -> String? {
    guard let text = stored[path] as? String else { return nil }
    let clean = GateText.clean(text)
    return clean.isEmpty ? nil : clean
  }

  func setApprover(_ approver: String?, forProject path: String) {
    var approvers = stored
    let clean = GateText.clean(approver ?? "")
    approvers[path] = clean.isEmpty ? nil : clean
    if approvers.isEmpty {
      defaults.removeObject(forKey: Self.key)
    } else {
      defaults.set(approvers, forKey: Self.key)
    }
  }
}

/// Who approves in a project, and where NEO took it from.
struct Approver: Sendable, Equatable {
  enum Origin: Sendable, Equatable {
    case saved
    case git
    /// Nobody is known: the user types one.
    case none
  }

  /// Empty when `origin` is `none`.
  var name: String
  var origin: Origin
}

/// The approver to propose: the saved one, otherwise git's. git is asked only when nothing is saved (FR-019).
struct ApproverSource: Sendable {
  let preferences: any ApproverPreferences
  /// git's `user.email` seen from a project's folder.
  let gitEmail: @Sendable (_ projectPath: String) async -> String?

  func approver(forProject path: String) async -> Approver {
    if let saved = preferences.approver(forProject: path) {
      return Approver(name: saved, origin: .saved)
    }
    if let email = await gitEmail(path) { return Approver(name: email, origin: .git) }
    return Approver(name: "", origin: .none)
  }
}

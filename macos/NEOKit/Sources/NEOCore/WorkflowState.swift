/// The seven canonical ai-dev workflow states (data-model.md, *WorkflowState*).
public enum WorkflowState: String, Sendable, Equatable, CaseIterable {
  case draft
  case specified
  case planned
  case tasked
  case implemented
  case approved
  case abandoned

  /// Decodes ai-dev's token exactly; any other token is rejected.
  public init?(token: String) {
    self.init(rawValue: token)
  }

  /// ai-dev's token, shown verbatim.
  public var token: String { rawValue }

  /// `approved` and `abandoned` are terminal.
  public var isTerminal: Bool {
    self == .approved || self == .abandoned
  }

  /// The state a person can approve from this one: ai-dev goes one step at a time (spec 008 FR-003).
  /// Nil for the final states.
  public var next: WorkflowState? {
    switch self {
    case .draft: .specified
    case .specified: .planned
    case .planned: .tasked
    case .tasked: .implemented
    case .implemented: .approved
    case .approved, .abandoned: nil
    }
  }
}

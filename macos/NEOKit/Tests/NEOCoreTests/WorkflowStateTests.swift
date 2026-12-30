import Testing

@testable import NEOCore

/// data-model.md, *WorkflowState*.
struct WorkflowStateTests {
  @Test(
    "the seven canonical tokens decode",
    arguments: [
      ("draft", WorkflowState.draft), ("specified", .specified), ("planned", .planned),
      ("tasked", .tasked), ("implemented", .implemented), ("approved", .approved),
      ("abandoned", .abandoned),
    ])
  func canonicalTokens(token: String, state: WorkflowState) {
    #expect(WorkflowState(token: token) == state)
    #expect(state.token == token)
  }

  @Test("approved and abandoned are terminal, the others are not")
  func terminal() {
    #expect(WorkflowState.approved.isTerminal)
    #expect(WorkflowState.abandoned.isTerminal)
    for state in [WorkflowState.draft, .specified, .planned, .tasked, .implemented] {
      #expect(!state.isTerminal)
    }
  }

  @Test("any other token is rejected", arguments: ["", "Draft", "implemented ", "unknown"])
  func otherTokensRejected(token: String) {
    #expect(WorkflowState(token: token) == nil)
  }

  @Test(
    "each state has the one step that follows it, and the final ones have none (spec 008 FR-003)")
  func next() {
    let steps: [(WorkflowState, WorkflowState?)] = [
      (.draft, .specified), (.specified, .planned), (.planned, .tasked), (.tasked, .implemented),
      (.implemented, .approved), (.approved, nil), (.abandoned, nil),
    ]
    #expect(steps.map(\.0) == WorkflowState.allCases)
    for (state, next) in steps { #expect(state.next == next) }
  }
}

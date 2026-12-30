import Foundation
import NEOCore
import Observation

/// What a person is asked to decide: fixed when the panel shows it.
struct Decision: Equatable, Sendable {
  var verb: GateRequest.Verb
  var projectPath: String
  /// ai-dev's id, exactly as given.
  var featureID: String
  /// The state it is decided from.
  var state: WorkflowState
}

/// The dialog where a person approves or abandons (spec 008 data-model.md). Only `confirm()` runs something,
/// and it runs the command shown (FR-005, FR-007).
@MainActor
@Observable
final class DecisionViewModel: DecisionPresenting, DialogModel {
  enum Phase: Equatable {
    case closed, editing, running
    case finished(GateRun)
  }

  struct Fact: Equatable {
    var label: String
    var text: String
  }

  @ObservationIgnored private let service: any ObservationService
  @ObservationIgnored private let decisions: any DecisionRunning
  @ObservationIgnored private let preferences: any ApproverPreferences
  @ObservationIgnored private let approvers: ApproverSource
  @ObservationIgnored private let text: StatusText
  @ObservationIgnored private var onClose: (() -> Void)?
  @ObservationIgnored private var approverTask: Task<Void, Never>?
  @ObservationIgnored private var targetLoop: ObservationLoop?

  private(set) var phase = Phase.closed
  private(set) var decision: Decision?
  /// The texts as typed; `GateCommand` cleans them.
  private(set) var approver = ""
  private(set) var reason = ""
  /// The saved approver or git's; nil until it is known.
  private var proposed: Approver?
  /// What was chosen when the dialog opened.
  private var target: ObservationTarget?
  /// The command that was confirmed: from then on, the one shown.
  private var confirmed: GateCommand?
  /// Counts the confirmed commands: the same one can be confirmed again in a later dialog.
  @ObservationIgnored private var confirmations = 0
  /// The reading after the command has not ended.
  private var isReadingState = false

  init(
    service: any ObservationService, decisions: any DecisionRunning,
    preferences: any ApproverPreferences, approvers: ApproverSource, text: StatusText = StatusText()
  ) {
    self.service = service
    self.decisions = decisions
    self.preferences = preferences
    self.approvers = approvers
    self.text = text
  }

  isolated deinit {
    approverTask?.cancel()
    targetLoop?.cancel()
  }

  var isOpen: Bool { phase != .closed }
  var isRunning: Bool { phase == .running }

  // MARK: Intents

  func open(_ decision: Decision, onClose: @escaping () -> Void) -> Bool {
    guard phase == .closed else { return false }
    self.decision = decision
    self.onClose = onClose
    target = service.snapshot.target
    approver = ""
    reason = ""
    proposed = nil
    confirmed = nil
    phase = .editing
    // Another project or feature was chosen: this decision is no longer the one the user sees.
    targetLoop = observeChanges(
      self, read: { $0.service.snapshot.target },
      onChange: { model, target in
        if model.phase == .editing, target != model.target { model.close() }
      })
    approverTask = Task { [weak self, approvers] in
      let proposed = await approvers.approver(forProject: decision.projectPath)
      guard !Task.isCancelled else { return }
      self?.propose(proposed)
    }
    // Otherwise the state shown can be 30 s old.
    if service.snapshot.mode != .live { service.requestRefresh() }
    return true
  }

  private func propose(_ proposed: Approver) {
    self.proposed = proposed
    if approver.isEmpty { approver = proposed.name }
  }

  func typeApprover(_ value: String) { if phase == .editing { approver = value } }
  func typeReason(_ value: String) { if phase == .editing { reason = value } }

  /// Runs the command shown, once. The only way to do it, and only `DecisionView` calls it (gate G5).
  func confirm() {
    guard canConfirm, let command, let decision else { return }
    phase = .running
    confirmed = command
    approverTask?.cancel()
    if isApproverChanged {
      preferences.setApprover(command.request.approver, forProject: decision.projectPath)
    }
    isReadingState = true
    confirmations += 1
    let confirmation = confirmations
    Task {
      phase = .finished(await decisions.run(command, project: decision.projectPath))
      await decisions.readAgain()
      // Not if this dialog was closed and another command was confirmed.
      if confirmation == confirmations { isReadingState = false }
    }
  }

  /// Cancels, or closes the result. While the command runs it does nothing.
  func close() {
    guard phase != .closed, phase != .running else { return }
    phase = .closed
    approverTask?.cancel()
    targetLoop?.cancel()
    onClose?()
    onClose = nil
  }

  // MARK: The command

  /// The command that would run, or the one that was confirmed. Nil while something is missing.
  var command: GateCommand? {
    if let confirmed { return confirmed }
    guard let decision, let path = aiDevPath else { return nil }
    return GateCommand(
      verb: decision.verb, executable: path, featureID: decision.featureID, state: decision.state,
      approver: approver, reason: reason)
  }

  private var aiDevPath: String? {
    guard let inUse = service.snapshot.inUse, inUse.usable else { return nil }
    return inUse.path
  }

  var canConfirm: Bool { phase == .editing && blocked == nil && command != nil }

  private enum Blocked {
    case state(WorkflowState)
    case unreadable, noAIDev, approver, reason
  }

  private var blocked: Blocked? {
    guard let decision else { return .unreadable }
    guard let state = currentState else { return .unreadable }
    if state != decision.state { return .state(state) }
    if aiDevPath == nil { return .noAIDev }
    if GateText.clean(approver).isEmpty { return .approver }
    if decision.verb == .abandon, GateText.clean(reason).isEmpty { return .reason }
    return nil
  }

  /// The feature's state in the last observation, nil when it does not have it.
  private var currentState: WorkflowState? {
    let snapshot = service.snapshot
    guard let decision, snapshot.target.chosenProject == decision.projectPath,
      phase != .editing || snapshot.target == target,
      case .stateReported(let state)? = snapshot.project?.feature(decision.featureID)?.state
    else { return nil }
    return state
  }

  // MARK: The approver

  var isReadingApprover: Bool { proposed == nil }

  /// Whether to start writing there instead of in the reason.
  var startsAtApprover: Bool { proposed?.origin == Approver.Origin.none }

  private var isApproverChanged: Bool { GateText.clean(approver) != proposed?.name }

  // MARK: Texts

  var title: String {
    decision?.verb == .abandon
      ? text.localized("decision.abandon.title") : text.localized("decision.approve.title")
  }

  var facts: [Fact] {
    guard let decision else { return [] }
    let name = (decision.projectPath as NSString).lastPathComponent
    let next = decision.verb == .abandon ? WorkflowState.abandoned : decision.state.next
    return [
      Fact(
        label: text.localized("decision.project"),
        text: "\(PlainText.singleLine(name)) — \(PlainText.singleLine(decision.projectPath))"),
      Fact(
        label: text.localized("panel.feature"), text: PlainText.singleLine(decision.featureID)),
      Fact(
        label: text.localized("decision.change"),
        text: next.map { text.change(decision.state, $0) } ?? text.name(decision.state)),
    ]
  }

  var approverLabel: String { text.localized("decision.approver") }

  /// Where the approver in the field comes from.
  var originText: String {
    if GateText.clean(approver).isEmpty {
      return isReadingApprover
        ? text.localized("panel.reading") : text.localized("decision.origin.none")
    }
    if isApproverChanged { return text.localized("decision.origin.typed") }
    return proposed?.origin == .saved
      ? text.localized("decision.origin.saved") : text.localized("decision.origin.git")
  }

  var reasonLabel: String {
    decision?.verb == .abandon
      ? text.localized("decision.reason.required") : text.localized("decision.reason.optional")
  }

  var commandLabel: String { text.localized("decision.command") }

  /// The whole command, or what is missing to have one.
  var commandText: String {
    if let command { return command.display }
    if aiDevPath == nil { return text.localized("decision.blocked.noAIDev") }
    return GateText.clean(approver).isEmpty
      ? text.localized("decision.command.needsApprover")
      : text.localized("decision.command.needsReason")
  }

  var notice: String {
    let notice = text.localized("decision.notice")
    return decision?.verb == .abandon
      ? notice + " " + text.localized("decision.notice.final") : notice
  }

  /// Why Confirm is not available.
  var blockedText: String? {
    switch phase == .editing ? blocked : nil {
    case nil: nil
    case .state(let state): text.format("decision.blocked.state", text.name(state))
    case .unreadable: text.localized("decision.blocked.unreadable")
    case .noAIDev: text.localized("decision.blocked.noAIDev")
    case .approver: text.localized("decision.blocked.approver")
    case .reason: text.localized("decision.blocked.reason")
    }
  }

  var confirmTitle: String { text.localized("decision.confirm") }
  var cancelTitle: String { text.localized("dialog.cancel") }
  var closeTitle: String { text.localized("decision.close") }
  var runningText: String { text.localized("decision.running") }

  // MARK: The result

  private var run: GateRun? { if case .finished(let run) = phase { run } else { nil } }
  var verdict: GateRun.Verdict? { run?.verdict }
  var result: StatusText.ResultText? { verdict.map(text.result) }

  /// The state read after the command, and kept current until the dialog closes.
  var stateNow: String {
    if isReadingState { return text.format("decision.stateNow", text.localized("panel.reading")) }
    return currentState.map { text.format("decision.stateNow", text.name($0)) }
      ?? text.localized("decision.blocked.unreadable")
  }

  var warningsLabel: String { text.localized("decision.warnings") }

  /// ai-dev's own text, nil when it wrote none.
  var warnings: String? {
    let warnings = PlainText.multiline(run?.warnings ?? "")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return warnings.isEmpty ? nil : warnings
  }
}

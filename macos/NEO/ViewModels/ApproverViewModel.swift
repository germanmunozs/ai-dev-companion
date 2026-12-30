import Foundation
import NEOCore
import Observation

/// The menu's dialog that shows and changes the approver of the project (spec 008 US3, FR-021). It decides
/// nothing: it only changes NEO's own preferences, and only on Save.
@MainActor
@Observable
final class ApproverViewModel: ApproverPresenting, DialogModel {
  @ObservationIgnored private let service: any ObservationService
  @ObservationIgnored private let preferences: any ApproverPreferences
  @ObservationIgnored private let approvers: ApproverSource
  @ObservationIgnored private let text: StatusText
  @ObservationIgnored private var onClose: (() -> Void)?
  @ObservationIgnored private var reading: Task<Void, Never>?
  @ObservationIgnored private var projectLoop: ObservationLoop?

  /// The project the open dialog is about; nil while it is closed.
  private var project: String?
  /// The text as typed.
  private(set) var name = ""
  /// What was read: the saved approver or git's. Nil until it is known.
  private var known: Approver?
  /// The user chose git's value: Save forgets the saved one.
  private var isGitChosen = false

  init(
    service: any ObservationService, preferences: any ApproverPreferences,
    approvers: ApproverSource, text: StatusText = StatusText()
  ) {
    self.service = service
    self.preferences = preferences
    self.approvers = approvers
    self.text = text
  }

  isolated deinit {
    reading?.cancel()
    projectLoop?.cancel()
  }

  var isOpen: Bool { project != nil }
  let isRunning = false

  // MARK: Intents

  func open(onClose: @escaping () -> Void) -> Bool {
    guard !isOpen, let project = service.snapshot.target.chosenProject else { return false }
    self.project = project
    self.onClose = onClose
    name = ""
    isGitChosen = false
    projectLoop = observeChanges(
      self, read: { $0.service.snapshot.target.chosenProject },
      onChange: { model, chosen in if model.isOpen, chosen != model.project { model.close() } })
    read { [approvers] in await approvers.approver(forProject: project) }
    return true
  }

  func type(_ value: String) {
    guard isOpen else { return }
    name = value
    // Also while git's value is being read: the user no longer wants it.
    if isGitChosen {
      isGitChosen = false
      reading?.cancel()
      known = known ?? Approver(name: "", origin: .none)
    }
  }

  /// Shows git's value. Nothing is forgotten until Save.
  func useGit() {
    guard let project, offersGit else { return }
    isGitChosen = true
    name = ""
    read { [approvers] in
      let email = await approvers.gitEmail(project)
      return Approver(name: email ?? "", origin: email == nil ? .none : .git)
    }
  }

  func save() {
    guard let project, canSave else { return }
    // Also when git's value was changed and written again.
    if isGitChosen || (!isChanged && known?.origin == .git) {
      preferences.setApprover(nil, forProject: project)
    } else if isChanged {
      preferences.setApprover(GateText.clean(name), forProject: project)
    }
    close()
  }

  /// Cancels.
  func close() {
    guard isOpen else { return }
    project = nil
    reading?.cancel()
    projectLoop?.cancel()
    onClose?()
    onClose = nil
  }

  /// A late answer never replaces what the user typed.
  private func read(_ approver: @escaping @Sendable () async -> Approver) {
    reading?.cancel()
    known = nil
    reading = Task { [weak self] in
      let approver = await approver()
      guard !Task.isCancelled, let self else { return }
      known = approver
      if name.isEmpty { name = approver.name }
    }
  }

  // MARK: What it shows

  var isReading: Bool { known == nil }
  private var isEmpty: Bool { GateText.clean(name).isEmpty }
  private var isChanged: Bool { GateText.clean(name) != known?.name }

  var canSave: Bool {
    guard let project, project == service.snapshot.target.chosenProject else { return false }
    return isGitChosen ? !isReading : !isEmpty
  }

  /// Only with a saved approver.
  var offersGit: Bool {
    guard let project, !isGitChosen else { return false }
    return preferences.approver(forProject: project) != nil
  }

  var title: String { text.localized("approver.title") }

  var projectText: String {
    guard let project else { return "" }
    let name = (project as NSString).lastPathComponent
    return "\(PlainText.singleLine(name)) — \(PlainText.singleLine(project))"
  }

  var originText: String {
    if isEmpty {
      if isReading { return text.localized("panel.reading") }
      return text.localized(isGitChosen ? "approver.git.none" : "decision.origin.none")
    }
    if !isGitChosen, isChanged { return text.localized("approver.typed") }
    return text.localized(known?.origin == .saved ? "decision.origin.saved" : "decision.origin.git")
  }

  var projectLabel: String { text.localized("decision.project") }
  var nameLabel: String { text.localized("decision.approver") }
  var useGitTitle: String { text.localized("approver.useGit") }
  var cancelTitle: String { text.localized("dialog.cancel") }
  var saveTitle: String { text.localized("approver.save") }
}

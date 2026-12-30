import NEOCore

/// The panel's tabs, in order (spec 006 FR-011).
enum PanelTab: CaseIterable, Hashable {
  case now, features, agents, environment
}

/// Everything a row of the panel can do. Nothing changes a project's or ai-dev's state: `decide` only opens
/// the dialog where a person confirms it (spec 008).
enum PanelAction: Equatable {
  case chooseProject
  case showFeatures
  /// Makes this the chosen feature: ai-dev's id, exactly as given.
  case chooseFeature(String)
  case decide(Decision)
  /// Puts this text on the pasteboard; NEO never runs it.
  case copy(String)
}

/// What sets a row apart. Each has a symbol and a text (FR-024).
enum PanelMark: CaseIterable, Hashable {
  /// Of a feature.
  case chosen, awaitingReview, unreadable
  /// Of an agent.
  case chosenAgent
  /// Of an environment check.
  case passes, fails
}

/// One row of a tab, as plain strings that already passed through `PlainText`.
struct PanelRow: Equatable {
  /// What the text is, for example "Role".
  var heading: String?
  var text: String
  /// A second line.
  var detail: String?
  var marks: [PanelMark] = []
  /// The marks as text, in the same order.
  var markNames: [String] = []
  /// Longer texts below everything else.
  var notes: [String] = []
  /// Set for a command template: what is shown, and what Copy copies.
  var command: String?
  var action: PanelAction?
  var actionTitle: String?

  /// Everything the row shows, for VoiceOver.
  var accessibilityLabel: String {
    let first = heading.map { "\($0): \(text)" } ?? text
    return ([first] + [detail].compactMap { $0 } + markNames + notes).joined(separator: ", ")
  }

  /// The feature the row is about, to follow it when others come and go.
  var featureID: String? {
    if case .chooseFeature(let id) = action { id } else { nil }
  }
}

/// The rows of each tab (spec 006 contracts/ui-surface.md, *The panel*). Text from ai-dev or the project
/// is inserted verbatim after `PlainText`: names and commands on one line, free text with its line breaks.
struct PanelRows {
  let text: StatusText

  func title(_ tab: PanelTab) -> String {
    switch tab {
    case .now: text.localized("panel.tab.now")
    case .features: text.localized("panel.tab.features")
    case .agents: text.localized("panel.tab.agents")
    case .environment: text.localized("panel.tab.environment")
    }
  }

  func rows(_ tab: PanelTab, _ snapshot: ObservationSnapshot, _ guide: GuideContent) -> [PanelRow] {
    if let rows = unavailable(snapshot) { return rows }
    switch tab {
    case .now: return now(snapshot, guide)
    case .features: return features(snapshot)
    case .agents: return snapshot.project.map { agents($0.setup) } ?? []
    case .environment: return snapshot.project.map { checks($0.environment) } ?? []
    }
  }

  /// What every tab shows in place of its content while there is no project to show (FR-016).
  private func unavailable(_ snapshot: ObservationSnapshot) -> [PanelRow]? {
    if snapshot.target.chosenProject == nil {
      return [
        PanelRow(
          text: text.localized("reason.nothingChosen"), action: .chooseProject,
          actionTitle: text.localized("menu.chooseProject"))
      ]
    }
    if !snapshot.isObserved { return [reading] }
    if snapshot.project == nil { return [PanelRow(text: text.full(snapshot.status))] }
    return nil
  }

  private var reading: PanelRow { PanelRow(text: text.localized("panel.reading")) }

  // MARK: Now

  func now(_ snapshot: ObservationSnapshot, _ guide: GuideContent) -> [PanelRow] {
    if let rows = unavailable(snapshot) { return rows }
    let status = PanelRow(text: text.full(snapshot.status))
    guard let chosen = snapshot.target.chosenFeature, let project = snapshot.target.chosenProject
    else {
      return [
        status,
        PanelRow(
          text: text.localized("panel.chooseFeature"), action: .showFeatures,
          actionTitle: text.localized("panel.showFeatures")),
      ]
    }
    let feature = snapshot.project?.feature(chosen)
    let id = feature?.id ?? chosen
    // Before the guide, so they do not move when it arrives.
    let first = [status] + (feature.map { decisions($0, project) } ?? [])
    switch guide {
    case .loaded(id, let report, _): return first + rows(report)
    case .failed(id, let failure): return first + [PanelRow(text: text.guideFailure(failure))]
    // Nothing yet, or still about another feature.
    default: return first + [reading]
    }
  }

  /// What a person can decide about the chosen feature: nothing when its state is final or unreadable (spec
  /// 008 FR-001).
  private func decisions(_ feature: ProjectFeature, _ project: String) -> [PanelRow] {
    guard case .stateReported(let state) = feature.state, let next = state.next else { return [] }
    func row(_ verb: GateRequest.Verb, to target: WorkflowState, _ key: String) -> PanelRow {
      PanelRow(
        heading: text.localized(key),
        text: "\(PlainText.singleLine(feature.id)): \(text.change(state, target))",
        action: .decide(
          Decision(verb: verb, projectPath: project, featureID: feature.id, state: state)),
        actionTitle: text.localized("\(key).button"))
    }
    return [
      row(.approve, to: next, "panel.approve"), row(.abandon, to: .abandoned, "panel.abandon"),
    ]
  }

  private func rows(_ report: GuideReport) -> [PanelRow] {
    var rows: [PanelRow] = []
    func add(_ heading: String, _ value: String) {
      rows.append(PanelRow(heading: text.localized(heading), text: value))
    }
    add(
      "panel.feature",
      joined(PlainText.singleLine(report.featureID), report.state.map(text.name)))
    add("panel.outcome", text.name(report.outcome))
    if let activity = report.activity { add("panel.activity", PlainText.multiline(activity)) }
    if let role = report.role { add("panel.role", text.name(role)) }
    if let availability = report.availability {
      // Without a valid configuration there is no agent to name.
      add(
        "panel.agent",
        joined(report.agentID.map(PlainText.singleLine), text.name(availability)))
    }
    for artifact in report.missingArtifacts {
      add("panel.missingArtifact", PlainText.singleLine(artifact))
    }
    for template in report.templates {
      // One line, so a line break hidden in a command cannot run it when pasted (research P10).
      let command = PlainText.singleLine(template.command)
      rows.append(
        PanelRow(
          heading: PlainText.multiline(template.label), text: command, command: command,
          action: .copy(command), actionTitle: text.localized("panel.copy")))
    }
    rows.append(PanelRow(text: PlainText.multiline(report.statement)))
    return rows
  }

  // MARK: Features

  private func features(_ snapshot: ObservationSnapshot) -> [PanelRow] {
    guard let project = snapshot.project, !project.features.isEmpty else {
      return [PanelRow(text: text.localized("panel.noFeatures"))]
    }
    let chosen = snapshot.target.chosenFeature.flatMap(project.feature)
    return project.features.map { feature in
      var marks: [PanelMark] = []
      if feature == chosen { marks.append(.chosen) }
      if feature.state == .stateReported(.implemented) { marks.append(.awaitingReview) }
      if feature.isUnreadable { marks.append(.unreadable) }
      return PanelRow(
        text: PlainText.singleLine(feature.id), detail: joined(state(feature), next(feature)),
        marks: marks, markNames: marks.map(text.name), action: .chooseFeature(feature.id))
    }
  }

  private func state(_ feature: ProjectFeature) -> String {
    switch feature.state {
    case .stateReported(let state): text.name(state)
    case .featureUnknown: text.name(GuideReport.Outcome.featureUnknown)
    case .stateInvalid: text.name(GuideReport.Outcome.stateInvalid)
    }
  }

  /// Nil when the state already says it.
  private func next(_ feature: ProjectFeature) -> String? {
    switch feature.next.outcome {
    case .stepRecommended(_, let activity): text.nextStep(PlainText.singleLine(activity))
    case .workflowTerminal: nil
    case .artifactsInconsistent(_, let missing):
      "\(text.name(GuideReport.Outcome.artifactsInconsistent)): "
        + missing.map(PlainText.singleLine).joined(separator: ", ")
    case .featureUnknown:
      feature.isUnreadable ? nil : text.name(GuideReport.Outcome.featureUnknown)
    case .stateInvalid: feature.isUnreadable ? nil : text.name(GuideReport.Outcome.stateInvalid)
    }
  }

  // MARK: Agents

  private func agents(_ setup: SetupReport) -> [PanelRow] {
    func row(_ heading: String, _ value: String) -> PanelRow {
      PanelRow(heading: text.localized(heading), text: value)
    }
    // Only an invalid configuration has no source.
    let source = setup.source.map(text.name) ?? text.name(setup.outcome)
    let agents = setup.agents.map { agent in
      let marks: [PanelMark] = agent.chosen ? [.chosenAgent] : []
      return PanelRow(
        text: PlainText.singleLine(agent.label),
        // The id is what the roles name.
        detail: joined(PlainText.singleLine(agent.id), text.name(agent.availability)),
        marks: marks, markNames: marks.map(text.name))
    }
    let roles = setup.roles.map {
      PanelRow(heading: text.name($0.role), text: PlainText.singleLine($0.agentID))
    }
    let warnings = setup.warnings.map { row("panel.warning", PlainText.multiline($0)) }
    let reasons = setup.reasons.map { reason in
      row(
        "panel.reason",
        [reason.code, reason.value].compactMap { $0 }.map(PlainText.multiline)
          .joined(separator: ": "))
    }
    return [row("panel.source", source)] + agents + roles + warnings + reasons
  }

  // MARK: Environment

  private func checks(_ environment: EnvironmentReport) -> [PanelRow] {
    environment.checks.map { check in
      let mark: PanelMark = check.failed ? .fails : .passes
      return PanelRow(
        text: PlainText.singleLine(check.name), detail: PlainText.singleLine(check.area),
        marks: [mark], markNames: [text.name(mark)],
        notes: check.failed
          ? [
            PlainText.multiline(check.explanation),
            text.remediation(PlainText.multiline(check.remediation)),
          ] : [])
    }
  }

  private func joined(_ parts: String?...) -> String {
    parts.compactMap { $0 }.joined(separator: " — ")
  }
}

/// NEO's names for ai-dev's fixed tokens, with the token beside them.
extension StatusText {
  func name(_ state: WorkflowState) -> String {
    named("state.\(state.token)", state.token)
  }

  func name(_ role: Role) -> String {
    named("role.\(role.rawValue)", role.rawValue)
  }

  func name(_ outcome: GuideReport.Outcome) -> String {
    named("outcome.\(outcome.rawValue)", outcome.rawValue)
  }

  func name(_ availability: GuideAvailability) -> String {
    named("availability.\(availability.rawValue)", availability.rawValue)
  }

  func name(_ availability: AgentAvailability) -> String {
    named("availability.\(availability.rawValue)", availability.rawValue)
  }

  func name(_ source: ConfigurationSource) -> String {
    named("source.\(source.rawValue)", source.rawValue)
  }

  func name(_ outcome: SetupReport.Outcome) -> String {
    named("setup.\(outcome.rawValue)", outcome.rawValue)
  }

  func name(_ mark: PanelMark) -> String {
    switch mark {
    case .chosen: localized("mark.chosen")
    case .awaitingReview: localized("mark.awaitingReview")
    case .unreadable: localized("mark.unreadable")
    case .chosenAgent: localized("mark.chosenAgent")
    case .passes: localized("mark.passes")
    case .fails: localized("mark.fails")
    }
  }

  func nextStep(_ activity: String) -> String { format("panel.nextStep", activity) }

  func remediation(_ value: String) -> String { format("panel.remediation", value) }

  /// Why the guide could not be read.
  func guideFailure(_ failure: ReadFailure) -> String {
    switch failure {
    case .exit2: reason(.aiDevFailed(exitCode: 2))
    case .unreadable: reason(.unreadableOutput)
    case .timedOut: reason(.timedOut)
    case .launchFailed: localized("reason.notStarted")
    }
  }

  private func named(_ key: String, _ token: String) -> String {
    "\(localized(key)) (\(token))"
  }
}

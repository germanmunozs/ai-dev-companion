import Foundation
import NEOCore
import Testing

@testable import NEO

/// Spec 006 SC-004, SC-008 and contracts/ui-surface.md (*The panel*): the rows of each tab.
@MainActor
struct PanelRowsTests {
  private func snapshot(
    project: ProjectSnapshot?, path: String? = "/p", feature: String? = "a",
    status: NEOStatus = NEOStatus(state: .idle), isObserved: Bool = true
  ) -> ObservationSnapshot {
    var snapshot = ObservationSnapshot(
      target: ObservationTarget(projectPath: path, featureID: feature))
    snapshot.project = project
    snapshot.status = status
    snapshot.isObserved = isObserved
    return snapshot
  }

  private func now(
    _ snapshot: ObservationSnapshot, _ guide: GuideContent, _ bundle: Bundle = TestBundles.english
  ) -> [PanelRow] {
    PanelRows(text: StatusText(bundle: bundle)).now(snapshot, guide)
  }

  private func loaded(_ report: GuideReport, _ bundle: Bundle = TestBundles.english) -> [PanelRow] {
    now(
      snapshot(
        // Final, so the rows are the guide's only: the decision's are tested below.
        project: PanelSample.project([(report.featureID, .approved)]), feature: report.featureID),
      .loaded(report.featureID, report, updating: false), bundle)
  }

  // MARK: Every value of the guide (SC-004)

  @Test("every value of each guide fixture is in Now, in both languages")
  func everyValue() throws {
    var reports = 0
    for guideCase in try PanelSample.guideCases() {
      let (_, result) = try PanelSample.read(guideCase)
      guard case .report(let report) = result else { continue }
      reports += 1
      let name = guideCase.lastPathComponent
      for bundle in [TestBundles.english, TestBundles.spanish] {
        let rows = loaded(report, bundle)
        let texts = rows.map(\.text)
        func has(_ value: String?, _ what: String) {
          guard let value else { return }
          #expect(texts.contains { $0.contains(value) }, "\(name): \(what)")
        }
        #expect(
          texts.contains(PlainText.singleLine(report.featureID) + stateSuffix(report, bundle)))
        has("(\(report.outcome.rawValue))", "outcome")
        has(report.state.map { "(\($0.token))" }, "state")
        has(report.activity.map(PlainText.multiline), "activity")
        has(report.role.map { "(\($0.rawValue))" }, "role")
        has(report.agentID.map(PlainText.singleLine), "agent")
        has(report.availability.map { "(\($0.rawValue))" }, "availability")
        for missing in report.missingArtifacts { #expect(texts.contains(missing), "\(name)") }
        let commands = rows.filter { $0.command != nil }
        #expect(
          commands.map(\.command) == report.templates.map { PlainText.singleLine($0.command) })
        #expect(commands.map(\.heading) == report.templates.map { PlainText.multiline($0.label) })
        #expect(rows.last?.text == PlainText.multiline(report.statement), "\(name)")
      }
    }
    #expect(reports == 14)
  }

  private func stateSuffix(_ report: GuideReport, _ bundle: Bundle) -> String {
    guard let state = report.state else { return "" }
    return " — " + StatusText(bundle: bundle).name(state)
  }

  @Test("the rows of a recommended step, in order, in English and Spanish")
  func order() throws {
    let (_, result) = try PanelSample.read(
      PanelSample.fixtures.appending(path: "ai-dev/v0.7.0/workflow-guide/tasked"))
    guard case .report(let report) = result else {
      Issue.record("not a report")
      return
    }
    let english = loaded(report)
    #expect(
      english.prefix(6).map { "\($0.heading ?? "-"): \($0.text)" } == [
        "-: Nothing needs your attention",
        "Feature: tasked — Tasked (tasked)",
        "Guidance: There is a next step (step_recommended)",
        "Activity: implement",
        "Role: Implementation (implementation)",
        "Agent: codex-cli — Available (available)",
      ])
    let spanish = loaded(report, TestBundles.spanish)
    #expect(
      spanish.prefix(6).map { "\($0.heading ?? "-"): \($0.text)" } == [
        "-: Nada necesita tu atención",
        "Feature: tasked — Con tareas (tasked)",
        "Orientación: Hay un siguiente paso (step_recommended)",
        "Actividad: implement",
        "Rol: Implementación (implementation)",
        "Agente: codex-cli — Disponible (available)",
      ])
  }

  // MARK: Approve (spec 008 FR-001, FR-003)

  @Test("Approve is right after the status, with the only step that follows, whatever the guide is")
  func approveRow() {
    for (bundle, heading, title) in [
      (TestBundles.english, "Next step for you", "Approve…"),
      (TestBundles.spanish, "Tu siguiente paso", "Aprobar…"),
    ] {
      let text = StatusText(bundle: bundle)
      for state in WorkflowState.allCases {
        let ready = snapshot(project: PanelSample.project([("a", state)]))
        let guides: [GuideContent] = [
          .nothing, .loading("a"), .failed("a", .timedOut),
          .loaded("a", PanelSample.guide("a", "x"), updating: false),
        ]
        for guide in guides {
          let rows = now(ready, guide, bundle)
          guard let next = state.next else {
            #expect(!rows.contains { $0.actionTitle == title })
            continue
          }
          #expect(rows[1].heading == heading)
          #expect(rows[1].text == "a: \(text.name(state)) → \(text.name(next))")
          #expect(rows[1].actionTitle == title)
          #expect(
            rows[1].action
              == .decide(Decision(verb: .approve, projectPath: "/p", featureID: "a", state: state)))
        }
      }
    }
  }

  @Test("Abandon is right after Approve, always to abandoned, and not for a final feature (US2)")
  func abandonRow() {
    for (bundle, heading, title) in [
      (TestBundles.english, "Stop this feature", "Abandon…"),
      (TestBundles.spanish, "Detener esta feature", "Abandonar…"),
    ] {
      let text = StatusText(bundle: bundle)
      for state in WorkflowState.allCases {
        let rows = now(snapshot(project: PanelSample.project([("a", state)])), .nothing, bundle)
        if state == .approved || state == .abandoned {
          #expect(!rows.contains { $0.actionTitle == title })
          continue
        }
        #expect(rows[2].heading == heading)
        #expect(rows[2].text == "a: \(text.name(state)) → \(text.name(.abandoned))")
        #expect(rows[2].actionTitle == title)
        #expect(
          rows[2].action
            == .decide(Decision(verb: .abandon, projectPath: "/p", featureID: "a", state: state)))
      }
    }
  }

  @Test(
    "no Approve or Abandon without a chosen feature, for one that cannot be read, nor in another tab"
  )
  func noApproveRow() {
    let rows = PanelRows(text: StatusText(bundle: TestBundles.english))
    func offers(_ snapshot: ObservationSnapshot, _ tab: PanelTab = .now) -> Bool {
      rows.rows(tab, snapshot, .nothing).contains {
        if case .decide = $0.action { true } else { false }
      }
    }
    let project = PanelSample.project([("a", .planned)])
    #expect(offers(snapshot(project: project)))
    #expect(!offers(snapshot(project: project, feature: nil)))
    #expect(!offers(snapshot(project: project, feature: "gone")))
    #expect(!offers(snapshot(project: project, isObserved: false)))
    #expect(!offers(snapshot(project: nil)))
    for state in [FeatureState.featureUnknown, .stateInvalid] {
      #expect(
        !offers(snapshot(project: PanelSample.project([feature("a", state, .stateInvalid)]))))
    }
    for tab in PanelTab.allCases where tab != .now {
      #expect(!offers(snapshot(project: project), tab))
    }
  }

  @Test("a hostile name is shown plain in the row, and decided on exactly as ai-dev gave it")
  func hostileApproveRow() {
    let id = "a\n\u{202E}b"
    let row = now(
      snapshot(project: PanelSample.project([(id, .draft)]), feature: id), .nothing)[1]
    #expect(row.text == "a b: Draft (draft) → Specified (specified)")
    #expect(
      row.action
        == .decide(Decision(verb: .approve, projectPath: "/p", featureID: id, state: .draft)))
  }

  @Test("a template is copied exactly as shown: one line (research P10)")
  func copiedAsShown() {
    let report = GuideReport(
      featureID: "a", outcome: .workflowTerminal, state: .approved,
      templates: [
        GuideTemplate(kind: "x", label: "l", command: "one\ntwo\u{202E}\tthree", humanSlots: [])
      ], statement: "s")
    let row = loaded(report).first { $0.command != nil }
    #expect(row?.command == "one two three")
    #expect(row?.text == "one two three")
    #expect(row?.action == .copy("one two three"))
    #expect(row?.actionTitle == "Copy")
  }

  @Test("the status text is first and never cut")
  func statusWhole() {
    let id = String(repeating: "x", count: 900)
    let status = NEOStatus(state: .awaitingReview, featureID: id, workflowState: "implemented")
    let rows = now(
      snapshot(project: PanelSample.project([("a", .planned)]), status: status),
      .loaded("a", PanelSample.guide("a", "s"), updating: false))
    #expect(rows.first?.text == "\(id) is waiting for your review")
  }

  // MARK: States of each tab

  @Test("no project: one row with a button that chooses it, in every tab")
  func noProject() {
    let rows = PanelRows(text: StatusText(bundle: TestBundles.english))
    for path in [nil, ""] as [String?] {
      let empty = snapshot(project: nil, path: path, status: .initial)
      for tab in PanelTab.allCases {
        let shown = rows.rows(tab, empty, .nothing)
        #expect(shown.map(\.text) == ["Choose a project"], "\(tab)")
        #expect(shown.first?.action == .chooseProject)
        #expect(shown.first?.actionTitle == "Choose Project…")
      }
    }
  }

  @Test("before the first read of a project every tab says Reading…, never the old status")
  func reading() {
    let rows = PanelRows(text: StatusText(bundle: TestBundles.english))
    let old = NEOStatus(state: .awaitingReview, featureID: "old", workflowState: "implemented")
    let unread = snapshot(project: nil, status: old, isObserved: false)
    for tab in PanelTab.allCases {
      #expect(rows.rows(tab, unread, .nothing).map(\.text) == ["Reading…"], "\(tab)")
    }
  }

  @Test("a project that could not be read: its reason alone, in every tab (FR-016)")
  func failedProject() {
    let rows = PanelRows(text: StatusText(bundle: TestBundles.spanish))
    let failed = snapshot(
      project: nil, status: NEOStatus(state: .unknown, reason: .aiDevTooOld(found: "v0.3.0")))
    for tab in PanelTab.allCases {
      #expect(
        rows.rows(tab, failed, .loaded("a", PanelSample.guide("a", "old"), updating: false))
          .map(\.text) == ["ai-dev v0.3.0 es anterior a v0.4.0"], "\(tab)")
    }
  }

  @Test("no chosen feature: the status, and a button that goes to Features")
  func noFeature() {
    for feature in [nil, ""] as [String?] {
      let rows = now(
        snapshot(project: PanelSample.project([("a", .planned)]), feature: feature), .nothing)
      #expect(rows.map(\.text) == ["Nothing needs your attention", "Choose a feature"])
      #expect(rows.last?.action == .showFeatures)
      #expect(rows.last?.actionTitle == "Show Features")
    }
  }

  @Test("the guide being read, of another feature, or failed: the status and that")
  func guideStates() {
    let ready = snapshot(project: PanelSample.project([("a", .planned)]))
    let status = "Nothing needs your attention"
    let approve = "a: Planned (planned) → Tasked (tasked)"
    let abandon = "a: Planned (planned) → Abandoned (abandoned)"
    for content in [
      GuideContent.nothing, .loading("a"), .loading("b"),
      .loaded("b", PanelSample.guide("b", "other"), updating: false), .failed("b", .timedOut),
    ] {
      #expect(
        now(ready, content).map(\.text) == [status, approve, abandon, "Reading…"], "\(content)")
    }
    for (failure, text) in [
      (ReadFailure.exit2, "ai-dev failed (exit code 2)"),
      (.unreadable, "ai-dev returned output NEO cannot read"),
      (.timedOut, "ai-dev did not respond"), (.launchFailed, "ai-dev could not be started"),
    ] {
      #expect(now(ready, .failed("a", failure)).map(\.text) == [status, approve, abandon, text])
    }
  }

  // MARK: Features (US3)

  private func features(
    _ features: [ProjectFeature], chosen: String? = nil, _ bundle: Bundle = TestBundles.english
  ) -> [PanelRow] {
    PanelRows(text: StatusText(bundle: bundle)).rows(
      .features, snapshot(project: PanelSample.project(features), feature: chosen), .nothing)
  }

  private func feature(
    _ id: String, _ state: FeatureState, _ next: NextStepReport.Outcome
  ) -> ProjectFeature {
    ProjectFeature(id: id, state: state, next: NextStepReport(featureID: id, outcome: next))
  }

  /// One feature of each kind, not in alphabetical order on purpose: the order is ai-dev's.
  private var kinds: [ProjectFeature] {
    [
      feature(
        "z-plan", .stateReported(.planned), .stepRecommended(state: .planned, activity: "tasks")),
      feature(
        "b-review", .stateReported(.implemented),
        .stepRecommended(state: .implemented, activity: "review")),
      feature("c-done", .stateReported(.approved), .workflowTerminal(state: .approved)),
      feature(
        "d-missing", .stateReported(.planned),
        .artifactsInconsistent(state: .planned, missing: ["plan.md", "spec.md"])),
      feature("e-invalid", .stateInvalid, .stateInvalid),
      feature("f-unknown", .featureUnknown, .featureUnknown),
    ]
  }

  @Test("each feature once, in ai-dev's order, with its state, next step and marks")
  func featureRows() {
    let english = features(kinds, chosen: "b-review")
    #expect(english.map(\.text) == kinds.map(\.id))
    #expect(
      english.map(\.detail) == [
        "Planned (planned) — Next step: tasks",
        "Implemented (implemented) — Next step: review",
        "Approved (approved)",
        "Planned (planned) — Artifacts are missing for this state (artifacts_inconsistent): plan.md, spec.md",
        "The workflow state is invalid (state_invalid)",
        "ai-dev does not know this feature (feature_unknown)",
      ])
    #expect(
      english.map(\.marks) == [
        [], [.chosen, .awaitingReview], [], [], [.unreadable], [.unreadable],
      ])
    #expect(english.map(\.action) == kinds.map { .chooseFeature($0.id) })
    let spanish = features(kinds, chosen: "z-plan", TestBundles.spanish)
    #expect(spanish[0].detail == "Planificada (planned) — Siguiente paso: tasks")
    #expect(spanish[0].marks == [.chosen])
  }

  @Test("a mark has a text in both languages, and VoiceOver reads the whole row")
  func marks() {
    for (bundle, titles) in [
      (
        TestBundles.english,
        ["Chosen", "Waiting for review", "Cannot be read", "Chosen", "Passes", "Fails"]
      ),
      (
        TestBundles.spanish,
        ["Elegida", "Espera revisión", "No se puede leer", "Elegido", "Pasa", "Falla"]
      ),
    ] {
      let text = StatusText(bundle: bundle)
      #expect(PanelMark.allCases.map(text.name) == titles)
    }
    #expect(
      features(kinds, chosen: "b-review")[1].accessibilityLabel
        == "b-review, Implemented (implemented) — Next step: review, Chosen, Waiting for review")
  }

  @Test("a next step that cannot be read is said, even when the state can")
  func unreadableNext() {
    let row = features([feature("a", .stateReported(.draft), .stateInvalid)])[0]
    #expect(row.detail == "Draft (draft) — The workflow state is invalid (state_invalid)")
  }

  @Test(
    "no features: one text; without a chosen one, or with one the project lacks, none is marked")
  func noFeatures() {
    #expect(features([]).map(\.text) == ["This project has no features"])
    #expect(features([], TestBundles.spanish).map(\.text) == ["Este proyecto no tiene features"])
    for chosen in [nil, "", "gone"] as [String?] {
      #expect(features(kinds, chosen: chosen).allSatisfy { !$0.marks.contains(.chosen) })
    }
  }

  @Test("200 features give 200 rows, quickly")
  func manyFeatures() {
    let many = (0..<200).map {
      feature(
        "f\($0)", .stateReported(.planned), .stepRecommended(state: .planned, activity: "tasks"))
    }
    let time = ContinuousClock().measure {
      #expect(features(many, chosen: "f150").count == 200)
    }
    #expect(time < .milliseconds(100))
  }

  @Test("a hostile id is shown plain, and chosen exactly as ai-dev gave it")
  func hostileFeature() {
    let id = "a\n\u{202E}<b>x</b>"
    let row = features([
      feature(
        id, .stateReported(.planned),
        .stepRecommended(state: .planned, activity: "one\n\u{2028}two"))
    ])[0]
    #expect(row.text == "a <b>x</b>")
    #expect(row.detail == "Planned (planned) — Next step: one two")
    #expect(row.action == .chooseFeature(id))
  }

  @Test("the whole-project fixtures: every feature's id, state and activity is there (SC-004)")
  func projectFixtures() throws {
    var seen = 0
    for path in [
      "ai-dev/v0.7.0/watch/project-snapshot", "fake-ai-dev/synthetic/watch/project-several",
      "fake-ai-dev/synthetic/watch/project-hostile-text",
    ] {
      let project = try #require(try PanelSample.watched(path), "\(path)")
      let rows = PanelRows(text: StatusText(bundle: TestBundles.english)).rows(
        .features, snapshot(project: project), .nothing)
      #expect(rows.count == project.features.count)
      for (row, feature) in zip(rows, project.features) {
        seen += 1
        #expect(row.text == PlainText.singleLine(feature.id))
        if case .stateReported(let state) = feature.state {
          #expect(row.detail?.contains("(\(state.token))") == true, "\(feature.id)")
        }
        if case .stepRecommended(_, let activity) = feature.next.outcome {
          #expect(row.detail?.contains(PlainText.singleLine(activity)) == true, "\(feature.id)")
        }
      }
    }
    #expect(seen > 10)
  }

  // MARK: Agents and Environment (US4)

  private func rows(
    _ tab: PanelTab, _ project: ProjectSnapshot, _ bundle: Bundle = TestBundles.english
  ) -> [PanelRow] {
    PanelRows(text: StatusText(bundle: bundle)).rows(tab, snapshot(project: project), .nothing)
  }

  private let setupAgents = [
    SetupAgent(
      id: "claude-code", label: "Claude Code", availability: .available, chosen: true),
    SetupAgent(id: "qwen-code", label: "Qwen Code", availability: .unavailable, chosen: false),
  ]

  @Test("Agents: the source, each agent, each role, then the warnings")
  func configuredAgents() {
    let project = PanelSample.project(
      setup: SetupReport(
        outcome: .configured, source: .project, agents: setupAgents,
        roles: [RoleAssignment(role: .planning, agentID: "claude-code")],
        warnings: ["chosen_agent_unavailable:x"], reasons: []))
    #expect(
      rows(.agents, project).map(\.accessibilityLabel) == [
        "Assignment: From this project's configuration (project)",
        "Claude Code, claude-code — Available (available), Chosen",
        "Qwen Code, qwen-code — Not available (unavailable)",
        "Planning (planning): claude-code",
        "Warning: chosen_agent_unavailable:x",
      ])
    #expect(
      rows(.agents, project, TestBundles.spanish).map(\.accessibilityLabel) == [
        "Asignación: De la configuración de este proyecto (project)",
        "Claude Code, claude-code — Disponible (available), Elegido",
        "Qwen Code, qwen-code — No disponible (unavailable)",
        "Planificación (planning): claude-code",
        "Aviso: chosen_agent_unavailable:x",
      ])
  }

  @Test("Agents: ai-dev's own assignment, and an invalid configuration with its reasons")
  func otherSetups() {
    let builtIn = PanelSample.project(setup: PanelSample.setup)
    #expect(
      rows(.agents, builtIn).map(\.accessibilityLabel) == [
        "Assignment: ai-dev's default (built_in)"
      ])
    let invalid = PanelSample.project(
      setup: SetupReport(
        outcome: .configurationInvalid, source: nil, agents: [], roles: [], warnings: [],
        reasons: [
          SetupReason(code: "unknown_agent", value: "nope"),
          SetupReason(code: "other", value: nil),
        ]))
    #expect(
      rows(.agents, invalid).map(\.accessibilityLabel) == [
        "Assignment: The configuration is not valid (configuration_invalid)",
        "Reason: unknown_agent: nope", "Reason: other",
      ])
    #expect(
      rows(.agents, invalid, TestBundles.spanish)[0].text
        == "La configuración no es válida (configuration_invalid)")
  }

  @Test("Environment: each check with its area and result; explanation and remediation if it fails")
  func environmentRows() {
    let project = PanelSample.project(
      environment: EnvironmentReport(
        ready: false,
        checks: [
          .init(id: "a", name: "Git", area: "Environment", failed: false),
          .init(
            id: "b", name: "Constitution", area: "Repository", failed: true,
            explanation: "It is missing.\nLook.", remediation: "Complete it."),
        ]))
    let english = rows(.environment, project)
    #expect(
      english.map(\.accessibilityLabel) == [
        "Git, Environment, Passes",
        "Constitution, Repository, Fails, It is missing.\nLook., What to do: Complete it.",
      ])
    #expect(english.map(\.marks) == [[.passes], [.fails]])
    #expect(
      rows(.environment, project, TestBundles.spanish).map(\.accessibilityLabel) == [
        "Git, Environment, Pasa",
        "Constitution, Repository, Falla, It is missing.\nLook., Qué hacer: Complete it.",
      ])
  }

  @Test("every value of each setup show and doctor fixture is shown (SC-004)")
  func everySetupAndCheck() throws {
    var projects: [(String, ProjectSnapshot)] = []
    for (name, exitCode, output) in try PanelSample.cases("setup-show") {
      if case .report(let setup) = SetupReport.interpret(
        exitCode: exitCode, standardOutput: output)
      {
        projects.append((name, PanelSample.project(setup: setup)))
      }
    }
    #expect(projects.count >= 4)
    let setups = projects.count
    for (name, exitCode, output) in try PanelSample.cases("doctor") {
      if case .report(let environment) = EnvironmentReport.interpret(
        exitCode: exitCode, standardOutput: output)
      {
        projects.append((name, PanelSample.project(environment: environment)))
      }
    }
    #expect(projects.count >= setups + 5)
    let hostile = "fake-ai-dev/synthetic/watch/project-hostile-text"
    projects.append((hostile, try #require(try PanelSample.watched(hostile))))

    for (name, project) in projects {
      for bundle in [TestBundles.english, TestBundles.spanish] {
        let setup = project.setup
        let agents = rows(.agents, project, bundle)
        #expect(
          agents.count == 1 + setup.agents.count + setup.roles.count + setup.warnings.count
            + setup.reasons.count, "\(name)")
        #expect(
          agents[0].text.contains(
            "(\(setup.source?.rawValue ?? setup.outcome.rawValue))"), "\(name)")
        for (row, value) in zip(agents.dropFirst(), setup.agents) {
          #expect(row.text == PlainText.singleLine(value.label))
          #expect(row.detail?.contains(PlainText.singleLine(value.id)) == true)
          #expect(row.detail?.contains("(\(value.availability.rawValue))") == true)
          #expect(row.marks == (value.chosen ? [.chosenAgent] : []))
        }
        let rest = agents.dropFirst(1 + setup.agents.count)
        for (row, value) in zip(rest, setup.roles) {
          #expect(row.heading?.contains("(\(value.role.rawValue))") == true)
          #expect(row.text == PlainText.singleLine(value.agentID))
        }
        let texts = rest.dropFirst(setup.roles.count).map(\.text)
        #expect(
          texts == setup.warnings.map(PlainText.multiline)
            + setup.reasons.map { [$0.code, $0.value].compactMap { $0 }.joined(separator: ": ") })

        let checks = rows(.environment, project, bundle)
        #expect(checks.count == project.environment.checks.count)
        for (row, check) in zip(checks, project.environment.checks) {
          #expect(row.text == PlainText.singleLine(check.name))
          #expect(row.detail == PlainText.singleLine(check.area))
          #expect(row.marks == [check.failed ? .fails : .passes])
          #expect(row.notes.count == (check.failed ? 2 : 0))
          if check.failed {
            #expect(row.notes[0] == PlainText.multiline(check.explanation))
            #expect(row.notes[1].hasSuffix(PlainText.multiline(check.remediation)))
          }
        }
        for row in agents + checks {
          #expect(row.action == nil)
          #expect(!row.accessibilityLabel.unicodeScalars.contains("\u{202E}"), "\(name)")
          #expect(!row.accessibilityLabel.unicodeScalars.contains("\u{7}"), "\(name)")
        }
      }
    }
  }

  // MARK: Untrusted text (SC-008)

  @Test("hostile text stays plain: no control or bidirectional character is left")
  func hostile() throws {
    let (_, result) = try PanelSample.read(
      PanelSample.fixtures.appending(path: "fake-ai-dev/synthetic/workflow-guide/hostile-text"))
    guard case .report(let report) = result else {
      Issue.record("not a report")
      return
    }
    let rows = loaded(report)
    let activity = try #require(rows.first { $0.heading == "Activity" }?.text)
    #expect(activity == "tasks  <b>**x**</b> [a](https://example.invalid)\n  %@ $(id)")
    for row in rows {
      for text in [row.heading, row.text, row.command, row.accessibilityLabel] {
        let bad = (text ?? "").unicodeScalars.filter {
          $0 != "\n"
            && ($0.properties.generalCategory == .control || (0x202A...0x202E).contains($0.value)
              || (0x2066...0x2069).contains($0.value) || (0x2028...0x2029).contains($0.value))
        }
        #expect(bad.isEmpty, "\(row)")
      }
      #expect(row.command?.contains("\n") != true)
    }
  }

  @Test("a row's VoiceOver label has everything it shows")
  func accessibilityLabels() {
    let row = PanelRow(heading: "Role", text: "Planning (planning)")
    #expect(row.accessibilityLabel == "Role: Planning (planning)")
    #expect(PanelRow(text: "alone").accessibilityLabel == "alone")
  }

  @Test("the tabs, in order, in English and Spanish")
  func tabs() {
    for (bundle, titles) in [
      (TestBundles.english, ["Now", "Features", "Agents", "Environment"]),
      (TestBundles.spanish, ["Ahora", "Features", "Agentes", "Entorno"]),
    ] {
      let rows = PanelRows(text: StatusText(bundle: bundle))
      #expect(PanelTab.allCases.map(rows.title) == titles)
    }
  }
}

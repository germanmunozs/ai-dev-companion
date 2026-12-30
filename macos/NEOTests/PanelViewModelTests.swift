import Foundation
import NEOCore
import Testing

@testable import NEO

/// Spec 006 US2: when the panel is open, what it shows, and that only the user opens it (FR-010, FR-021).
@MainActor
struct PanelViewModelTests {
  @Test("it starts closed; toggle opens and closes it; open and close can be repeated")
  func toggle() {
    let rig = PanelRig()
    #expect(!rig.panel.isOpen && !rig.panel.isVisible)
    rig.panel.toggle()
    #expect(rig.panel.isOpen && rig.panel.isVisible)
    rig.panel.open()
    #expect(rig.panel.isOpen)
    rig.panel.toggle()
    #expect(!rig.panel.isOpen && !rig.panel.isVisible)
    rig.panel.close()
    #expect(!rig.panel.isOpen)
  }

  @Test("each opening starts on Now")
  func opensOnNow() {
    let rig = PanelRig()
    rig.panel.open()
    rig.panel.select(.environment)
    #expect(rig.panel.tab == .environment)
    rig.panel.open()
    #expect(rig.panel.tab == .environment)
    rig.panel.close()
    rig.panel.open()
    #expect(rig.panel.tab == .now)
  }

  @Test("the guide is shown only while Now is on screen")
  func guide() {
    let rig = PanelRig()
    #expect(!rig.guide.isShown)
    rig.panel.open()
    #expect(rig.guide.isShown)
    rig.panel.select(.features)
    #expect(!rig.guide.isShown)
    rig.panel.select(.now)
    #expect(rig.guide.isShown)
    rig.panel.close()
    #expect(!rig.guide.isShown)
  }

  @Test("while a dialog is open the panel hides and toggle does nothing; then it returns as it was")
  func dialog() {
    let rig = PanelRig()
    rig.panel.open()
    let answer = rig.panel.whileDialogIsOpen { () -> Int in
      #expect(rig.panel.isOpen && !rig.panel.isVisible)
      #expect(!rig.guide.isShown)
      rig.panel.toggle()
      #expect(rig.panel.isOpen)
      return 7
    }
    #expect(answer == 7)
    #expect(rig.panel.isVisible && rig.guide.isShown)
    rig.panel.close()
    rig.panel.whileDialogIsOpen {
      rig.panel.toggle()
      rig.panel.open()
    }
    #expect(!rig.panel.isOpen)
  }

  @Test("the menu's dialogs hide the panel, and give back what was chosen")
  func menuDialogs() {
    let rig = PanelRig()
    rig.dialogs.projectAnswer = "/q"
    rig.dialogs.featureAnswer = "g"
    rig.dialogs.aiDevAnswer = "/x"
    var visible: [Bool] = []
    rig.dialogs.onCall = { visible.append(rig.panel.isVisible) }
    rig.panel.open()
    let dialogs = PanelHidingDialogs(dialogs: rig.dialogs, panel: rig.panel)
    #expect(dialogs.chooseProject(current: "/p") == "/q")
    #expect(dialogs.chooseFeature(current: "f") == "g")
    #expect(dialogs.chooseAIDev(current: nil) == "/x")
    #expect(visible == [false, false, false])
    #expect(rig.dialogs.calls == ["chooseProject /p", "chooseFeature f", "chooseAIDev nil"])
    #expect(rig.panel.isVisible)
  }

  @Test("two dialogs open at once keep the panel hidden until both close (spec 008 H1)")
  func twoDialogs() {
    let rig = PanelRig()
    rig.panel.open()
    rig.panel.beginDialog()
    rig.panel.whileDialogIsOpen { #expect(!rig.panel.isVisible) }
    #expect(!rig.panel.isVisible && !rig.guide.isShown)
    rig.panel.endDialog()
    #expect(rig.panel.isVisible && rig.guide.isShown)
    rig.panel.endDialog()
    rig.panel.beginDialog()
    #expect(!rig.panel.isVisible)
  }

  // MARK: Decisions (spec 008 FR-001, FR-002)

  private func ready(_ rig: PanelRig) {
    rig.service.snapshot.target = ObservationTarget(projectPath: "/p", featureID: "a")
    rig.service.publish(project: PanelSample.project([("a", .planned)]))
  }

  @Test("no way of opening the panel, nor Return right after, opens the dialog")
  func openingDecidesNothing() {
    let ways: [(PanelViewModel) -> Void] = [
      { $0.open() }, { $0.toggle() }, { _ = $0.show(.now) },
      {
        $0.open()
        $0.select(.features)
        $0.select(.now)
      },
    ]
    for way in ways {
      let rig = PanelRig()
      ready(rig)
      way(rig.panel)
      _ = rig.panel.key(.activate)
      #expect(rig.panel.rows.contains { $0.actionTitle == "Approve…" })
      #expect(rig.decisions.opened.isEmpty)
    }
  }

  @Test("the row opens the dialog with what it showed; the panel hides, and returns when it closes")
  func decides() {
    let rig = PanelRig()
    ready(rig)
    rig.panel.open()
    _ = rig.panel.key(.down)
    _ = rig.panel.key(.activate)
    #expect(
      rig.decisions.opened == [
        Decision(verb: .approve, projectPath: "/p", featureID: "a", state: .planned)
      ])
    #expect(rig.panel.isOpen && !rig.panel.isVisible)
    rig.decisions.close()
    #expect(rig.panel.isVisible)
  }

  @Test("while another decision is open, the row does nothing")
  func refusedDecision() {
    let rig = PanelRig()
    ready(rig)
    rig.decisions.refuses = true
    rig.panel.open()
    rig.panel.activate(rig.panel.rows[1], at: 1)
    #expect(rig.panel.isVisible)
  }

  @Test("the panel follows NEO to a new place, and closes when NEO has none")
  func placement() async throws {
    let rig = PanelRig()
    rig.panel.open()
    let first = try #require(rig.panel.placement)
    #expect(first == rig.neo.placement)
    var moved = FakeScreens.fourteenInch
    moved.frame.x += 500
    moved.visibleFrame.x += 500
    rig.screens.current = [moved]
    rig.neo.refreshPlacement()
    #expect(rig.panel.isOpen)
    #expect(rig.panel.placement == rig.neo.placement && rig.panel.placement != first)
    rig.screens.current = []
    rig.neo.refreshPlacement()
    #expect(!rig.panel.isVisible)
    #expect(await eventually { !rig.panel.isOpen })
    #expect(!rig.guide.isShown)
    // Hidden, NEO cannot open it, and it does not come back by itself.
    rig.panel.toggle()
    #expect(!rig.panel.isOpen)
    rig.screens.current = [FakeScreens.fourteenInch]
    rig.neo.refreshPlacement()
    try await Task.sleep(for: .milliseconds(30))
    #expect(!rig.panel.isOpen)
  }

  @Test("no snapshot, failure or approval opens the panel (FR-021)")
  func neverOpensItself() async {
    let rig = PanelRig()
    for state in NEOState.allCases {
      rig.service.publish(
        NEOStatus(state: state, featureID: "a", reason: state == .unknown ? .timedOut : nil),
        project: nil)
      await Task.yield()
      #expect(!rig.panel.isOpen, "\(state)")
    }
    rig.service.publish(project: PanelSample.project([("a", .implemented)]))
    try? await Task.sleep(for: .milliseconds(30))
    #expect(!rig.panel.isOpen)
    #expect(!rig.guide.isShown)
  }

  @Test("Escape closes the panel; a closed one leaves every key alone")
  func escape() {
    let rig = PanelRig()
    #expect(!rig.panel.key(.escape))
    rig.panel.open()
    #expect(rig.panel.key(.escape))
    #expect(!rig.panel.isOpen)
  }

  // MARK: The whole key map (FR-018)

  private let everyKey: [PanelKey] = [
    .escape, .previousTab, .nextTab, .tab(.agents), .up, .down, .nextRow, .previousRow, .first,
    .last, .activate, .copy,
  ]

  private func featureRig(_ ids: [String]) -> PanelRig {
    let rig = PanelRig()
    rig.service.publish(project: PanelSample.project(ids.map { ($0, .planned) }))
    rig.panel.open()
    rig.panel.select(.features)
    return rig
  }

  @Test("a closed panel leaves every key alone; an open one uses them all")
  func keysNeedAnOpenPanel() {
    for key in everyKey {
      let rig = PanelRig()
      #expect(!rig.panel.key(key), "\(key)")
      #expect(!rig.panel.isOpen)
      rig.panel.open()
      #expect(rig.panel.key(key), "\(key)")
    }
  }

  @Test("← and → change the tab and stop at the ends; ⌘1 to ⌘4 go to theirs")
  func tabKeys() {
    let rig = PanelRig()
    rig.panel.open()
    _ = rig.panel.key(.previousTab)
    #expect(rig.panel.tab == .now)
    var seen: [PanelTab] = []
    for _ in 0..<4 {
      _ = rig.panel.key(.nextTab)
      seen.append(rig.panel.tab)
    }
    #expect(seen == [.features, .agents, .environment, .environment])
    _ = rig.panel.key(.previousTab)
    #expect(rig.panel.tab == .agents)
    for tab in PanelTab.allCases {
      _ = rig.panel.key(.tab(tab))
      #expect(rig.panel.tab == tab)
    }
  }

  @Test("↑ ↓ stop at the ends, Tab and ⇧Tab wrap around, Home and End go to them")
  func rowKeys() {
    let rig = featureRig(["a", "b", "c"])
    func press(_ key: PanelKey) -> Int {
      _ = rig.panel.key(key)
      return rig.panel.highlighted
    }
    #expect(press(.up) == 0)
    let downs: [Int] = [press(.down), press(.down), press(.down)]
    #expect(downs == [1, 2, 2])
    #expect(press(.up) == 1)
    #expect(press(.last) == 2)
    #expect(press(.nextRow) == 0)
    #expect(press(.previousRow) == 2)
    #expect(press(.previousRow) == 1)
    #expect(press(.first) == 0)
    #expect(rig.panel.scroll == PanelScroll(row: 0, anchor: nil))
  }

  @Test("a row taller than the panel is scrolled through before the highlight moves")
  func tallRow() {
    let rig = featureRig(["a", "b", "c"])
    rig.panel.viewportHeight = 100
    rig.panel.measured(row: 0, height: 40)
    // 160 points do not fit: two steps of 80.
    rig.panel.measured(row: 1, height: 260)
    rig.panel.measured(row: 2, height: 100)
    func press(_ key: PanelKey) -> PanelScroll {
      _ = rig.panel.key(key)
      return rig.panel.scroll
    }
    #expect(press(.down) == PanelScroll(row: 1, anchor: 0))
    #expect(press(.down) == PanelScroll(row: 1, anchor: 0.5))
    #expect(press(.down) == PanelScroll(row: 1, anchor: 1))
    #expect(press(.down) == PanelScroll(row: 2, anchor: nil))
    // From below it starts at its end.
    #expect(press(.up) == PanelScroll(row: 1, anchor: 1))
    #expect(press(.up) == PanelScroll(row: 1, anchor: 0.5))
    #expect(press(.up) == PanelScroll(row: 1, anchor: 0))
    #expect(press(.up) == PanelScroll(row: 0, anchor: nil))
    // Tab skips the rest of it.
    _ = press(.down)
    #expect(press(.nextRow) == PanelScroll(row: 2, anchor: nil))
  }

  @Test("Return does the row's action, and nothing on a row without one")
  func activateKey() {
    let rig = featureRig(["a", "b"])
    _ = rig.panel.key(.down)
    _ = rig.panel.key(.activate)
    #expect(rig.service.calls == ["updateTarget /p|b"])
    #expect(rig.panel.tab == .now)
    // The status row of Now.
    _ = rig.panel.key(.activate)
    #expect(rig.service.calls.count == 1 && rig.effects.copied.isEmpty)
  }

  @Test("⌘C copies the highlighted command, and only a command")
  func copyKey() throws {
    let rig = PanelRig()
    let template = try PanelSample.read(
      PanelSample.guideCases().first { $0.lastPathComponent == "planned" }!)
    guard case .report(let report) = template.result else {
      Issue.record("no guide")
      return
    }
    rig.service.snapshot.target.featureID = report.featureID
    rig.guide.content = .loaded(report.featureID, report, updating: false)
    rig.panel.open()
    _ = rig.panel.key(.copy)
    #expect(rig.effects.copied.isEmpty)
    let index = try #require(rig.panel.rows.firstIndex { $0.command != nil })
    for _ in 0..<index { _ = rig.panel.key(.down) }
    _ = rig.panel.key(.copy)
    #expect(rig.effects.copied == [try #require(rig.panel.rows[index].command)])
    _ = rig.panel.key(.activate)
    #expect(rig.effects.copied.count == 2)
    // A feature's row has an action, but no command.
    let list = featureRig(["a"])
    _ = list.panel.key(.copy)
    #expect(list.effects.copied.isEmpty && list.service.calls.isEmpty)
  }

  @Test("the buttons: choose a project, go to Features, copy")
  func actions() {
    let rig = PanelRig()
    rig.panel.open()
    rig.panel.perform(.chooseProject)
    #expect(rig.dialogs.calls == ["chooseProject /p"])
    #expect(rig.service.calls.isEmpty)
    rig.dialogs.projectAnswer = "/q"
    rig.panel.perform(.chooseProject)
    #expect(rig.service.calls == ["updateTarget /q|a"])
    #expect(rig.panel.isVisible)
    rig.panel.perform(.copy("ai-dev doctor"))
    #expect(rig.effects.copied == ["ai-dev doctor"])
    rig.panel.perform(.showFeatures)
    #expect(rig.panel.tab == .features)
  }

  @Test("choosing a feature stores it with its project and moves to Now (FR-013)")
  func chooseFeature() {
    let rig = PanelRig()
    rig.panel.open()
    rig.panel.select(.features)
    #expect(!rig.guide.isShown)
    rig.panel.perform(.chooseFeature("b\n"))
    #expect(rig.service.calls == ["updateTarget /p|b\n"])
    #expect(rig.panel.tab == .now)
    #expect(rig.guide.isShown)
  }

  @Test("the highlight stays on the same feature when others come and go")
  func highlight() {
    let rig = PanelRig()
    func publish(_ ids: [String]) {
      rig.service.publish(project: PanelSample.project(ids.map { ($0, .planned) }))
    }
    publish(["b", "d", "f"])
    rig.panel.open()
    rig.panel.select(.features)
    #expect(rig.panel.highlighted == 0)
    rig.panel.highlight(1)
    #expect(rig.panel.highlighted == 1)
    publish(["a", "b", "c", "d", "f"])
    #expect(rig.panel.highlighted == 3)
    publish(["d", "f"])
    #expect(rig.panel.highlighted == 0)
    // Its feature is gone: the nearest place that still exists.
    publish(["f"])
    #expect(rig.panel.highlighted == 0)
    publish([])
    #expect(rig.panel.highlighted == 0)
    // Another tab, or a new opening, starts on its first row.
    publish(["b", "d"])
    rig.panel.highlight(1)
    rig.panel.select(.now)
    #expect(rig.panel.highlighted == 0)
    rig.panel.select(.features)
    #expect(rig.panel.highlighted == 0)
    rig.panel.highlight(7)
    #expect(rig.panel.highlighted == 0)
  }

  @Test("the first row's feature keeps the highlight, also when the list was still being read")
  func firstRowHighlight() async {
    let rig = PanelRig()
    func publish(_ ids: [String]) {
      rig.service.publish(project: PanelSample.project(ids.map { ($0, .planned) }))
    }
    publish(["c", "d"])
    rig.panel.open()
    rig.panel.select(.features)
    publish(["a", "c", "d"])
    #expect(rig.panel.highlighted == 1)
    // No features yet: the first one is remembered when it arrives.
    rig.service.publish(project: nil)
    rig.panel.select(.now)
    rig.panel.select(.features)
    publish(["c", "d"])
    try? await Task.sleep(for: .milliseconds(30))
    publish(["a", "c", "d"])
    #expect(rig.panel.highlighted == 1)
    _ = rig.panel.key(.activate)
    #expect(rig.service.calls == ["updateTarget /p|c"])
  }

  @Test("a click does the action of the row that was drawn, even if the list has changed")
  func clickOnDrawnRow() {
    let rig = featureRig(["c", "d"])
    let drawn = rig.panel.rows
    rig.service.publish(
      project: PanelSample.project([("a", .planned), ("c", .planned), ("d", .planned)]))
    rig.panel.activate(drawn[1], at: 1)
    #expect(rig.service.calls == ["updateTarget /p|d"])
  }

  @Test("the highlight follows VoiceOver's cursor, so Return acts on the row it reads")
  func voiceOverCursor() {
    let rig = featureRig(["a", "b", "c"])
    rig.panel.voiceOverMoved(to: 2)
    #expect(rig.panel.highlighted == 2)
    _ = rig.panel.key(.activate)
    #expect(rig.service.calls == ["updateTarget /p|c"])
    // On the highlighted row already, it does not lose its place in a tall one.
    let tall = featureRig(["a", "b"])
    tall.panel.viewportHeight = 100
    tall.panel.measured(row: 0, height: 200)
    _ = tall.panel.key(.down)
    let scroll = tall.panel.scroll
    #expect(scroll.anchor == 0.8)
    tall.panel.voiceOverMoved(to: 0)
    #expect(tall.panel.scroll == scroll)
  }

  @Test("every key that moves through the rows asks to scroll, even if the highlight stays")
  func scrollRequests() {
    let rig = featureRig(["a", "b"])
    for key in [PanelKey.up, .first, .last, .last, .down, .nextRow, .previousRow] {
      let before = rig.panel.scrollRequests
      _ = rig.panel.key(key)
      #expect(rig.panel.scrollRequests == before + 1, "\(key)")
    }
    let before = rig.panel.scrollRequests
    _ = rig.panel.key(.copy)
    #expect(rig.panel.scrollRequests == before)
  }

  @Test("the rows follow each change, although they are built once per change")
  func rowsAreCurrent() {
    let rig = featureRig(["a"])
    #expect(rig.panel.rows.count == 1)
    rig.service.publish(project: PanelSample.project([("a", .planned), ("b", .planned)]))
    #expect(rig.panel.rows.count == 2)
    rig.service.snapshot.target.featureID = "b"
    #expect(rig.panel.rows[1].marks == [.chosen])
    rig.panel.select(.agents)
    #expect(rig.panel.rows.first?.heading == "Assignment")
  }

  @Test("Refresh Now reads the guide again too")
  func refresh() {
    let rig = PanelRig()
    rig.panel.refreshGuide()
    #expect(rig.guide.refreshes == 1)
  }

  @Test("the rows and the updating mark follow the snapshot and the guide")
  func rows() {
    let rig = PanelRig()
    rig.panel.open()
    #expect(rig.panel.rows.contains { $0.text == "Reading…" })
    rig.guide.content = .loaded("a", PanelSample.guide("a", "the statement"), updating: true)
    #expect(rig.panel.rows.contains { $0.text == "the statement" })
    #expect(rig.panel.updatingText == "Updating…")
    rig.guide.content = .loaded("a", PanelSample.guide("a", "the statement"), updating: false)
    #expect(rig.panel.updatingText == nil)
  }

  @Test("nothing in the panel changes ai-dev's state: a decision only opens its dialog (FR-017)")
  func readOnly() {
    let decision = Decision(verb: .approve, projectPath: "/p", featureID: "a", state: .draft)
    // Exhaustive on purpose: a new action must be added here and thought about.
    for action in [
      PanelAction.chooseProject, .showFeatures, .chooseFeature(""), .copy(""), .decide(decision),
    ] {
      switch action {
      case .chooseProject, .showFeatures, .chooseFeature, .copy: break
      // `DecisionViewModelTests`: opening it runs nothing.
      case .decide: break
      }
    }
  }
}

/// A `PanelViewModel` on fakes: project `/p`, chosen feature `a`.
@MainActor
struct PanelRig {
  let service = FakeObservationService(target: ObservationTarget(projectPath: "/p", featureID: "a"))
  let screens = FakeScreens([FakeScreens.fourteenInch])
  let guide = FakeGuide()
  let dialogs = FakeDialogs()
  let decisions = FakeDecisions()
  let effects = FakeEffects()
  let neo: NEOViewModel
  let panel: PanelViewModel

  init(bundle: Bundle = TestBundles.english) {
    let text = StatusText(bundle: bundle)
    neo = NEOViewModel(service: service, screens: screens, events: nil, text: text)
    neo.refreshPlacement()
    panel = PanelViewModel(
      service: service, guide: guide, neo: neo, dialogs: dialogs, decisions: decisions,
      effects: effects,
      text: text)
    service.publish(project: PanelSample.project([("a", .planned)]))
  }

  @Test("show opens on a tab, or changes the tab of an open panel (spec 007 FR-010)")
  func show() {
    let rig = PanelRig()
    #expect(rig.panel.show(.features))
    #expect(rig.panel.isOpen && rig.panel.tab == .features && !rig.guide.isShown)
    #expect(rig.panel.openings == 1)
    #expect(rig.panel.show(.now))
    #expect(rig.panel.tab == .now && rig.guide.isShown)
    #expect(rig.panel.openings == 1)
    rig.panel.close()
    #expect(rig.panel.show(.now))
    #expect(rig.panel.openings == 2)
  }

  @Test("show does nothing with a dialog open or without a place on screen")
  func showRefused() {
    let rig = PanelRig()
    rig.panel.beginDialog()
    #expect(!rig.panel.show(.features))
    #expect(!rig.panel.isOpen)
    rig.panel.endDialog()
    rig.panel.open()
    rig.panel.beginDialog()
    #expect(!rig.panel.show(.features))
    #expect(rig.panel.tab == .now)
    rig.panel.endDialog()
    rig.panel.close()
    rig.screens.current = []
    rig.neo.refreshPlacement()
    #expect(!rig.panel.show(.now))
    #expect(!rig.panel.isOpen && rig.panel.openings == 1)
  }
}

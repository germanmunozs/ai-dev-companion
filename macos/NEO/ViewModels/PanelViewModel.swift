import NEOCore
import Observation

/// The keys the panel answers while it has the keyboard (spec 006 contracts/ui-surface.md).
enum PanelKey: Equatable {
  case escape
  case previousTab, nextTab
  case tab(PanelTab)
  /// These stop at the ends, and go through a row taller than the panel first.
  case up, down
  /// These wrap around.
  case nextRow, previousRow
  case first, last
  /// Does what the row's button does.
  case activate
  case copy
}

/// Where the rows are scrolled to: the highlighted one, and for one taller than the panel the part of it,
/// from 0 (its top) to 1 (its end).
struct PanelScroll: Equatable {
  var row: Int
  var anchor: Double?
}

/// The panel (spec 006 US2, data-model.md *PanelViewModel*): whether it is open, its tab and its rows.
/// Only the user opens it (FR-021), and nothing in it changes ai-dev's state: a decision is confirmed in its
/// own dialog (spec 008).
@MainActor
@Observable
final class PanelViewModel: PanelCommands {
  @ObservationIgnored private let service: any ObservationService
  @ObservationIgnored private let guide: any GuideService
  @ObservationIgnored private let neo: NEOViewModel
  @ObservationIgnored private let dialogs: any TargetDialogPresenting
  @ObservationIgnored private let decisions: any DecisionPresenting
  @ObservationIgnored private let effects: any AppEffects
  @ObservationIgnored private let text: StatusText
  @ObservationIgnored private var placementLoop: ObservationLoop?
  @ObservationIgnored private var highlightLoop: ObservationLoop?
  /// The last rows built, with everything they come from: the view asks for them many times per change.
  @ObservationIgnored private var built:
    (tab: PanelTab, snapshot: ObservationSnapshot, guide: GuideContent, rows: [PanelRow])?

  private(set) var isOpen = false
  @ObservationIgnored private(set) var openings = 0
  /// The decision's dialog is not modal, so the menu can open another one on top of it (spec 008 H1).
  private var openDialogs = 0
  /// One of NEO's dialogs is open: the panel hides, so the dialog is not under it (research P6).
  var isDialogOpen: Bool { openDialogs > 0 }
  private(set) var tab = PanelTab.now
  /// The highlighted row: its place, and its feature when it is about one.
  private var highlight = (index: 0, featureID: String?.none)
  private var anchor = 0.0
  /// Sizes the view reports: only it knows how tall a row's text is.
  var viewportHeight = 0.0
  private var rowHeights: [Int: Double] = [:]
  /// Grows with each key that moves through the rows, so the view scrolls back to a highlight that the
  /// pointer scrolled away, even if the key does not move it.
  private(set) var scrollRequests = 0

  init(
    service: any ObservationService, guide: any GuideService, neo: NEOViewModel,
    dialogs: any TargetDialogPresenting, decisions: any DecisionPresenting,
    effects: any AppEffects, text: StatusText = StatusText()
  ) {
    self.service = service
    self.guide = guide
    self.neo = neo
    self.dialogs = dialogs
    self.decisions = decisions
    self.effects = effects
    self.text = text
  }

  isolated deinit {
    placementLoop?.cancel()
    highlightLoop?.cancel()
  }

  // MARK: What the window shows

  /// Whether the window is on screen.
  var isVisible: Bool { isOpen && !isDialogOpen && placement != nil }
  var placement: Placement? { neo.placement }
  var rows: [PanelRow] {
    let (tab, snapshot, content) = (tab, service.snapshot, guide.content)
    if let built, built.tab == tab, built.guide == content, built.snapshot == snapshot {
      return built.rows
    }
    let rows = panelRows.rows(tab, snapshot, content)
    built = (tab, snapshot, content, rows)
    return rows
  }
  /// Shown while Now still has the previous answer.
  var updatingText: String? {
    guard tab == .now, case .loaded(_, _, updating: true) = guide.content else { return nil }
    return text.localized("panel.updating")
  }
  /// The index of the highlighted row. In Features it follows its feature; if that one is gone, it stays
  /// as near as it can.
  var highlighted: Int {
    let rows = rows
    if let id = highlight.featureID,
      let index = rows.firstIndex(where: { $0.featureID?.utf8.elementsEqual(id.utf8) == true })
    {
      return index
    }
    return max(0, min(highlight.index, rows.count - 1))
  }
  var scroll: PanelScroll {
    PanelScroll(row: highlighted, anchor: overflow > 0 ? anchor : nil)
  }
  /// How much of the highlighted row does not fit.
  private var overflow: Double {
    viewportHeight > 0 ? (rowHeights[highlighted] ?? 0) - viewportHeight : 0
  }
  func title(_ tab: PanelTab) -> String { panelRows.title(tab) }

  private var panelRows: PanelRows { PanelRows(text: text) }

  // MARK: Intents

  /// A click on NEO, a VoiceOver press or the shortcut. Ignored while a dialog is open.
  func toggle() {
    if isOpen, !isDialogOpen { close() } else { open() }
  }

  /// Opens on Now. An open panel stays as it is.
  func open() {
    if !isOpen { open(on: .now) }
  }

  /// A click on a notification (spec 007 FR-010).
  func show(_ tab: PanelTab) -> Bool {
    guard !isDialogOpen, neo.placement != nil else { return false }
    if isOpen { select(tab) } else { open(on: tab) }
    return true
  }

  private func open(on tab: PanelTab) {
    guard !isDialogOpen, neo.placement != nil else { return }
    self.tab = tab
    resetHighlight()
    isOpen = true
    openings += 1
    // If NEO hides, the panel closes, and does not return on its own.
    placementLoop = observeChanges(
      self, read: { $0.neo.placement },
      onChange: { panel, placement in if placement == nil { panel.close() } })
    // Rows that arrive later, or take the place of a feature that is gone, are followed from then on.
    highlightLoop = observeChanges(
      self, read: { $0.highlightedFeature }, onChange: { panel, _ in panel.rememberHighlight() })
    updateGuide()
  }

  func close() {
    isOpen = false
    placementLoop?.cancel()
    placementLoop = nil
    highlightLoop?.cancel()
    highlightLoop = nil
    built = nil
    updateGuide()
  }

  func select(_ tab: PanelTab) {
    if tab != self.tab {
      self.tab = tab
      resetHighlight()
    }
    updateGuide()
  }

  func highlight(_ index: Int) {
    let rows = rows
    guard rows.indices.contains(index) else { return }
    highlight = (index, rows[index].featureID)
    anchor = 0
  }

  /// VoiceOver's cursor went to a row: the keys act on the row it reads.
  func voiceOverMoved(to index: Int) {
    if index != highlighted { highlight(index) }
  }

  private func resetHighlight() {
    highlight = (0, nil)
    rememberHighlight()
    anchor = 0
    rowHeights = [:]
  }

  private var highlightedFeature: String? {
    let (rows, index) = (rows, highlighted)
    return rows.indices.contains(index) ? rows[index].featureID : nil
  }

  private func rememberHighlight() { highlight = (highlighted, highlightedFeature) }

  func measured(row: Int, height: Double) { rowHeights[row] = height }

  /// A click on a row, or its key: it becomes the highlighted one. `row` is the one the user saw at
  /// `index`; the list may have changed since it was drawn.
  func activate(_ row: PanelRow, at index: Int) {
    highlight = (index, row.featureID)
    anchor = 0
    if let action = row.action { perform(action) }
  }

  /// Whether the panel used the key.
  func key(_ key: PanelKey) -> Bool {
    guard isOpen else { return false }
    switch key {
    case .up, .down, .nextRow, .previousRow, .first, .last: scrollRequests += 1
    default: break
    }
    switch key {
    case .escape: close()
    case .previousTab: moveTab(-1)
    case .nextTab: moveTab(1)
    case .tab(let tab): select(tab)
    case .up: if !scrollRow(-1) { moveHighlight(-1) }
    case .down: if !scrollRow(1) { moveHighlight(1) }
    case .nextRow: highlight(highlighted + 1 < rows.count ? highlighted + 1 : 0)
    case .previousRow: highlight(highlighted > 0 ? highlighted - 1 : rows.count - 1)
    case .first: highlight(0)
    case .last: highlight(rows.count - 1)
    case .activate:
      let (rows, index) = (rows, highlighted)
      if rows.indices.contains(index) { activate(rows[index], at: index) }
    case .copy:
      let rows = rows
      if rows.indices.contains(highlighted), let command = rows[highlighted].command {
        effects.copy(command)
      }
    }
    return true
  }

  private func moveTab(_ step: Int) {
    let tabs = PanelTab.allCases
    if let index = tabs.firstIndex(of: tab), tabs.indices.contains(index + step) {
      select(tabs[index + step])
    }
  }

  private func moveHighlight(_ step: Int) {
    let index = highlighted + step
    guard rows.indices.contains(index) else { return }
    highlight(index)
    // Coming from below, a tall row starts at its end.
    if step < 0 { anchor = 1 }
  }

  /// Scrolls through a row that does not fit; false when there is no more of it in that direction.
  private func scrollRow(_ step: Double) -> Bool {
    guard overflow > 0, step > 0 ? anchor < 1 : anchor > 0 else { return false }
    // A bit less than the panel's height, so no line is skipped.
    anchor = min(1, max(0, anchor + step * viewportHeight * 0.8 / overflow))
    return true
  }

  func perform(_ action: PanelAction) {
    switch action {
    case .chooseProject:
      let target = service.snapshot.target
      let chosen = whileDialogIsOpen { dialogs.chooseProject(current: target.projectPath) }
      guard let chosen else { return }
      service.updateTarget(projectPath: chosen, featureID: target.featureID ?? "")
    case .showFeatures: select(.features)
    case .chooseFeature(let id):
      service.updateTarget(projectPath: service.snapshot.target.projectPath ?? "", featureID: id)
      select(.now)
    case .decide(let decision):
      let opened = decisions.open(decision, onClose: { [weak self] in self?.endDialog() })
      if opened { beginDialog() }
    case .copy(let text): effects.copy(text)
    }
  }

  func refreshGuide() { guide.refresh() }

  // MARK: Dialogs

  /// Hides the panel while `body` shows one of NEO's dialogs.
  func whileDialogIsOpen<Result>(_ body: () -> Result) -> Result {
    beginDialog()
    defer { endDialog() }
    return body()
  }

  func beginDialog() {
    openDialogs += 1
    updateGuide()
  }

  func endDialog() {
    openDialogs = max(0, openDialogs - 1)
    updateGuide()
  }

  private func updateGuide() {
    if isOpen, !isDialogOpen, tab == .now { guide.show() } else { guide.hide() }
  }
}

/// The approver's dialog, with the panel hidden while it is open.
@MainActor
final class PanelHidingApprover: ApproverPresenting {
  private let dialog: any ApproverPresenting
  private let panel: PanelViewModel

  init(dialog: any ApproverPresenting, panel: PanelViewModel) {
    self.dialog = dialog
    self.panel = panel
  }

  func open(onClose: @escaping () -> Void) -> Bool {
    let opened = dialog.open(onClose: { [weak panel] in
      panel?.endDialog()
      onClose()
    })
    if opened { panel.beginDialog() }
    return opened
  }
}

/// The menu's dialogs, with the panel hidden while each one is open.
@MainActor
struct PanelHidingDialogs: TargetDialogPresenting {
  let dialogs: any TargetDialogPresenting
  let panel: PanelViewModel

  func chooseProject(current: String?) -> String? {
    panel.whileDialogIsOpen { dialogs.chooseProject(current: current) }
  }

  func chooseFeature(current: String) -> String? {
    panel.whileDialogIsOpen { dialogs.chooseFeature(current: current) }
  }

  func chooseAIDev(current: String?) -> String? {
    panel.whileDialogIsOpen { dialogs.chooseAIDev(current: current) }
  }
}

import AppKit
import NEOCore
import Testing

@testable import NEO

/// Spec 008 research H1 and H2: the decision's window and its keys. No test takes the keyboard of whoever
/// runs them, and nothing is ever run.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct DialogWindowTests {
  @MainActor private final class Counts {
    var keyboard = 0
  }

  @MainActor private struct Rig {
    let decision: DecisionRig
    let counts = Counts()
    let controller: DialogWindowController

    init(git: String? = "git@example.invalid") {
      let decision = DecisionRig(git: git)
      self.decision = decision
      controller = DialogWindowController(
        model: decision.model, near: { FakeScreens.fourteenInch.frame },
        takeKeyboard: { [counts] window in
          counts.keyboard += 1
          window.orderFrontRegardless()
        })
    }

    var model: DecisionViewModel { decision.model }
    var window: DialogWindow { controller.window }

    func open() async -> Bool {
      guard await decision.open() else { return false }
      return await eventually { window.isVisible }
    }

    func close() async {
      model.close()
      _ = await eventually { !window.isVisible }
    }

    /// Gives the key as macOS does: first to the shortcuts, then to the focused view.
    @discardableResult
    func press(
      _ characters: String, _ keyCode: UInt16, _ flags: NSEvent.ModifierFlags = []
    ) throws -> Bool {
      let event = try #require(
        NSEvent.keyEvent(
          with: .keyDown, location: .zero, modifierFlags: flags,
          timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
          context: nil, characters: characters, charactersIgnoringModifiers: characters,
          isARepeat: false, keyCode: keyCode))
      if window.performKeyEquivalent(with: event) { return true }
      window.sendEvent(event)
      return false
    }

    /// Presses the key until `condition`: macOS draws the buttons, and their shortcuts, a moment after the
    /// dialog changes. A second press can do no harm: the dialog runs a command only once.
    func press(
      _ characters: String, _ keyCode: UInt16, _ flags: NSEvent.ModifierFlags = [],
      until condition: @MainActor () -> Bool
    ) async -> Bool {
      await eventually {
        if !condition() { _ = try? press(characters, keyCode, flags) }
        return condition()
      }
    }

    /// The text fields in the order they are shown.
    var fields: [NSTextField] {
      func all(_ view: NSView) -> [NSTextField] {
        ((view as? NSTextField).map { [$0] } ?? []) + view.subviews.flatMap(all)
      }
      return (window.contentView.map(all) ?? []).filter(\.isEditable)
        .sorted { $0.convert($0.bounds, to: nil).minY > $1.convert($1.bounds, to: nil).minY }
    }
  }

  @Test(
    "it can have the keyboard without activating NEO, and shows in the current space, full screen too"
  )
  func window() {
    let window = DialogWindow()
    #expect(window.canBecomeKey)
    #expect(window.styleMask.isSuperset(of: [.titled, .closable, .nonactivatingPanel]))
    #expect(window.collectionBehavior.isSuperset(of: [.canJoinAllSpaces, .fullScreenAuxiliary]))
    #expect(window.level == .floating)
    #expect(!window.hidesOnDeactivate)
  }

  @Test("it follows the dialog: shown with the keyboard once, then hidden and empty")
  func follows() async {
    let rig = Rig()
    #expect(!rig.window.isVisible)
    #expect(await rig.open())
    #expect(rig.window.title == "Approve this step?")
    #expect(rig.counts.keyboard == 1)
    #expect(rig.window.frame.width >= 400)
    rig.model.typeReason("ready")
    rig.decision.publish(.tasked)
    try? await Task.sleep(for: .milliseconds(30))
    #expect(rig.counts.keyboard == 1)
    await rig.close()
    #expect(!rig.window.isVisible)
    #expect(!rig.controller.hasContent)
  }

  @Test("Return alone does not confirm; ⌘Return does, only when Confirm is available")
  func confirmKeys() async throws {
    let rig = Rig(git: nil)
    #expect(await rig.open())
    #expect(await eventually { rig.fields.count == 2 })
    rig.window.makeFirstResponder(rig.fields.last)
    try rig.press("\r", 36)
    try rig.press("\r", 36, .command)
    #expect(rig.model.phase == .editing)
    rig.model.typeApprover("ana")
    #expect(rig.model.canConfirm)
    try await Task.sleep(for: .milliseconds(100))
    for field in rig.fields {
      rig.window.makeFirstResponder(field)
      try rig.press("\r", 36)
    }
    try rig.press(" ", 49)
    #expect(rig.model.phase == .editing)
    #expect(rig.decision.decisions.runs.isEmpty)
    #expect(await rig.press("\r", 36, .command) { rig.decision.decisions.runs.count == 1 })
    await rig.close()
  }

  @Test("Escape and the close button cancel while editing, and neither closes it while it runs")
  func closing() async throws {
    let rig = Rig()
    #expect(await rig.open())
    try rig.press("\u{1B}", 53)
    #expect(rig.model.phase == .closed)
    #expect(await eventually { !rig.window.isVisible })

    #expect(await rig.open())
    rig.window.performClose(nil)
    #expect(rig.model.phase == .closed)
    #expect(await eventually { !rig.window.isVisible })

    rig.decision.decisions.runGate.close()
    #expect(await rig.open())
    #expect(await rig.press("\r", 36, .command) { rig.model.phase == .running })
    #expect(
      await eventually { rig.window.standardWindowButton(.closeButton)?.isEnabled == false })
    try rig.press("\u{1B}", 53)
    _ = rig.controller.windowShouldClose(rig.window)
    #expect(rig.model.phase == .running && rig.window.isVisible)
    rig.decision.decisions.runGate.open()
    #expect(await eventually { rig.model.verdict != nil })
    #expect(
      await eventually { rig.window.standardWindowButton(.closeButton)?.isEnabled == true })
    // Now Return closes it: Close is the only button.
    #expect(await rig.press("\r", 36) { rig.model.phase == .closed })
    #expect(rig.decision.decisions.runs.count == 1)
  }

  @Test("cut, copy, paste, select all, undo and redo reach the text field, without an Edit menu")
  func editing() async throws {
    let window = DialogWindow()
    let field = NSTextField(string: "ready")
    window.contentView?.addSubview(field)
    window.makeFirstResponder(field)
    let editor = try #require(field.currentEditor() as? NSTextView)
    let calls = Calls()
    // A responder that records the actions, so the pasteboard of whoever runs the tests is not used.
    window.makeFirstResponder(calls)
    window.contentView?.addSubview(calls)
    window.makeFirstResponder(calls)
    for (key, flags) in [
      ("x", NSEvent.ModifierFlags.command), ("c", .command), ("v", .command), ("a", .command),
      ("z", .command), ("z", [.command, .shift]),
    ] {
      let event = try #require(
        NSEvent.keyEvent(
          with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
          context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false,
          keyCode: 0))
      #expect(window.performKeyEquivalent(with: event))
    }
    #expect(calls.actions == ["cut:", "copy:", "paste:", "selectAll:", "undo:", "redo:"])
    _ = editor
  }

  private final class Calls: NSView {
    var actions: [String] = []
    override var acceptsFirstResponder: Bool { true }
    override func tryToPerform(_ action: Selector, with object: Any?) -> Bool {
      actions.append(NSStringFromSelector(action))
      return true
    }
  }

  @Test("after a modal dialog on top, it takes the keyboard again when NEO leaves, once")
  func afterModal() async {
    let rig = Rig()
    let events = NotificationCenter()
    var taken = 0
    func modalEnded() {
      rig.window.takeKeyboardWhenNEOLeaves(events: events) { _ in taken += 1 }
    }
    func leave() {
      events.post(name: NSApplication.didResignActiveNotification, object: nil)
    }
    #expect(await rig.open())
    #expect(DialogWindow.inFront != nil)
    leave()
    #expect(taken == 0)
    modalEnded()
    modalEnded()
    leave()
    leave()
    #expect(taken == 1)
    // The modal dialog chose another feature: this one closes and takes nothing.
    modalEnded()
    await rig.close()
    leave()
    #expect(taken == 1)
  }

  @Test("the panel hides for the dialog and takes the keyboard again when it closes")
  func panelReturns() async throws {
    let decision = DecisionRig()
    let neo = NEOViewModel(
      service: decision.service, screens: FakeScreens([FakeScreens.fourteenInch]), events: nil,
      text: StatusText(bundle: TestBundles.english))
    neo.refreshPlacement()
    let panel = PanelViewModel(
      service: decision.service, guide: FakeGuide(), neo: neo, dialogs: FakeDialogs(),
      decisions: decision.model, effects: FakeEffects(),
      text: StatusText(bundle: TestBundles.english))
    let panelCounts = Counts()
    let panelController = PanelWindowController(
      viewModel: panel,
      takeKeyboard: {
        panelCounts.keyboard += 1
        $0.orderFrontRegardless()
      }, watchClicksOutside: { _ in {} })
    let dialog = DialogWindowController(
      model: decision.model, near: { nil }, takeKeyboard: { $0.orderFrontRegardless() })
    panel.open()
    #expect(await eventually { panelController.window.isVisible })
    panel.activate(panel.rows[1], at: 1)
    #expect(await eventually { dialog.window.isVisible && !panelController.window.isVisible })
    decision.model.close()
    #expect(await eventually { panelController.window.isVisible && !dialog.window.isVisible })
    #expect(panelCounts.keyboard == 2)
    panel.close()
    #expect(await eventually { !panelController.window.isVisible })
  }
}

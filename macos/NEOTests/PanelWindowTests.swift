import AppKit
import NEOCore
import Testing

@testable import NEO

/// Spec 006 research P6: NEO's extra windows and the pointer on NEO.
@MainActor
struct PanelWindowTests {
  @MainActor private struct Rig {
    let service = FakeObservationService()
    let screens = FakeScreens([FakeScreens.fourteenInch])
    let neo: NEOViewModel
    let bubble: BubbleViewModel

    init() {
      neo = NEOViewModel(
        service: service, screens: screens, events: nil,
        text: StatusText(bundle: TestBundles.english))
      neo.refreshPlacement()
      bubble = BubbleViewModel(neo: neo, isPanelOpen: { false }, sleep: { _ in })
    }
  }

  @Test("the bubble's window ignores the pointer, can never become key, and is at NEO's level")
  func bubblePanel() {
    let panel = BubblePanel()
    #expect(panel.ignoresMouseEvents)
    #expect(!panel.canBecomeKey)
    #expect(!panel.canBecomeMain)
    #expect(panel.styleMask.contains(.nonactivatingPanel))
    #expect(panel.level == NotchPanel.windowLevel)
    #expect(panel.collectionBehavior == NotchPanel().collectionBehavior)
    #expect(panel.animationBehavior == .none)
    #expect(!panel.isAccessibilityElement())
  }

  @Test("the bubble's window follows the bubble: shown under NEO, resized with the text, hidden")
  func follows() async throws {
    let rig = Rig()
    let controller = BubbleWindowController(viewModel: rig.bubble)
    let placement = try #require(rig.neo.placement)
    #expect(!controller.panel.isVisible)
    rig.bubble.pointerEntered()
    #expect(await eventually { controller.panel.isVisible })
    let first = LayoutRect(controller.panel.frame)
    #expect(first.maxY == placement.windowFrame.minY - 4)
    #expect(first.width > 40 && first.width < 400)
    #expect(!controller.panel.isKeyWindow)

    rig.service.publish(
      NEOStatus(
        state: .awaitingReview, featureID: "a\n" + String(repeating: "wide ", count: 900),
        workflowState: "implemented"))
    #expect(await eventually { controller.panel.frame.width == 400 })
    // Still one line.
    #expect(LayoutRect(controller.panel.frame).height == first.height)

    rig.bubble.pointerLeft()
    #expect(await eventually { !controller.panel.isVisible })
  }

  @Test("NEO's view watches the pointer while another app is active, and a click hides the bubble")
  func tracking() async throws {
    let rig = Rig()
    let view = NEOHostingView(rootView: NEOFaceView(model: rig.neo))
    view.frame = NSRect(x: 0, y: 0, width: 200, height: 32)
    view.bubbleViewModel = rig.bubble
    let area = try #require(view.trackingAreas.first { $0.owner is PointerTracker })
    #expect(area.options.isSuperset(of: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect]))
    let tracker = try #require(area.owner as? PointerTracker)
    tracker.onEnter()
    #expect(await eventually { rig.bubble.isVisible })
    let click = try #require(
      NSEvent.mouseEvent(
        with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
    view.mouseDown(with: click)
    #expect(!rig.bubble.isVisible)
    tracker.onExit()
    tracker.onEnter()
    #expect(await eventually { rig.bubble.isVisible })
    tracker.onExit()
    #expect(!rig.bubble.isVisible)
  }

  // MARK: The panel (US2)

  private func click(
    _ type: NSEvent.EventType, _ flags: NSEvent.ModifierFlags = []
  ) throws -> NSEvent {
    try #require(
      NSEvent.mouseEvent(
        with: type, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
        context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
  }

  /// Counts what the controller does; it never takes the keyboard of whoever runs the tests.
  @MainActor private final class Counts {
    var keyboard = 0
    var monitors = 0
    var onClickOutside: (() -> Void)?
  }

  private func controller(
    _ rig: PanelRig, _ counts: Counts, keyboard: KeyboardReturn = KeyboardReturn()
  ) -> PanelWindowController {
    PanelWindowController(
      viewModel: rig.panel, keyboard: keyboard,
      takeKeyboard: { window in
        counts.keyboard += 1
        window.orderFrontRegardless()
      },
      watchClicksOutside: { handler in
        counts.monitors += 1
        counts.onClickOutside = handler
        return {
          counts.monitors -= 1
          counts.onClickOutside = nil
        }
      })
  }

  @Test("the panel's window can become key but never main, and is at NEO's level")
  func panelWindow() {
    let window = PanelWindow()
    #expect(window.canBecomeKey)
    #expect(!window.canBecomeMain)
    #expect(!window.ignoresMouseEvents)
    #expect(window.styleMask.contains(.nonactivatingPanel))
    #expect(window.level == NotchPanel.windowLevel)
    #expect(window.collectionBehavior == NotchPanel().collectionBehavior)
    #expect(window.animationBehavior == .none)
  }

  @Test("it opens under NEO, takes the keyboard once, moves with NEO, and releases all on closing")
  func panelFollows() async throws {
    let rig = PanelRig()
    let counts = Counts()
    let controller = controller(rig, counts)
    #expect(!controller.hasContent)
    rig.panel.open()
    #expect(await eventually { controller.window.isVisible })
    let placement = try #require(rig.neo.placement)
    #expect(LayoutRect(controller.window.frame) == PanelLayout.panel(for: placement))
    #expect(counts.keyboard == 1 && counts.monitors == 1)
    #expect(controller.hasContent)

    var moved = FakeScreens.fourteenInch
    moved.frame.x += 300
    moved.visibleFrame.x += 300
    rig.screens.current = [moved]
    rig.neo.refreshPlacement()
    let second = try #require(rig.neo.placement)
    #expect(
      await eventually {
        LayoutRect(controller.window.frame) == PanelLayout.panel(for: second)
      })
    // News and moves never ask for the keyboard again (FR-021).
    rig.service.publish(project: PanelSample.project([("a", .implemented)]))
    try await Task.sleep(for: .milliseconds(30))
    #expect(counts.keyboard == 1 && counts.monitors == 1)

    rig.panel.close()
    #expect(await eventually { !controller.window.isVisible })
    #expect(counts.monitors == 0)
    #expect(!controller.hasContent)
  }

  @Test("a click outside closes it; during a dialog it is hidden, unwatched, and then returns")
  func outsideAndDialog() async throws {
    let rig = PanelRig()
    let counts = Counts()
    let controller = controller(rig, counts)
    rig.panel.open()
    #expect(await eventually { controller.window.isVisible })
    counts.onClickOutside?()
    #expect(!rig.panel.isOpen)
    #expect(await eventually { !controller.window.isVisible })

    rig.panel.open()
    #expect(await eventually { controller.window.isVisible })
    rig.panel.beginDialog()
    #expect(await eventually { !controller.window.isVisible })
    #expect(counts.monitors == 0)
    rig.panel.endDialog()
    #expect(await eventually { controller.window.isVisible })
    #expect(counts.keyboard == 3 && counts.monitors == 1)
    rig.panel.close()
    #expect(await eventually { !controller.window.isVisible })
  }

  @Test("the panel's keys reach it before any view; other keys go on")
  func panelKeys() throws {
    let window = PanelWindow()
    var keys: [PanelKey] = []
    window.onKey = {
      keys.append($0)
      return true
    }
    func press(
      _ code: UInt16, _ characters: String = "", _ flags: NSEvent.ModifierFlags = []
    ) throws -> NSEvent {
      try #require(
        NSEvent.keyEvent(
          with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
          context: nil, characters: characters, charactersIgnoringModifiers: characters,
          isARepeat: false, keyCode: code))
    }
    window.sendEvent(try press(53, "\u{1B}"))
    #expect(keys == [.escape])
    let arrow: NSEvent.ModifierFlags = [.numericPad, .function]
    let expected: [(UInt16, NSEvent.ModifierFlags, PanelKey)] = [
      (123, arrow, .previousTab), (124, arrow, .nextTab), (126, arrow, .up), (125, arrow, .down),
      (48, [], .nextRow), (48, .shift, .previousRow), (115, .function, .first),
      (119, .function, .last), (36, [], .activate), (76, .numericPad, .activate),
      (49, [], .activate), (18, .command, .tab(.now)), (19, .command, .tab(.features)),
      (20, .command, .tab(.agents)), (21, .command, .tab(.environment)), (8, .command, .copy),
    ]
    for (code, flags, key) in expected {
      #expect(PanelWindow.key(for: try press(code, "c", flags)) == key, "\(code)")
    }
    for (code, flags) in [
      (0, []), (8, []), (18, []), (8, [.command, .shift]), (123, [.command, .function]),
      (49, .control), (48, .option), (36, .command),
    ] as [(UInt16, NSEvent.ModifierFlags)] {
      #expect(PanelWindow.key(for: try press(code, "x", flags)) == nil, "\(code)")
    }
    // On a Russian keyboard the C key types another letter, but with Command it is still C.
    for (withCommand, alone, key) in [("c", "с", .copy), ("C", "c", .copy), ("j", "c", nil)]
      as [(String, String, PanelKey?)]
    {
      let event = try #require(
        NSEvent.keyEvent(
          with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: 0,
          context: nil, characters: withCommand, charactersIgnoringModifiers: alone,
          isARepeat: false, keyCode: 8))
      #expect(PanelWindow.key(for: event) == key, "\(withCommand) \(alone)")
    }
    // With Command they arrive as key equivalents.
    keys = []
    #expect(window.performKeyEquivalent(with: try press(19, "2", .command)))
    #expect(window.performKeyEquivalent(with: try press(8, "c", .command)))
    #expect(keys == [.tab(.features), .copy])
  }

  @Test("a primary click opens and closes the panel; a secondary or Control-click leaves it alone")
  func clicks() throws {
    let rig = PanelRig()
    let view = NEOHostingView(rootView: NEOFaceView(model: rig.neo))
    view.panelViewModel = rig.panel
    view.mouseDown(with: try click(.leftMouseDown))
    #expect(rig.panel.isOpen)
    view.rightMouseDown(with: try click(.rightMouseDown))
    view.mouseDown(with: try click(.leftMouseDown, .control))
    #expect(rig.panel.isOpen)
    view.mouseDown(with: try click(.leftMouseDown))
    #expect(!rig.panel.isOpen)
  }

  @Test("copying puts exactly that text on the pasteboard, as plain text only")
  func pasteboard() {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    pasteboard.setString("old", forType: .html)
    AppKitEffects(pasteboard: pasteboard).copy("ai-dev doctor <b>")
    #expect(pasteboard.string(forType: .string) == "ai-dev doctor <b>")
    #expect(pasteboard.string(forType: .html) == nil)
  }

  // MARK: The keyboard after a click on a notification (spec 007 research N2)

  /// The Mac around NEO; no test activates or hides an app.
  @MainActor private final class Desktop {
    var isNEOActive = false
    /// The front app; nil when it is NEO.
    var front: String? = "Editor"
    var gone: Set<String> = []
    var calls: [String] = []
    /// Whether the time after a click outside the panel has passed.
    var isClickOver = false
    private let events = NotificationCenter()

    var keyboard: KeyboardReturn {
      KeyboardReturn(
        isActive: { self.isNEOActive },
        frontApp: {
          guard let app = self.front else { return nil }
          return {
            guard !self.gone.contains(app) else { return false }
            self.calls.append("activate \(app)")
            return true
          }
        },
        hide: { self.calls.append("hide") },
        sleep: { _ in
          while await !self.isClickOver { try await Task.sleep(for: .milliseconds(1)) }
        }, events: events)
    }

    /// macOS makes NEO the active app after the click.
    func activateNEO() {
      isNEOActive = true
      front = nil
    }

    func leaveNEO(for app: String) {
      isNEOActive = false
      front = app
      events.post(name: NSApplication.didResignActiveNotification, object: nil)
    }
  }

  @Test("after a click, closing the panel gives the keyboard back, once")
  func keyboardBack() async {
    let (rig, counts, desktop) = (PanelRig(), Counts(), Desktop())
    let keyboard = desktop.keyboard
    let controller = controller(rig, counts, keyboard: keyboard)
    keyboard.notificationClicked()
    _ = rig.panel.show(.now)
    #expect(await eventually { controller.window.isVisible })
    #expect(counts.keyboard == 1)
    #expect(!controller.window.takesKeyboardAgain)
    desktop.activateNEO()
    // One of NEO's dialogs hides the panel for a moment: it is not a close.
    rig.panel.beginDialog()
    #expect(await eventually { !controller.window.isVisible })
    rig.panel.endDialog()
    #expect(await eventually { controller.window.isVisible })
    #expect(desktop.calls.isEmpty)
    #expect(!controller.window.takesKeyboardAgain)
    rig.panel.close()
    #expect(await eventually { desktop.calls == ["activate Editor"] })
    // Opened in another way, nothing is given back.
    rig.panel.open()
    #expect(await eventually { controller.window.isVisible })
    #expect(controller.window.takesKeyboardAgain)
    rig.panel.close()
    #expect(await eventually { !controller.window.isVisible })
    #expect(desktop.calls == ["activate Editor"])
  }

  @Test("after a click during a dialog, the last window to close gives the keyboard back, once")
  func keyboardAfterDialog() async {
    for isPanelOpen in [true, false] {
      let (rig, counts, desktop) = (PanelRig(), Counts(), Desktop())
      let keyboard = desktop.keyboard
      let controller = controller(rig, counts, keyboard: keyboard)
      if isPanelOpen {
        rig.panel.open()
        #expect(await eventually { controller.window.isVisible })
      }
      rig.panel.beginDialog()
      #expect(await eventually { !controller.window.isVisible })
      keyboard.notificationClicked()
      #expect(!rig.panel.show(.now))
      desktop.activateNEO()
      if isPanelOpen {
        // NEO loses its place on screen: the panel closes, but the dialog still has the keyboard.
        rig.panel.close()
        #expect(await eventually { !controller.hasContent })
      }
      #expect(desktop.calls.isEmpty, "\(isPanelOpen)")
      rig.panel.endDialog()
      #expect(await eventually { desktop.calls == ["activate Editor"] }, "\(isPanelOpen)")
      #expect(!keyboard.isPending)
    }
  }

  @Test("nothing is given back when the user went to another app, by a click or with ⌘Tab")
  func keyboardAlreadyElsewhere() async {
    for byClick in [true, false] {
      let (rig, counts, desktop) = (PanelRig(), Counts(), Desktop())
      let keyboard = desktop.keyboard
      let controller = controller(rig, counts, keyboard: keyboard)
      keyboard.notificationClicked()
      _ = rig.panel.show(.now)
      #expect(await eventually { controller.window.isVisible })
      desktop.activateNEO()
      // The click arrives before macOS activates the other app.
      if byClick { counts.onClickOutside?() }
      desktop.leaveNEO(for: "Browser")
      if !byClick { rig.panel.close() }
      #expect(await eventually { !controller.window.isVisible })
      desktop.isClickOver = true
      await keyboard.clickCheck?.value
      #expect(desktop.calls.isEmpty, "\(byClick)")
    }
  }

  @Test("a click that activates no app, as on the menu bar, gives the keyboard back")
  func keyboardClickOnNoApp() async {
    let (rig, counts, desktop) = (PanelRig(), Counts(), Desktop())
    let keyboard = desktop.keyboard
    let controller = controller(rig, counts, keyboard: keyboard)
    keyboard.notificationClicked()
    _ = rig.panel.show(.now)
    #expect(await eventually { controller.window.isVisible })
    desktop.activateNEO()
    counts.onClickOutside?()
    // First the panel closes: macOS may still be activating the app the click went to.
    #expect(await eventually { !controller.hasContent })
    #expect(desktop.calls.isEmpty)
    desktop.isClickOver = true
    await keyboard.clickCheck?.value
    #expect(desktop.calls == ["activate Editor"])
  }

  @Test("after ⌘Tab to another app, the panel takes the keyboard again when a dialog ends")
  func keyboardAfterLeaving() async {
    let (rig, counts, desktop) = (PanelRig(), Counts(), Desktop())
    let keyboard = desktop.keyboard
    let controller = controller(rig, counts, keyboard: keyboard)
    keyboard.notificationClicked()
    _ = rig.panel.show(.now)
    #expect(await eventually { controller.window.isVisible })
    desktop.activateNEO()
    desktop.leaveNEO(for: "Browser")
    rig.panel.beginDialog()
    #expect(await eventually { !controller.window.isVisible })
    rig.panel.endDialog()
    #expect(await eventually { controller.window.isVisible })
    #expect(controller.window.takesKeyboardAgain)
  }

  @Test("with the previous app gone, or none known, NEO hides so that macOS chooses")
  func keyboardFallback() async {
    for isKnown in [true, false] {
      let desktop = Desktop()
      let keyboard = desktop.keyboard
      if !isKnown { desktop.front = nil }
      keyboard.notificationClicked()
      desktop.activateNEO()
      desktop.gone = ["Editor"]
      keyboard.giveBack()
      #expect(desktop.calls == ["hide"], "\(isKnown)")
    }
  }

  @Test("a second click while NEO is in front still goes back to the first app")
  func keyboardSecondClick() async {
    let desktop = Desktop()
    let keyboard = desktop.keyboard
    keyboard.notificationClicked()
    desktop.activateNEO()
    // The click on the banner is a click outside the panel.
    keyboard.clickedOutside()
    let check = keyboard.clickCheck
    keyboard.notificationClicked()
    desktop.isClickOver = true
    await check?.value
    #expect(desktop.calls.isEmpty)
    keyboard.giveBack()
    #expect(desktop.calls == ["activate Editor"])
  }
}

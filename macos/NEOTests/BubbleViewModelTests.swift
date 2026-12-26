import Foundation
import NEOCore
import Testing

@testable import NEO

/// Spec 006 FR-008, FR-009 and research P6: when the bubble shows, and its one line of text.
@MainActor
struct BubbleViewModelTests {
  /// A sleeper that waits until the test fires it or its task is cancelled.
  private actor ManualSleeper {
    private(set) var requested: [Duration] = []
    private var waiter: CheckedContinuation<Void, Never>?

    func sleep(_ duration: Duration) async throws {
      requested.append(duration)
      await withCheckedContinuation { waiter = $0 }
      try Task.checkCancellation()
    }

    var isWaiting: Bool { waiter != nil }

    func fire() {
      waiter?.resume()
      waiter = nil
    }
  }

  @MainActor private final class PanelFlag {
    var isOpen = false
  }

  @MainActor private struct Rig {
    let service = FakeObservationService()
    let screens = FakeScreens([FakeScreens.fourteenInch])
    let sleeper = ManualSleeper()
    let panel = PanelFlag()
    let neo: NEOViewModel
    let bubble: BubbleViewModel

    init(bundle: Bundle = TestBundles.english) {
      neo = NEOViewModel(
        service: service, screens: screens, events: nil, text: StatusText(bundle: bundle))
      neo.refreshPlacement()
      bubble = BubbleViewModel(
        neo: neo, isPanelOpen: { [panel] in panel.isOpen },
        sleep: { [sleeper] in try await sleeper.sleep($0) })
    }

    /// The pointer enters and rests until the delay ends.
    func rest() async {
      bubble.pointerEntered()
      #expect(await eventually { await sleeper.isWaiting })
      await sleeper.fire()
      #expect(await eventually { bubble.isResting })
    }
  }

  @Test("it shows once the pointer has rested for 200 ms, and goes when the pointer leaves")
  func restAndLeave() async {
    let rig = Rig()
    #expect(!rig.bubble.isVisible)
    rig.bubble.pointerEntered()
    #expect(await eventually { await rig.sleeper.isWaiting })
    #expect(await rig.sleeper.requested == [.milliseconds(200)])
    #expect(!rig.bubble.isVisible)
    await rig.sleeper.fire()
    #expect(await eventually { rig.bubble.isVisible })
    rig.bubble.pointerLeft()
    #expect(!rig.bubble.isVisible)
  }

  @Test("a pointer that leaves earlier never shows it")
  func leavesEarly() async {
    let rig = Rig()
    rig.bubble.pointerEntered()
    #expect(await eventually { await rig.sleeper.isWaiting })
    rig.bubble.pointerLeft()
    await rig.sleeper.fire()
    try? await Task.sleep(for: .milliseconds(50))
    #expect(!rig.bubble.isVisible)
  }

  @Test("a click on NEO hides it until the pointer enters again")
  func press() async {
    let rig = Rig()
    await rig.rest()
    #expect(rig.bubble.isVisible)
    rig.bubble.pointerPressed()
    #expect(!rig.bubble.isVisible)
    rig.bubble.pointerLeft()
    await rig.rest()
    #expect(rig.bubble.isVisible)
  }

  @Test("it is hidden while the panel is open")
  func panelOpen() async {
    let rig = Rig()
    rig.panel.isOpen = true
    await rig.rest()
    #expect(!rig.bubble.isVisible)
  }

  @Test("it is hidden when NEO has no placement, and when NEO moved away from the pointer")
  func placement() async {
    let rig = Rig()
    await rig.rest()
    // The same place again changes nothing.
    rig.neo.refreshPlacement()
    #expect(rig.bubble.isVisible)
    rig.screens.current = []
    rig.neo.refreshPlacement()
    #expect(!rig.bubble.isVisible)
    var moved = FakeScreens.fourteenInch
    moved.frame.x += 500
    rig.screens.current = [moved]
    rig.neo.refreshPlacement()
    #expect(!rig.bubble.isVisible)
  }

  @Test("the text is the status text and follows each status, in English and Spanish")
  func text() {
    for (bundle, expected) in [
      (TestBundles.english, "004-login is waiting for your review (and 1 more)"),
      (TestBundles.spanish, "004-login espera tu revisión (y 1 más)"),
    ] {
      let rig = Rig(bundle: bundle)
      rig.service.publish(
        NEOStatus(
          state: .awaitingReview, featureID: "004-login", workflowState: "implemented", others: 1))
      #expect(rig.bubble.text == expected)
      #expect(rig.neo.accessibilityValue == expected)
    }
  }

  @Test("hostile text is one plain line, and a very long one keeps its beginning and its end")
  func hostile() {
    let rig = Rig()
    let id = "**b** [x](https://e.invalid)\n\u{202E}<b>\u{07}" + String(repeating: "x", count: 5000)
    rig.service.publish(
      NEOStatus(state: .awaitingReview, featureID: id, workflowState: "implemented"))
    let text = rig.bubble.text
    #expect(text.count == 200)
    #expect(text.hasPrefix("**b** [x](https://e.invalid) <b>"))
    #expect(text.hasSuffix("is waiting for your review"))
    #expect(!text.contains { $0.isNewline })
    #expect(!text.unicodeScalars.contains("\u{202E}"))
    #expect(!text.unicodeScalars.contains("\u{07}"))
  }
}

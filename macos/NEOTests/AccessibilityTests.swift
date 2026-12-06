import AppKit
import NEOCore
import Testing

@testable import NEO

/// FR-019, research R6: NEO is one accessibility element, role button, label "NEO", value = the full
/// status text; pressing it opens the menu.
@MainActor
struct AccessibilityTests {
  private func makeView(bundle: Bundle) -> NEOHostingView {
    let view = NEOHostingView(rootView: NEOFaceView(model: NotchViewModel()))
    view.statusText = StatusText(bundle: bundle)
    return view
  }

  @Test("one element, role button, label NEO in both languages")
  func element() {
    for bundle in [TestBundles.english, TestBundles.spanish] {
      let view = makeView(bundle: bundle)
      view.show(.initial)
      #expect(view.isAccessibilityElement())
      #expect(view.accessibilityRole() == .button)
      #expect(view.accessibilityLabel() == "NEO")
    }
  }

  @Test("the value is the full, untruncated status text and follows a new status")
  func value() {
    let view = makeView(bundle: TestBundles.spanish)
    view.show(.initial)
    #expect(view.accessibilityValue() as? String == "Elige un proyecto y una feature")
    let id = String(repeating: "z", count: 80)
    view.show(NEOStatus(state: .awaitingReview, featureID: id, workflowState: "implemented"))
    #expect(view.accessibilityValue() as? String == "\(id) espera tu revisión")
  }

  @Test("the view supports the press action, which opens the menu")
  func press() {
    let view = makeView(bundle: TestBundles.english)
    var pressed = 0
    view.onPress = { pressed += 1 }
    #expect(view.isAccessibilitySelectorAllowed(#selector(NSView.accessibilityPerformPress)))
    #expect(view.accessibilityPerformPress())
    #expect(pressed == 1)
  }
}

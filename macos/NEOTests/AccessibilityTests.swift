import AppKit
import NEOCore
import Testing

@testable import NEO

/// FR-019, research R6: NEO is one accessibility element, role button, label "NEO", value = the full
/// status text; pressing it opens the menu. Spec 003: label and value come from `NEOViewModel`.
@MainActor
struct AccessibilityTests {
  private func makeView(
    bundle: Bundle, service: FakeObservationService = FakeObservationService()
  ) -> NEOHostingView {
    let viewModel = NEOViewModel(
      service: service, screens: FakeScreens(), events: nil, text: StatusText(bundle: bundle))
    return NEOHostingView(rootView: NEOFaceView(model: viewModel))
  }

  @Test("one element, role button, label NEO in both languages")
  func element() {
    for bundle in [TestBundles.english, TestBundles.spanish] {
      let view = makeView(bundle: bundle)
      #expect(view.isAccessibilityElement())
      #expect(view.accessibilityRole() == .button)
      #expect(view.accessibilityLabel() == "NEO")
    }
  }

  @Test("the value is the full, untruncated status text and follows a new status")
  func value() {
    let service = FakeObservationService()
    let view = makeView(bundle: TestBundles.spanish, service: service)
    #expect(view.accessibilityValue() as? String == "Elige un proyecto y una feature")
    let id = String(repeating: "z", count: 80)
    service.publish(NEOStatus(state: .awaitingReview, featureID: id, workflowState: "implemented"))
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

  @Test("valueChanged is posted for every published snapshot, an identical one included")
  func valueChangedPosts() async {
    let service = FakeObservationService()
    let view = makeView(bundle: TestBundles.english, service: service)
    var posts = 0
    view.postValueChanged = { _ in posts += 1 }
    let status = NEOStatus(state: .awaitingReview, featureID: "f", workflowState: "implemented")
    service.publish(status)
    #expect(await eventually { posts == 1 })
    service.publish(status)
    #expect(await eventually { posts == 2 })
    // Two publishes in one main-actor turn are still two posts (research M14).
    service.publish(status)
    service.publish(status)
    #expect(await eventually { posts == 4 })
    // A mode change is not a published status.
    service.snapshot.mode = .live
    try? await Task.sleep(for: .milliseconds(50))
    #expect(posts == 4)
  }
}

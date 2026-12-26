import AppKit
import NEOCore
import Testing

@testable import NEO

/// FR-019, research R6: NEO is one accessibility element, role button, label "NEO", value = the full
/// status text; pressing it opens the panel (spec 006). Spec 003: label and value come from `NEOViewModel`.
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
    #expect(view.accessibilityValue() as? String == "Elige un proyecto")
    let id = String(repeating: "z", count: 80)
    service.publish(NEOStatus(state: .awaitingReview, featureID: id, workflowState: "implemented"))
    #expect(view.accessibilityValue() as? String == "\(id) espera tu revisión")
  }

  @Test("the press action opens and closes the panel; the menu has its own action (spec 006)")
  func press() {
    let rig = PanelRig()
    let view = NEOHostingView(rootView: NEOFaceView(model: rig.neo))
    #expect(!view.accessibilityPerformPress())
    view.panelViewModel = rig.panel
    #expect(view.isAccessibilitySelectorAllowed(#selector(NSView.accessibilityPerformPress)))
    #expect(view.isAccessibilitySelectorAllowed(#selector(NSView.accessibilityPerformShowMenu)))
    #expect(view.accessibilityPerformPress())
    #expect(rig.panel.isOpen)
    #expect(view.accessibilityPerformPress())
    #expect(!rig.panel.isOpen)
    // Without a menu there is nothing to show.
    #expect(!view.accessibilityPerformShowMenu())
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

  @Test("VoiceOver reads Sugerente with its activity, in English and Spanish (spec 004)")
  func suggestingValue() {
    let status = NEOStatus(
      state: .suggesting, featureID: "f", workflowState: "planned",
      detail: .suggesting(activity: "tasks"))
    for (bundle, expected) in [
      (TestBundles.english, "f — next step: tasks"),
      (TestBundles.spanish, "f — siguiente paso: tasks"),
    ] {
      let service = FakeObservationService()
      let view = makeView(bundle: bundle, service: service)
      service.publish(status)
      #expect(view.accessibilityValue() as? String == expected)
      #expect(view.accessibilityLabel() == "NEO")
    }
  }

  @Test("VoiceOver reads Indispuesta with the check, and a project ai-dev cannot read (spec 006)")
  func unwellValue() {
    let unwell = NEOStatus(state: .unwell, detail: .unwell(checkName: "Git"))
    let cases: [(Bundle, NEOStatus, String)] = [
      (TestBundles.english, unwell, "Environment check failing: Git"),
      (TestBundles.spanish, unwell, "Falla una comprobación del entorno: Git"),
      (
        TestBundles.english,
        NEOStatus(state: .unknown, reason: .projectUnreadable(detail: "why")),
        "ai-dev cannot read the project: why"
      ),
      (
        TestBundles.spanish,
        NEOStatus(state: .unknown, reason: .projectUnreadable(detail: nil)),
        "ai-dev no puede leer el proyecto"
      ),
    ]
    for (bundle, status, expected) in cases {
      let service = FakeObservationService()
      let view = makeView(bundle: bundle, service: service)
      service.publish(status)
      #expect(view.accessibilityValue() as? String == expected)
    }
  }

  @Test("VoiceOver reads Celebración, in English and Spanish (spec 004)")
  func celebratingValue() {
    let status = NEOStatus(state: .celebrating, featureID: "f", workflowState: "approved")
    for (bundle, expected) in [
      (TestBundles.english, "f — approved by a person"),
      (TestBundles.spanish, "f — aprobada por una persona"),
    ] {
      let service = FakeObservationService()
      let view = makeView(bundle: bundle, service: service)
      service.publish(status)
      #expect(view.accessibilityValue() as? String == expected)
    }
  }
}

import Foundation
import NEOCore
import Testing

@testable import NEO

/// Spec 003 US2 (ANP-40), FR-006 to FR-009, research M2, M3, M14 and M15: what NEO shows comes from
/// one ViewModel, derived from the observation service's snapshot.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NEOViewModelTests {
  private func makeViewModel(
    service: FakeObservationService = FakeObservationService(),
    screens: FakeScreens = FakeScreens(), events: FakeSystemEvents? = nil,
    bundle: Bundle = TestBundles.english, relayoutDelay: Duration = .milliseconds(50)
  ) -> NEOViewModel {
    NEOViewModel(
      service: service, screens: screens, events: events, text: StatusText(bundle: bundle),
      relayoutDelay: relayoutDelay)
  }

  /// The statuses NEO can show: both known states and every unknown reason of `StatusTextTests`.
  private static let statuses: [NEOStatus] =
    [
      .initial,
      NEOStatus(state: .awaitingReview, featureID: "004-login", workflowState: "implemented"),
      NEOStatus(state: .idle, featureID: "004-login", workflowState: "draft"),
      NEOStatus(
        state: .suggesting, featureID: "004-login", workflowState: "planned",
        detail: .suggesting(activity: "tasks")),
      NEOStatus(
        state: .unwell, featureID: "004-login", workflowState: "approved",
        detail: .unwell(checkName: "Git")),
      NEOStatus(state: .celebrating, featureID: "004-login", workflowState: "approved"),
      NEOStatus(
        state: .awaitingReview, featureID: String(repeating: "z", count: 80),
        workflowState: "implemented"),
    ]
    + [
      UnknownReason.nothingChosen, .projectFolderMissing, .aiDevNotFound,
      .manualAIDevUnusable(path: "/opt/tools/ai-dev"), .aiDevTooOld(found: "v0.3.0"),
      .aiDevVersionUnreadable, .featureUnknown(id: "004-login"), .stateInvalid(id: "004-login"),
      .aiDevFailed(exitCode: 2), .aiDevFailed(exitCode: -1), .unreadableOutput, .timedOut,
      .nextStepUnreadable, .environmentUnreadable,
    ].map { NEOStatus(state: .unknown, featureID: "004-login", reason: $0) }

  private static let modes: [UpdateMode] = [
    .off, .starting, .live, .restarting(attempt: 2), .unavailable(detail: "d", remedy: "r"),
    .unsupported, .notRetried(.projectGone), .notRetried(.rejected),
  ]

  @Test("face, label and full value for every status, in English and Spanish")
  func presentation() {
    for bundle in [TestBundles.english, TestBundles.spanish] {
      let service = FakeObservationService()
      let viewModel = makeViewModel(service: service, bundle: bundle)
      let text = StatusText(bundle: bundle)
      for status in Self.statuses {
        service.publish(status)
        #expect(viewModel.faceState == status.state)
        #expect(viewModel.accessibilityLabel == "NEO")
        // Never cut: the 80-character id appears whole.
        #expect(viewModel.accessibilityValue == text.full(status))
      }
    }
  }

  @Test("mode and ai-dev in use come from the snapshot")
  func modeAndInUse() {
    let service = FakeObservationService()
    let viewModel = makeViewModel(service: service)
    #expect(viewModel.mode == .off)
    #expect(viewModel.inUse == nil)
    for mode in Self.modes {
      service.snapshot.mode = mode
      #expect(viewModel.mode == mode)
    }
    let inUse = AIDevInUse(path: "/bin/ai-dev", version: "v0.5.2", source: .automatic, usable: true)
    service.snapshot.inUse = inUse
    #expect(viewModel.inUse == inUse)
  }

  @Test("statusRevision grows on every published status, an identical one included")
  func statusRevision() {
    let service = FakeObservationService()
    let viewModel = makeViewModel(service: service)
    #expect(viewModel.statusRevision == 0)
    service.publish(.initial)
    service.publish(.initial)
    #expect(viewModel.statusRevision == 2)
    service.snapshot.mode = .live
    #expect(viewModel.statusRevision == 2)
  }

  @Test("refreshPlacement places NEO on a notch screen and gives nil with no screen")
  func refreshPlacement() {
    let screens = FakeScreens([FakeScreens.fourteenInch])
    let viewModel = makeViewModel(screens: screens)
    #expect(viewModel.placement == nil)
    viewModel.refreshPlacement()
    #expect(viewModel.placement == NotchLayout.placement(for: [FakeScreens.fourteenInch]))
    #expect(viewModel.placement != nil)
    #expect(viewModel.placementRevision == 1)
    // An equal placement still counts as a relayout (research M15).
    viewModel.refreshPlacement()
    #expect(viewModel.placementRevision == 2)
    screens.current = []
    viewModel.refreshPlacement()
    #expect(viewModel.placement == nil)
    #expect(viewModel.placementRevision == 3)
  }

  @Test("three screen changes within the delay give one read of the screens, after the delay")
  func coalescedRelayout() async {
    let screens = FakeScreens([FakeScreens.fourteenInch])
    let viewModel = makeViewModel(screens: screens, relayoutDelay: .milliseconds(100))
    viewModel.screensChanged()
    viewModel.screensChanged()
    viewModel.screensChanged()
    #expect(screens.reads == 0)
    #expect(await eventually { screens.reads == 1 })
    try? await Task.sleep(for: .milliseconds(250))
    #expect(screens.reads == 1)
    #expect(viewModel.placement != nil)
  }

  @Test("wake and screen-change events each lead to a relayout")
  func systemEvents() async {
    let screens = FakeScreens([FakeScreens.fourteenInch])
    let events = FakeSystemEvents()
    let viewModel = makeViewModel(screens: screens, events: events)
    viewModel.start()
    // Placed at once at start, as v0.1.0 placed NEO when it showed the initial status.
    #expect(screens.reads == 1)
    #expect(viewModel.placement != nil)
    #expect(events.streamCount == 1)
    events.send(.wake)
    #expect(await eventually { screens.reads == 2 })
    events.send(.screensChanged)
    #expect(await eventually { screens.reads == 3 })
    viewModel.stop()
  }

  @Test("a snapshot that arrives while there is no placement reads the screens again")
  func snapshotRetriesPlacement() async {
    let service = FakeObservationService()
    let screens = FakeScreens()
    let viewModel = makeViewModel(service: service, screens: screens)
    viewModel.start()
    #expect(screens.reads == 1)
    #expect(viewModel.placement == nil)
    screens.current = [FakeScreens.fourteenInch]
    service.publish(.initial)
    #expect(await eventually { screens.reads == 2 })
    #expect(viewModel.placement != nil)
    // Once placed, a snapshot does not read the screens (spec 001 research R4).
    service.publish(.initial)
    try? await Task.sleep(for: .milliseconds(100))
    #expect(screens.reads == 2)
    viewModel.stop()
  }
}

import Foundation
import NEOCore
import Testing

@testable import NEO

/// A `NotificationsViewModel` on fakes, watching the project /p.
@MainActor
struct NotificationsRig {
  let service: FakeObservationService
  let center: FakeNotificationCenter
  let preferences: FakeNotificationPreferences
  let panel = FakePanel()
  let clock = FakeClock()
  let notifications: NotificationsViewModel

  init(
    enabled: Bool = true, project: String? = "/p", center: FakeNotificationCenter? = nil,
    silencedUntil: Date? = nil
  ) {
    service = FakeObservationService(
      target: ObservationTarget(projectPath: project, featureID: "chosen"))
    self.center = center ?? FakeNotificationCenter()
    preferences = FakeNotificationPreferences(enabled: enabled, silencedUntil: silencedUntil)
    notifications = NotificationsViewModel(
      service: service, preferences: preferences, center: self.center,
      panel: panel, text: StatusText(bundle: TestBundles.english), now: { [clock] in clock.now })
  }

  /// Lets every task of the main actor that is ready run.
  func settle() async {
    for _ in 0..<50 { await Task.yield() }
  }

  /// A reading with the features in these states.
  func read(_ features: (String, WorkflowState)...) async {
    service.publish(project: PanelSample.project(features))
    await settle()
  }

  func readFeatures(_ features: [ProjectFeature]) async {
    service.publish(project: PanelSample.project(features))
    await settle()
  }

  func fail() async {
    service.publish(NEOStatus(state: .unknown, reason: .timedOut), project: nil)
    await settle()
  }

  /// As the refresher does: the new target, and nothing observed yet.
  func choose(project: String?) async {
    var next = service.snapshot
    next.target = ObservationTarget(projectPath: project, featureID: nil)
    next.project = nil
    next.isObserved = false
    service.snapshot = next
    await settle()
  }

  var sent: [NotificationSubject] { center.sent.map(\.subject) }
  var shown: [NotificationSubject] { center.shown.map(\.subject) }
}

/// Spec 007 US1: one notification for each new wait, and none for anything else.
@MainActor
struct NotificationsViewModelTests {
  private func reviews(_ features: String..., in project: String = "/p") -> NotificationSubject {
    .reviews(project: project, features: features)
  }

  // MARK: What is sent

  @Test("a new wait is notified once, whatever number of readings (FR-001, FR-003)")
  func newWait() async {
    let rig = NotificationsRig()
    await rig.read(("a", .tasked))
    #expect(rig.sent.isEmpty)
    await rig.read(("a", .implemented))
    await rig.read(("a", .implemented))
    #expect(rig.sent == [reviews("a")])
    #expect(rig.center.sent.first?.title == "Waiting for your review")
    #expect(rig.center.sent.first?.body == "a")
  }

  @Test("the first reading never notifies, not even after failures (FR-002)")
  func firstReading() async {
    let rig = NotificationsRig()
    await rig.fail()
    await rig.read(("a", .implemented))
    #expect(rig.sent.isEmpty)
  }

  @Test("a failed reading notifies nothing, and hides no change")
  func failure() async {
    let rig = NotificationsRig()
    await rig.read(("a", .tasked), ("b", .implemented))
    await rig.fail()
    #expect(rig.sent.isEmpty)
    await rig.read(("a", .implemented), ("b", .implemented))
    #expect(rig.sent == [reviews("a")])
  }

  @Test("several in one reading share a notification (FR-004)")
  func several() async {
    let rig = NotificationsRig()
    await rig.read(("a", .tasked), ("b", .implemented))
    await rig.read(("a", .implemented), ("b", .implemented), ("c", .implemented))
    #expect(rig.sent == [reviews("a", "c")])
    #expect(rig.center.sent.first?.body == "a and 1 more")
  }

  @Test("no other state is notified (FR-006)", arguments: WorkflowState.allCases)
  func otherStates(_ state: WorkflowState) async {
    guard state != .implemented else { return }
    let rig = NotificationsRig()
    await rig.read(("a", .draft))
    await rig.read(("a", state), ("b", state))
    #expect(rig.sent.isEmpty)
  }

  @Test("another project starts again from its first reading, and so does coming back (FR-002)")
  func anotherProject() async {
    let rig = NotificationsRig()
    await rig.read(("a", .tasked))
    await rig.choose(project: "/q")
    await rig.read(("a", .implemented))
    #expect(rig.sent.isEmpty)
    await rig.choose(project: "/p")
    await rig.read(("a", .implemented))
    #expect(rig.sent.isEmpty)
    await rig.read(("a", .implemented), ("b", .implemented))
    #expect(rig.sent == [reviews("b")])
  }

  @Test("off, nothing is sent; what waits is still followed")
  func off() async {
    let rig = NotificationsRig(enabled: false)
    await rig.read(("a", .tasked))
    await rig.read(("a", .implemented))
    #expect(rig.sent.isEmpty)
    #expect(!rig.center.calls.contains("permission") && !rig.center.calls.contains("request"))
  }

  @Test("sending only sends: no request reaches the observation service (FR-013)")
  func onlySends() async {
    let rig = NotificationsRig()
    await rig.read(("a", .tasked))
    let before = rig.service.snapshot
    await rig.read(("a", .implemented))
    #expect(rig.sent.count == 1)
    #expect(rig.service.calls.isEmpty)
    #expect(rig.service.snapshot.target == before.target)
    // Nothing is waiting to be sent, so there is nothing to remove or ask.
    #expect(rig.center.calls == ["permission", "send"])
  }

  // MARK: What is removed (FR-007)

  @Test("a notification goes when none of its features waits")
  func removal() async {
    let rig = NotificationsRig()
    await rig.read()
    await rig.read(("a", .implemented), ("b", .implemented))
    await rig.read(("a", .approved), ("b", .implemented))
    #expect(rig.shown == [reviews("a", "b")])
    await rig.read(("a", .approved), ("b", .approved), ("c", .implemented))
    #expect(rig.shown == [reviews("c")])
  }

  @Test("a feature that cannot be read keeps its notification")
  func unreadable() async {
    let rig = NotificationsRig()
    await rig.read()
    await rig.read(("a", .implemented))
    await rig.readFeatures([
      ProjectFeature(
        id: "a", state: .stateInvalid, next: NextStepReport(featureID: "a", outcome: .stateInvalid))
    ])
    #expect(rig.shown == [reviews("a")])
  }

  @Test(
    "choosing another project, or none, removes everything of the previous one",
    arguments: ["/q", nil])
  func projectChange(_ other: String?) async {
    let rig = NotificationsRig()
    await rig.read()
    await rig.read(("a", .implemented))
    rig.center.shown.append(.init(id: "run", subject: .agentRunFailed(project: "/p")))
    await rig.choose(project: other)
    #expect(rig.shown.isEmpty)
  }

  @Test("after a restart, only what still waits stays")
  func restart() async {
    let center = FakeNotificationCenter()
    let kept: [NotificationSubject] = [reviews("a", "gone"), .agentRunFailed(project: "/p")]
    center.shown = (kept + [reviews("b"), reviews("a", in: "/q")]).enumerated().map {
      .init(id: "\($0.offset)", subject: $0.element)
    }
    let rig = NotificationsRig(center: center)
    await rig.settle()
    // Before the first reading, only the other project's is known to be old.
    #expect(rig.shown == kept + [reviews("b")])
    await rig.fail()
    #expect(rig.shown == kept + [reviews("b")])
    await rig.read(("a", .implemented), ("b", .approved))
    #expect(rig.shown == kept)
    #expect(rig.sent.isEmpty)
  }

  @Test("ids are told apart by their bytes")
  func bytes() async {
    let rig = NotificationsRig()
    let (composed, decomposed) = ("caf\u{E9}", "cafe\u{301}")
    await rig.read((decomposed, .implemented), (composed, .tasked))
    await rig.read((decomposed, .implemented), (composed, .implemented))
    #expect(rig.sent.count == 1)
    await rig.read((decomposed, .implemented), (composed, .approved))
    #expect(rig.shown.isEmpty)
  }

  // MARK: Order

  @Test("a removal waits for the sending it follows, however late macOS answers")
  func order() async {
    let rig = NotificationsRig()
    await rig.read()
    rig.center.hold()
    await rig.read(("a", .implemented))
    await rig.read(("a", .approved))
    #expect(rig.center.calls == ["permission", "send"])
    rig.center.release()
    await rig.settle()
    #expect(rig.sent == [reviews("a")])
    #expect(rig.shown.isEmpty)
  }

  // MARK: Agent runs (FR-005; nothing in the app calls this before ANP-24)

  @Test("a failed run is notified once, and one that ends well is not")
  func agentRun() async {
    let rig = NotificationsRig()
    let now = ContinuousClock.now
    for status: AgentRunStatus in [
      .none, .running, .ended(outcome: .succeeded, at: now), .running,
      .ended(outcome: .failed, at: now + .seconds(1)),
      .ended(outcome: .failed, at: now + .seconds(1)),
    ] {
      rig.notifications.agentRunChanged(status)
    }
    await rig.settle()
    #expect(rig.sent == [.agentRunFailed(project: "/p")])
    #expect(rig.center.sent.first?.title == "The agent run failed")
    // It is not about a review: readings do not remove it.
    await rig.read(("a", .implemented))
    #expect(rig.shown == [.agentRunFailed(project: "/p")])
  }

  @Test("off, a failed run is not notified")
  func agentRunOff() async {
    let rig = NotificationsRig(enabled: false)
    rig.notifications.agentRunChanged(.ended(outcome: .failed, at: .now))
    await rig.settle()
    #expect(rig.sent.isEmpty)
  }

  // MARK: Turning on and off (US2)

  @Test("only turning them on asks macOS, once (FR-015)")
  func asks() async {
    let rig = NotificationsRig(enabled: false)
    rig.center.current = .notAsked
    await rig.read(("a", .tasked))
    await rig.read(("a", .implemented))
    rig.notifications.menuWillOpen()
    await rig.settle()
    #expect(rig.notifications.situation == .off)
    #expect(rig.center.calls.isEmpty)
    rig.notifications.turnOn()
    #expect(rig.notifications.situation == .asking)
    #expect(rig.preferences.areNotificationsEnabled)
    await rig.settle()
    #expect(rig.notifications.situation == .on)
    // What waited already is not new (FR-002).
    #expect(rig.sent.isEmpty)
    rig.notifications.turnOff()
    #expect(rig.notifications.situation == .off)
    #expect(!rig.preferences.areNotificationsEnabled)
    rig.notifications.turnOn()
    await rig.settle()
    #expect(rig.notifications.situation == .on)
    #expect(rig.center.calls.filter { $0 == "request" }.count == 1)
    await rig.read(("a", .implemented), ("b", .implemented))
    #expect(rig.sent == [reviews("b")])
  }

  @Test(
    "denied, or refused with an error, is blocked; allowed later, it works without another step")
  func blocked() async {
    let rig = NotificationsRig(enabled: false)
    rig.center.current = .notAsked
    rig.center.answer = .denied
    rig.notifications.turnOn()
    await rig.settle()
    #expect(rig.notifications.situation == .blocked)
    rig.center.current = .allowed
    rig.notifications.menuWillOpen()
    await rig.settle()
    #expect(rig.notifications.situation == .on)
    // Withdrawn in System Settings.
    rig.center.current = .denied
    rig.notifications.menuWillOpen()
    await rig.settle()
    #expect(rig.notifications.situation == .blocked)
    // After an error macOS still says that it never asked: NEO is not waiting for anything.
    rig.center.current = .notAsked
    rig.notifications.menuWillOpen()
    await rig.settle()
    #expect(rig.notifications.situation == .blocked)
    #expect(rig.center.calls.filter { $0 == "request" }.count == 1)
  }

  @Test("the choice survives a restart, and the permission is read at launch without asking")
  func launch() async {
    for (permission, situation) in [
      (NotificationPermission.allowed, NotificationsViewModel.Situation.on),
      (.denied, .blocked), (.notAsked, .blocked),
    ] {
      let center = FakeNotificationCenter()
      center.current = permission
      let rig = NotificationsRig(center: center)
      await rig.settle()
      #expect(rig.notifications.situation == situation)
      #expect(center.calls == ["permission"])
    }
  }

  @Test("turned off while macOS asks: off, and what started meanwhile is not sent")
  func offWhileAsking() async {
    let rig = NotificationsRig(enabled: false)
    rig.center.current = .notAsked
    await rig.read()
    rig.center.hold()
    rig.notifications.turnOn()
    await rig.settle()
    await rig.read(("a", .implemented))
    rig.notifications.turnOff()
    #expect(rig.notifications.situation == .off)
    rig.center.release()
    await rig.settle()
    #expect(rig.notifications.situation == .off)
    #expect(rig.sent.isEmpty)
    #expect(!rig.center.calls.contains("request"))
  }

  @Test("a wait that starts while macOS asks is notified once the user allows it")
  func waitWhileAsking() async {
    let rig = NotificationsRig(enabled: false)
    rig.center.current = .notAsked
    await rig.read()
    rig.center.hold()
    rig.notifications.turnOn()
    await rig.read(("a", .implemented))
    #expect(rig.notifications.situation == .asking)
    rig.center.release()
    await rig.settle()
    #expect(rig.sent == [reviews("a")])
  }

  // MARK: Clicks (US3, FR-010; data-model.md, *Click*)

  /// macOS delivers the click through the port.
  @discardableResult
  private func click(_ rig: NotificationsRig, _ subject: NotificationSubject?) -> Bool {
    rig.center.onClick?(subject) ?? false
  }

  @Test("one feature that exists becomes the chosen one, and the panel opens on Now")
  func clickOne() async {
    let rig = NotificationsRig()
    await rig.read(("a", .implemented), ("b", .approved))
    #expect(click(rig, reviews("a")))
    #expect(rig.panel.calls == ["show now"])
    #expect(rig.service.calls == ["updateTarget /p|a"])
    // Also when it does not wait any more.
    #expect(click(rig, reviews("b")))
    #expect(rig.service.calls.last == "updateTarget /p|b")
  }

  @Test("several open Features, and the chosen feature stays")
  func clickSeveral() async {
    let rig = NotificationsRig()
    await rig.read(("a", .implemented), ("b", .implemented))
    #expect(click(rig, reviews("a", "b")))
    #expect(rig.panel.calls == ["show features"])
    #expect(rig.service.calls.isEmpty)
  }

  @Test("anything else opens Now, and the chosen feature stays")
  func clickOther() async {
    let rig = NotificationsRig()
    await rig.read(("a", .implemented))
    let others: [NotificationSubject?] = [
      reviews("gone"), reviews("a", in: "/q"), reviews("a", "b", in: "/q"),
      .agentRunFailed(project: "/p"), nil,
    ]
    for subject in others { #expect(click(rig, subject)) }
    #expect(rig.panel.calls == others.map { _ in "show now" })
    // The last reading failed: nobody knows whether the feature exists.
    await rig.fail()
    #expect(click(rig, reviews("a")))
    await rig.read(("a", .implemented))
    #expect(rig.service.calls.isEmpty)
  }

  @Test("the id of the project's feature is chosen, told apart by its bytes")
  func clickBytes() async {
    let rig = NotificationsRig()
    await rig.read(("cafe\u{301}", .implemented))
    click(rig, reviews("caf\u{E9}"))
    #expect(rig.service.calls.isEmpty)
    click(rig, reviews("cafe\u{301}"))
    #expect(
      rig.service.calls.first.map { Array($0.utf8) } == Array("updateTarget /p|cafe\u{301}".utf8))
  }

  @Test("when the panel cannot open, nothing changes")
  func clickIgnored() async {
    let rig = NotificationsRig()
    rig.panel.canShow = false
    #expect(!click(rig, reviews("a")))
    await rig.read(("a", .implemented))
    #expect(!click(rig, reviews("a")))
    // A dialog is open: it still opens nothing, but the end of the dialog gives the keyboard back.
    rig.panel.isDialogOpen = true
    #expect(click(rig, reviews("a")))
    #expect(!rig.panel.isOpen)
    #expect(rig.service.calls.isEmpty)
  }

  @Test(
    "before the first reading the panel opens at once, and the feature is chosen when it arrives")
  func clickAtLaunch() async {
    let rig = NotificationsRig()
    #expect(click(rig, reviews("a")))
    #expect(rig.panel.calls == ["show now"])
    #expect(rig.service.calls.isEmpty)
    await rig.read(("a", .implemented))
    await rig.read(("a", .implemented))
    #expect(rig.service.calls == ["updateTarget /p|a"])
    #expect(rig.panel.calls == ["show now"])
  }

  @Test("a click before the first reading is dropped if anything else happened meanwhile")
  func clickAtLaunchDropped() async {
    let happenings: [(String, @MainActor (NotificationsRig) async -> Void)] = [
      ("closed", { $0.panel.close() }),
      (
        "closed and opened again",
        {
          $0.panel.close()
          _ = $0.panel.show(.now)
        }
      ),
      ("the reading failed", { await $0.fail() }),
      ("another click", { _ = $0.center.onClick?(nil) }),
      (
        "another feature chosen",
        {
          $0.service.snapshot.target = ObservationTarget(projectPath: "/p", featureID: "other")
        }
      ),
      ("the feature is gone", { await $0.read(("b", .implemented)) }),
    ]
    for (name, happening) in happenings {
      let rig = NotificationsRig()
      click(rig, reviews("a"))
      await happening(rig)
      await rig.read(("a", .implemented))
      #expect(rig.service.calls.isEmpty, "\(name)")
    }
  }

  @Test("the last of two clicks before the first reading counts")
  func lastClick() async {
    let rig = NotificationsRig()
    click(rig, reviews("a"))
    click(rig, reviews("b"))
    await rig.read(("a", .implemented), ("b", .implemented))
    #expect(rig.service.calls == ["updateTarget /p|b"])
  }

  // MARK: Silence (US4)

  @Test("for one hour nothing is sent, nor afterwards; then new waits are (FR-017, FR-018)")
  func silence() async {
    let rig = NotificationsRig()
    await rig.read()
    rig.notifications.silenceForOneHour()
    let end = rig.clock.now + 3600
    #expect(rig.notifications.situation == .silenced(until: end))
    await rig.read(("a", .implemented))
    rig.notifications.agentRunChanged(.ended(outcome: .failed, at: .now))
    rig.clock.now = end - 1
    await rig.read(("a", .implemented), ("b", .implemented))
    #expect(rig.sent.isEmpty)
    rig.clock.now = end
    #expect(rig.notifications.situation == .on)
    await rig.read(("a", .implemented), ("b", .implemented))
    #expect(rig.sent.isEmpty)
    await rig.read(("a", .implemented), ("b", .implemented), ("c", .implemented))
    #expect(rig.sent == [reviews("c")])
  }

  @Test("resuming ends it, and what started meanwhile is not sent")
  func resume() async {
    let rig = NotificationsRig()
    await rig.read()
    rig.notifications.silenceForOneHour()
    await rig.read(("a", .implemented))
    rig.notifications.resume()
    #expect(rig.notifications.situation == .on)
    #expect(rig.preferences.notificationsSilencedUntil == nil)
    await rig.read(("a", .implemented), ("b", .implemented))
    #expect(rig.sent == [reviews("b")])
  }

  @Test("silenced, what stops waiting is still removed (FR-007)")
  func silencedRemoval() async {
    let rig = NotificationsRig()
    await rig.read()
    await rig.read(("a", .implemented))
    rig.notifications.silenceForOneHour()
    await rig.read(("a", .approved))
    #expect(rig.shown.isEmpty)
  }

  @Test("its end survives a restart, and a wrong one is forgotten (FR-019)")
  func silenceAtLaunch() async {
    let now = FakeClock().now
    let rig = NotificationsRig(silencedUntil: now + 600)
    #expect(rig.notifications.situation == .silenced(until: now + 600))
    await rig.read()
    await rig.read(("a", .implemented))
    #expect(rig.sent.isEmpty)
    for wrong in [now - 1, now, now + 3601, .distantFuture] {
      let rig = NotificationsRig(silencedUntil: wrong)
      #expect(rig.preferences.notificationsSilencedUntil == nil)
      await rig.read()
      await rig.read(("a", .implemented))
      #expect(rig.sent == [reviews("a")])
    }
  }

  @Test("the clock goes back: it ends, and does not return when that time comes")
  func clockBack() async {
    let rig = NotificationsRig()
    await rig.read()
    rig.notifications.silenceForOneHour()
    let start = rig.clock.now
    rig.clock.now = start - 7200
    rig.notifications.menuWillOpen()
    #expect(rig.notifications.situation == .on)
    rig.clock.now = start + 60
    #expect(rig.notifications.situation == .on)
    await rig.read(("a", .implemented))
    #expect(rig.sent == [reviews("a")])
  }

  @Test("turning them off ends it; it needs them on")
  func silenceAndOff() async {
    let rig = NotificationsRig()
    rig.notifications.silenceForOneHour()
    rig.notifications.turnOff()
    #expect(rig.notifications.situation == .off)
    #expect(rig.preferences.notificationsSilencedUntil == nil)
    rig.notifications.silenceForOneHour()
    #expect(rig.preferences.notificationsSilencedUntil == nil)
    rig.notifications.turnOn()
    await rig.settle()
    #expect(rig.notifications.situation == .on)
  }

  @Test("a request that waited is not sent if they were silenced meanwhile")
  func silencedWhileWaiting() async {
    let rig = NotificationsRig()
    await rig.read()
    rig.center.hold()
    rig.notifications.menuWillOpen()
    await rig.settle()
    await rig.read(("a", .implemented))
    rig.notifications.silenceForOneHour()
    rig.center.release()
    await rig.settle()
    #expect(rig.sent.isEmpty)
  }

  @Test("blocked comes before silenced: nothing would be shown afterwards either")
  func blockedAndSilenced() async {
    let rig = NotificationsRig()
    rig.center.current = .denied
    rig.notifications.silenceForOneHour()
    rig.notifications.menuWillOpen()
    await rig.settle()
    #expect(rig.notifications.situation == .blocked)
  }
}

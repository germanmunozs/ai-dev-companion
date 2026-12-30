import Foundation
import NEOCore
import Observation

/// Tells the user, through macOS, what starts waiting for a review (spec 007 US1; data-model.md,
/// *NotificationsViewModel*). It only reads the observation service's snapshot.
@MainActor
@Observable
final class NotificationsViewModel {
  /// What the menu shows (contracts/ui-surface.md, *Menu*).
  enum Situation: Equatable {
    case off
    /// macOS is asking the user.
    case asking
    case on
    case silenced(until: Date)
    /// The user wants them, but macOS does not allow them.
    case blocked
  }

  @ObservationIgnored private let service: any ObservationService
  @ObservationIgnored private let preferences: any NotificationPreferences
  @ObservationIgnored private let center: any NotificationCenterPort
  @ObservationIgnored private let panel: any PanelCommands
  @ObservationIgnored private let text: StatusText
  @ObservationIgnored private let now: @MainActor () -> Date

  /// What the user chose. macOS may still not allow them.
  private(set) var isWanted: Bool
  /// macOS's last answer; nil until the first one.
  private var permission: NotificationPermission?
  private var isAsking = false
  private var silencedUntil: Date?

  @ObservationIgnored private var watch = ReviewWatch()
  @ObservationIgnored private var agentRuns = AgentRunWatch()
  @ObservationIgnored private var projectPath: String?
  /// The features that waited in the last reading, by their bytes; nil before the project's first one.
  @ObservationIgnored private var waiting: Set<Data>?
  /// A click made before the project's first reading: nobody knows yet whether the feature exists.
  @ObservationIgnored private var pendingClick:
    (featureID: String, target: ObservationTarget, opening: Int)?
  /// The last request to macOS. Each one waits for the one before it (research N5).
  @ObservationIgnored private var lastRequest: Task<Void, Never>?

  init(
    service: any ObservationService, preferences: any NotificationPreferences,
    center: any NotificationCenterPort, panel: any PanelCommands, text: StatusText,
    now: @escaping @MainActor () -> Date = { Date() }
  ) {
    self.service = service
    self.preferences = preferences
    self.center = center
    self.panel = panel
    self.text = text
    self.now = now
    isWanted = preferences.areNotificationsEnabled
    silencedUntil = preferences.notificationsSilencedUntil
    projectPath = service.snapshot.target.projectPath
    center.onClick = { [weak self] subject in
      guard let self else { return false }
      return clicked(subject) || self.panel.isDialogOpen
    }
    forgetEndedSilence()
    // What an earlier NEO left about other projects.
    removeOutdated()
    readPermission()
    snapshotChanged(service.snapshot)
    observeChanges(
      self, read: { $0.service.snapshot },
      onChange: { notifications, snapshot in notifications.snapshotChanged(snapshot) })
  }

  /// One notification for each agent run that fails. Nothing calls it before ANP-24 (FR-005).
  func agentRunChanged(_ status: AgentRunStatus) {
    guard agentRuns.observe(status), let projectPath else { return }
    send(.agentRunFailed(project: projectPath))
  }

  // MARK: Turning on and off

  var situation: Situation {
    guard isWanted else { return .off }
    if isAsking { return .asking }
    switch permission {
    // The first answer takes milliseconds, and an open menu follows it.
    case .allowed, nil: return silence.map { .silenced(until: $0.until) } ?? .on
    // `notAsked` with nothing being asked: macOS refused without asking (research N6).
    case .denied, .notAsked: return .blocked
    }
  }

  /// The only place that lets macOS ask for the permission (FR-015).
  func turnOn() {
    isWanted = true
    preferences.setNotificationsEnabled(true)
    isAsking = true
    request { notifications in
      var answer = await notifications.center.permission()
      if answer == .notAsked, notifications.isWanted {
        answer = await notifications.center.requestPermission()
      }
      notifications.permission = answer
      notifications.isAsking = false
    }
  }

  func turnOff() {
    isWanted = false
    preferences.setNotificationsEnabled(false)
    resume()
  }

  /// The user may have changed the permission in System Settings (FR-016).
  func menuWillOpen() {
    forgetEndedSilence()
    readPermission()
  }

  private func readPermission() {
    guard isWanted, !isAsking else { return }
    request { notifications in
      notifications.permission = await notifications.center.permission()
    }
  }

  // MARK: Silence

  private var silence: Silence? { silencedUntil.flatMap { Silence(until: $0, now: now()) } }

  /// For one hour (FR-017).
  func silenceForOneHour() {
    guard isWanted else { return }
    setSilence(until: Silence(startingAt: now()).until)
  }

  func resume() { setSilence(until: nil) }

  /// One that ended must not return if the clock goes back later.
  private func forgetEndedSilence() {
    if silencedUntil != nil, silence == nil { resume() }
  }

  private func setSilence(until date: Date?) {
    silencedUntil = date
    preferences.setNotificationsSilencedUntil(date)
  }

  // MARK: Clicks

  /// Shows what the notification is about (FR-010; data-model.md, *Click*). False when the panel cannot
  /// open; then nothing changes.
  private func clicked(_ subject: NotificationSubject?) -> Bool {
    pendingClick = nil
    let snapshot = service.snapshot
    guard case .reviews(let project, let features) = subject, let first = features.first,
      project == snapshot.target.projectPath
    else { return panel.show(.now) }
    guard features.count == 1 else { return panel.show(.features) }
    guard panel.show(.now) else { return false }
    if snapshot.isObserved {
      choose(first, in: snapshot)
    } else {
      pendingClick = (first, snapshot.target, panel.openings)
    }
    return true
  }

  /// The first reading ended. The click still counts only if the user did nothing else meanwhile.
  private func finishClick(_ snapshot: ObservationSnapshot) {
    guard let click = pendingClick, snapshot.isObserved || snapshot.target != click.target else {
      return
    }
    pendingClick = nil
    guard snapshot.target == click.target, panel.isOpen, panel.openings == click.opening else {
      return
    }
    choose(click.featureID, in: snapshot)
  }

  private func choose(_ featureID: String, in snapshot: ObservationSnapshot) {
    guard let projectPath = snapshot.target.projectPath,
      let feature = snapshot.project?.features.first(where: {
        $0.id.utf8.elementsEqual(featureID.utf8)
      })
    else { return }
    service.updateTarget(projectPath: projectPath, featureID: feature.id)
  }

  // MARK: Readings

  private func snapshotChanged(_ snapshot: ObservationSnapshot) {
    if snapshot.target.projectPath != projectPath {
      projectPath = snapshot.target.projectPath
      watch = ReviewWatch()
      waiting = nil
      removeOutdated()
    }
    finishClick(snapshot)
    // A failed reading says nothing: the next one is compared with the last thing NEO knew.
    guard let project = snapshot.project, let projectPath else { return }
    // Also when they are off: turning them on must not notify old waits.
    let started = watch.observe(project)
    if !started.isEmpty { send(.reviews(project: projectPath, features: started)) }
    let nowWaiting = Set(watch.waiting.map { Data($0.utf8) })
    if let waiting, waiting.isSubset(of: nowWaiting) {
      // No wait ended, so no notification is out of date.
      self.waiting = nowWaiting
      return
    }
    waiting = nowWaiting
    removeOutdated()
  }

  // MARK: Requests to macOS

  private var maySend: Bool { isWanted && silence == nil }

  private func send(_ subject: NotificationSubject) {
    forgetEndedSilence()
    // What starts during a silence is not sent later either (FR-018).
    guard maySend else { return }
    request { notifications in
      // The user may have turned them off or silenced them while an earlier request waited.
      guard notifications.maySend else { return }
      let text = notifications.text.notification(subject)
      await notifications.center.send(
        id: UUID().uuidString, title: text.title, body: text.body, subject: subject)
    }
  }

  /// Removes the notifications of other projects, and the ones about reviews that nobody waits for any
  /// more (FR-007).
  private func removeOutdated() {
    request { [projectPath, waiting] notifications in
      let outdated = await notifications.center.delivered().filter {
        Self.isOutdated($0.subject, projectPath: projectPath, waiting: waiting)
      }
      if !outdated.isEmpty { await notifications.center.remove(ids: outdated.map(\.id)) }
    }
  }

  private static func isOutdated(
    _ subject: NotificationSubject, projectPath: String?, waiting: Set<Data>?
  ) -> Bool {
    guard subject.project == projectPath else { return true }
    guard case .reviews(_, let features) = subject, let waiting else { return false }
    return !features.contains { waiting.contains(Data($0.utf8)) }
  }

  private func request(_ work: @escaping @MainActor (NotificationsViewModel) async -> Void) {
    lastRequest = Task { [weak self, lastRequest] in
      await lastRequest?.value
      if let self { await work(self) }
    }
  }
}

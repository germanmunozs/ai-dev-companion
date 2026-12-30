import Foundation
import NEOCore
import Observation

@testable import NEO

/// In-memory preferences with the same rules as `ObservationSettings`: an empty manual path means the
/// automatic search.
final class FakePreferences: ObservationPreferences, @unchecked Sendable {
  private let lock = NSLock()
  private var projectPath: String?
  private var featureID: String?
  private var manualPath: String?

  init(projectPath: String? = nil, featureID: String? = nil, manualAIDevPath: String? = nil) {
    self.projectPath = projectPath
    self.featureID = featureID
    self.manualPath = manualAIDevPath
  }

  var target: ObservationTarget {
    lock.withLock { ObservationTarget(projectPath: projectPath, featureID: featureID) }
  }

  var manualAIDevPath: String? {
    lock.withLock {
      guard let manualPath, !manualPath.isEmpty else { return nil }
      return manualPath
    }
  }

  func setProjectPath(_ path: String) { lock.withLock { projectPath = path } }
  func setFeatureID(_ id: String) { lock.withLock { featureID = id } }
  func setManualAIDevPath(_ path: String?) { lock.withLock { manualPath = path } }
}

/// A `SystemEventSource` the test drives: `send(_:)` yields to every stream handed out so far.
final class FakeSystemEvents: SystemEventSource, @unchecked Sendable {
  private let lock = NSLock()
  private var continuations: [AsyncStream<SystemEvent>.Continuation] = []

  func events() -> AsyncStream<SystemEvent> {
    let (stream, continuation) = AsyncStream<SystemEvent>.makeStream()
    lock.withLock { continuations.append(continuation) }
    return stream
  }

  /// How many streams were handed out.
  var streamCount: Int { lock.withLock { continuations.count } }

  func send(_ event: SystemEvent) {
    for continuation in lock.withLock({ continuations }) {
      continuation.yield(event)
    }
  }
}

/// Records a snapshot each time Observation reports a change, plus the status of each publish.
///
/// Observation reports a change before the value is set, so the value is read on the next main-actor
/// turn. Two publishes in one turn therefore look like one: tests that need each publish wait between
/// them (plan, *Risks*).
@MainActor
final class SnapshotRecorder {
  private let read: @MainActor () -> ObservationSnapshot
  private var lastPublishCount: Int
  private(set) var snapshots: [ObservationSnapshot] = []
  /// The status of each publish seen, in order; an equal status published twice appears twice.
  private(set) var published: [NEOStatus] = []

  init(_ refresher: StatusRefresher) {
    read = { refresher.snapshot }
    lastPublishCount = refresher.snapshot.publishCount
    track()
  }

  private func track() {
    withObservationTracking {
      _ = read()
    } onChange: { [weak self] in
      Task { @MainActor in
        self?.record()
        self?.track()
      }
    }
  }

  private func record() {
    let snapshot = read()
    snapshots.append(snapshot)
    if snapshot.publishCount != lastPublishCount {
      lastPublishCount = snapshot.publishCount
      published.append(snapshot.status)
    }
  }
}

/// An observation service the test drives (spec 003 T020): a settable snapshot and the calls received.
@MainActor
@Observable
final class FakeObservationService: ObservationService {
  var snapshot: ObservationSnapshot
  @ObservationIgnored private(set) var calls: [String] = []

  init(target: ObservationTarget = ObservationTarget(projectPath: nil, featureID: nil)) {
    snapshot = ObservationSnapshot(target: target)
  }

  /// Publishes `status` as the refresher does: one assignment, `publishCount` + 1.
  func publish(_ status: NEOStatus) {
    var next = snapshot
    next.status = status
    next.publishCount += 1
    snapshot = next
  }

  /// Publishes what one observation gave, as the refresher does.
  func publish(_ status: NEOStatus = NEOStatus(state: .idle), project: ProjectSnapshot?) {
    var next = snapshot
    next.status = status
    next.project = project
    next.isObserved = true
    next.publishCount += 1
    snapshot = next
  }

  func requestRefresh() { calls.append("requestRefresh") }

  func updateTarget(projectPath: String, featureID: String) {
    calls.append("updateTarget \(projectPath)|\(featureID)")
  }

  func updateAIDevPath(_ path: String?) { calls.append("updateAIDevPath \(path ?? "nil")") }
}

/// Screens the test sets, with a count of reads.
@MainActor
final class FakeScreens: ScreenProviding {
  var current: [ScreenDescriptor]
  private(set) var reads = 0

  init(_ screens: [ScreenDescriptor] = []) {
    current = screens
  }

  func screens() -> [ScreenDescriptor] {
    reads += 1
    return current
  }

  /// A 14-inch MacBook Pro at its default scaling, as `NSScreen` reports it.
  static let fourteenInch: ScreenDescriptor = {
    let width = 1512.0
    let height = 982.0
    let notchWidth = 184.0
    let notchHeight = 32.0
    let side = (width - notchWidth) / 2
    return ScreenDescriptor(
      id: 1,
      frame: LayoutRect(x: 0, y: 0, width: width, height: height),
      visibleFrame: LayoutRect(x: 0, y: 0, width: width, height: height - notchHeight),
      safeAreaTop: notchHeight,
      auxiliaryTopLeft: LayoutRect(x: 0, y: height - notchHeight, width: side, height: notchHeight),
      auxiliaryTopRight: LayoutRect(
        x: width - side, y: height - notchHeight, width: side, height: notchHeight),
      isBuiltin: true,
      isPrimary: true,
      menuBarFallbackHeight: 24)
  }()
}

/// Waits up to about 2 s for `condition`.
@MainActor
func eventually(_ condition: @MainActor () async -> Bool) async -> Bool {
  for _ in 0..<1000 {
    if await condition() { return true }
    try? await Task.sleep(for: .milliseconds(2))
  }
  return await condition()
}

/// Dialogs with scripted answers; each call is recorded with its `current` argument (spec 003 T029).
@MainActor
final class FakeDialogs: TargetDialogPresenting {
  var projectAnswer: String?
  var featureAnswer: String?
  var aiDevAnswer: String?
  private(set) var calls: [String] = []
  /// Runs while each dialog would be open.
  var onCall: () -> Void = {}

  func chooseProject(current: String?) -> String? {
    onCall()
    calls.append("chooseProject \(current ?? "nil")")
    return projectAnswer
  }

  func chooseFeature(current: String) -> String? {
    onCall()
    calls.append("chooseFeature \(current)")
    return featureAnswer
  }

  func chooseAIDev(current: String?) -> String? {
    onCall()
    calls.append("chooseAIDev \(current ?? "nil")")
    return aiDevAnswer
  }
}

/// Records the AppKit effects asked for.
@MainActor
final class FakeEffects: AppEffects {
  private(set) var opened: [URL] = []
  private(set) var copied: [String] = []
  private(set) var quits = 0

  func open(_ url: URL) { opened.append(url) }
  func copy(_ text: String) { copied.append(text) }
  func quit() { quits += 1 }
}

/// A `MenuViewModel` on fakes, for the menu tests.
@MainActor
struct MenuFixture {
  let service: FakeObservationService
  let preferences: FakePreferences
  let dialogs = FakeDialogs()
  let effects = FakeEffects()
  let panel = FakePanel()
  let shortcut = ShortcutRig()
  let approver = FakeApproverDialog()
  let center = FakeNotificationCenter()
  let clock = FakeClock()
  let notifications: NotificationsViewModel
  let viewModel: MenuViewModel

  init(
    status: NEOStatus = .initial, projectPath: String? = nil, featureID: String? = nil,
    mode: UpdateMode = .off, inUse: AIDevInUse? = nil, manualAIDevPath: String? = nil,
    notificationsEnabled: Bool = false, bundle: Bundle = TestBundles.english,
    locale: Locale = Locale(identifier: "en_GB")
  ) {
    preferences = FakePreferences(
      projectPath: projectPath, featureID: featureID, manualAIDevPath: manualAIDevPath)
    service = FakeObservationService(target: preferences.target)
    service.snapshot.status = status
    service.snapshot.mode = mode
    service.snapshot.inUse = inUse
    notifications = NotificationsViewModel(
      service: service, preferences: FakeNotificationPreferences(enabled: notificationsEnabled),
      center: center, panel: panel, text: StatusText(bundle: bundle), now: { [clock] in clock.now })
    viewModel = MenuViewModel(
      service: service, preferences: preferences, dialogs: dialogs, effects: effects,
      panel: panel, shortcut: shortcut.shortcut, approver: approver, notifications: notifications,
      text: StatusText(bundle: bundle, locale: locale, timeZone: .gmt))
  }

  var entries: [MenuEntry] { viewModel.entries }

  /// The items, separators left out.
  var items: [MenuItem] {
    entries.compactMap {
      if case .item(let item) = $0 { item } else { nil }
    }
  }

  var titles: [String] { items.map(\.title) }
}

@MainActor
final class FakeApproverDialog: ApproverPresenting {
  private(set) var opens = 0

  func open(onClose: @escaping () -> Void) -> Bool {
    opens += 1
    return true
  }
}

/// Notification Center as the ViewModel sees it. It records the calls in order; `hold()` makes it answer
/// late, until `release()`.
@MainActor
final class FakeNotificationCenter: NotificationCenterPort {
  struct Sent: Equatable {
    var title: String
    var body: String
    var subject: NotificationSubject
  }

  var current = NotificationPermission.allowed
  /// What the user answers when macOS asks.
  var answer = NotificationPermission.allowed
  var onClick: ((NotificationSubject?) -> Bool)?
  /// Everything sent, in order.
  private(set) var sent: [Sent] = []
  private(set) var calls: [String] = []
  /// What Notification Center shows now.
  var shown: [DeliveredNotification] = []
  private var isHeld = false
  private var waiting: [CheckedContinuation<Void, Never>] = []

  func hold() { isHeld = true }

  func release() {
    isHeld = false
    for continuation in waiting { continuation.resume() }
    waiting = []
  }

  private func answerTime() async {
    guard isHeld else { return }
    await withCheckedContinuation { waiting.append($0) }
  }

  func permission() async -> NotificationPermission {
    calls.append("permission")
    await answerTime()
    return current
  }

  func requestPermission() async -> NotificationPermission {
    calls.append("request")
    await answerTime()
    current = answer
    return current
  }

  func send(id: String, title: String, body: String, subject: NotificationSubject) async {
    calls.append("send")
    await answerTime()
    sent.append(Sent(title: title, body: body, subject: subject))
    shown.append(DeliveredNotification(id: id, subject: subject))
  }

  func delivered() async -> [DeliveredNotification] {
    await answerTime()
    return shown
  }

  func remove(ids: [String]) async {
    calls.append("remove \(ids.count)")
    await answerTime()
    shown.removeAll { ids.contains($0.id) }
  }
}

/// A clock the test moves.
@MainActor
final class FakeClock {
  var now = Date(timeIntervalSince1970: 1_800_000_000)
}

final class FakeNotificationPreferences: NotificationPreferences, @unchecked Sendable {
  private(set) var areNotificationsEnabled: Bool

  private(set) var notificationsSilencedUntil: Date?

  init(enabled: Bool, silencedUntil: Date? = nil) {
    areNotificationsEnabled = enabled
    notificationsSilencedUntil = silencedUntil
  }

  func setNotificationsSilencedUntil(_ date: Date?) { notificationsSilencedUntil = date }

  func setNotificationsEnabled(_ enabled: Bool) { areNotificationsEnabled = enabled }
}

/// Makes whoever waits on it stop until the test opens it. It starts open.
@MainActor
final class TestGate {
  private var isClosed = false
  private var waiting: [CheckedContinuation<Void, Never>] = []

  func close() { isClosed = true }

  func open() {
    isClosed = false
    for continuation in waiting { continuation.resume() }
    waiting = []
  }

  func pass() async {
    guard isClosed else { return }
    await withCheckedContinuation { waiting.append($0) }
  }
}

/// Runs nothing: it records each command and answers `result`. Both answers can be made late.
@MainActor
final class FakeDecisionService: DecisionRunning {
  struct Run: Equatable {
    var command: GateCommand
    var project: String
  }

  var result = GateRun(result: .outcomeUnknown)
  let runGate = TestGate()
  let readGate = TestGate()
  private(set) var runs: [Run] = []
  private(set) var readings = 0

  func run(_ command: GateCommand, project: String) async -> GateRun {
    runs.append(Run(command: command, project: project))
    await runGate.pass()
    return result
  }

  func readAgain() async {
    readings += 1
    await readGate.pass()
  }
}

final class FakeApproverPreferences: ApproverPreferences, @unchecked Sendable {
  private(set) var saved: [String: String] = [:]

  init(_ saved: [String: String] = [:]) { self.saved = saved }

  func approver(forProject path: String) -> String? { saved[path] }
  func setApprover(_ approver: String?, forProject path: String) { saved[path] = approver }
}

/// The decisions the panel asked for. `close` ends the last one as the dialog does.
@MainActor
final class FakeDecisions: DecisionPresenting {
  private(set) var opened: [Decision] = []
  private var onClose: (() -> Void)?
  var refuses = false

  func open(_ decision: Decision, onClose: @escaping () -> Void) -> Bool {
    guard !refuses else { return false }
    opened.append(decision)
    self.onClose = onClose
    return true
  }

  func close() {
    onClose?()
    onClose = nil
  }
}

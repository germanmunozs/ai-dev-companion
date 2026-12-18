import Foundation
import NEOCore
import Observation

/// What NEO shows (spec 003 US2, ANP-40): the face, the accessibility element and the window's
/// placement, all derived from the observation service's snapshot or from the displays. There is no
/// other copy of the status (FR-006, FR-007).
@MainActor
@Observable
final class NEOViewModel {
  /// Bursts of screen changes are coalesced into one relayout after this delay (spec 001 research
  /// R4), well inside FR-005's 2 s.
  static let relayoutDelay: Duration = .milliseconds(200)

  @ObservationIgnored private let service: any ObservationService
  @ObservationIgnored private let screenProvider: any ScreenProviding
  @ObservationIgnored private let events: (any SystemEventSource)?
  @ObservationIgnored private let text: StatusText
  @ObservationIgnored private let relayoutDelay: Duration
  @ObservationIgnored private var pendingRelayout: Task<Void, Never>?
  @ObservationIgnored private var eventsConsumer: Task<Void, Never>?
  @ObservationIgnored private var following = false

  /// Where the window goes; nil when no display gives a placement (NEO is hidden).
  private(set) var placement: Placement?
  /// Grows by 1 on each relayout, an equal placement included, so the window applies every one, as
  /// v0.1.0 did (research M15).
  private(set) var placementRevision = 0

  init(
    service: any ObservationService, screens: any ScreenProviding,
    events: (any SystemEventSource)?, text: StatusText = StatusText(),
    relayoutDelay: Duration = NEOViewModel.relayoutDelay
  ) {
    self.service = service
    self.screenProvider = screens
    self.events = events
    self.text = text
    self.relayoutDelay = relayoutDelay
  }

  // MARK: Derived from the snapshot

  var faceState: NEOState { service.snapshot.status.state }
  var accessibilityLabel: String { text.localized("accessibility.label") }
  /// The full status text, never cut (FR-019).
  var accessibilityValue: String { text.full(service.snapshot.status) }
  /// Grows on each published status, an equal one included: the bridge posts VoiceOver's
  /// `valueChanged` on it (research M2, M14).
  var statusRevision: Int { service.snapshot.publishCount }
  var mode: UpdateMode { service.snapshot.mode }
  var inUse: AIDevInUse? { service.snapshot.inUse }

  // MARK: Intents

  /// Reads the displays and computes the placement (spec 001 research R2, R3).
  func refreshPlacement() {
    let screens = screenProvider.screens()
    let newPlacement = NotchLayout.placement(for: screens)
    if let newPlacement {
      Log.layout.info(
        "Placed NEO (\(String(describing: newPlacement.mode), privacy: .public)) on display \(newPlacement.screenID, privacy: .public)"
      )
    } else {
      Log.layout.notice("No placement for \(screens.count, privacy: .public) screen(s); NEO hidden")
    }
    placement = newPlacement
    placementRevision += 1
  }

  /// A display changed or the Mac woke up: one relayout after the delay, however many arrive.
  func screensChanged() {
    pendingRelayout?.cancel()
    pendingRelayout = Task { [weak self, relayoutDelay] in
      try? await Task.sleep(for: relayoutDelay)
      guard !Task.isCancelled else { return }
      self?.refreshPlacement()
    }
  }

  // MARK: Lifecycle

  /// Places NEO at once, then follows system events and the snapshot.
  func start() {
    guard !following else { return }
    following = true
    refreshPlacement()
    if let events {
      let stream = events.events()
      eventsConsumer = Task { [weak self] in
        for await _ in stream {
          guard !Task.isCancelled else { return }
          // v0.1.0 relaid out after a wake as after a screen change (research M4).
          self?.screensChanged()
        }
      }
    }
    followSnapshot()
  }

  func stop() {
    following = false
    eventsConsumer?.cancel()
    eventsConsumer = nil
    pendingRelayout?.cancel()
    pendingRelayout = nil
  }

  /// While there is no placement, each new snapshot reads the displays again, as v0.1.0 did when it
  /// showed a status (research M3).
  private func followSnapshot() {
    guard following else { return }
    withObservationTracking {
      _ = service.snapshot
    } onChange: { [weak self] in
      Task { @MainActor in
        guard let self, self.following else { return }
        if self.placement == nil { self.refreshPlacement() }
        self.followSnapshot()
      }
    }
  }
}

import NEOCore
import Observation

/// The one-line bubble under NEO (spec 006 FR-008, FR-009): it shows once the pointer has rested on NEO,
/// while the panel is closed and NEO is placed.
@MainActor
@Observable
final class BubbleViewModel {
  /// How long the pointer rests before the bubble shows (contracts/ui-surface.md).
  static let restDelay: Duration = .milliseconds(200)
  /// More than one line of 400 pt can show; the view cuts the rest. It keeps a huge id from being
  /// measured whole.
  static let maxTextLength = 200

  @ObservationIgnored private let neo: NEOViewModel
  @ObservationIgnored private let isPanelOpen: @MainActor () -> Bool
  @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void
  @ObservationIgnored private var rest: Task<Void, Never>?
  /// Where NEO was when the pointer had rested on it; nil when it does not rest. If NEO moves or hides,
  /// the pointer is no longer on it, and AppKit may not say so.
  private var restedAt: LayoutRect?

  init(
    neo: NEOViewModel, isPanelOpen: @escaping @MainActor () -> Bool,
    sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
  ) {
    self.neo = neo
    self.isPanelOpen = isPanelOpen
    self.sleep = sleep
  }

  isolated deinit {
    rest?.cancel()
  }

  /// The pointer has rested on NEO, which is still there.
  var isResting: Bool { restedAt != nil && restedAt == neo.placement?.windowFrame }
  var isVisible: Bool { isResting && !isPanelOpen() }
  /// NEO's status text: one line of plain text. A long one keeps its beginning and its end, where the
  /// feature and the reason are.
  var text: String { PlainText.truncatedMiddle(neo.accessibilityValue, to: Self.maxTextLength) }
  var placement: Placement? { neo.placement }

  // MARK: Intents

  func pointerEntered() {
    rest?.cancel()
    rest = Task { [weak self, sleep] in
      try? await sleep(Self.restDelay)
      guard !Task.isCancelled, let self else { return }
      self.restedAt = self.neo.placement?.windowFrame
    }
  }

  func pointerLeft() { endRest() }

  /// A click opens the menu or the panel in the bubble's place; the bubble returns when the pointer
  /// enters NEO again.
  func pointerPressed() { endRest() }

  private func endRest() {
    rest?.cancel()
    rest = nil
    restedAt = nil
  }
}

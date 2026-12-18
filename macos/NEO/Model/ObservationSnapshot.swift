import NEOCore

/// What the observation service publishes (spec 003 research M1): the one copy of what NEO knows.
struct ObservationSnapshot: Equatable, Sendable {
  /// The last published status.
  var status: NEOStatus = .initial
  /// How NEO learns about changes now.
  var mode: UpdateMode = .off
  /// The ai-dev in use, as the live updater last reported it.
  var inUse: AIDevInUse?
  /// The project and feature being watched.
  var target: ObservationTarget
  /// Grows by 1 on each published status, an equal one included, so that every publish is a change
  /// Observation reports (research M14).
  var publishCount = 0

  init(target: ObservationTarget) {
    self.target = target
  }
}

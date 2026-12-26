import NEOCore

/// What the observation service publishes (spec 003 research M1): the one copy of what NEO knows.
struct ObservationSnapshot: Equatable, Sendable {
  /// The last published status.
  var status: NEOStatus = .initial
  /// How NEO learns about changes now.
  var mode: UpdateMode = .off
  /// The ai-dev in use, as the live updater last reported it.
  var inUse: AIDevInUse?
  /// What the last observation gave; nil before the first one and when it failed, so nothing old is
  /// shown as current (spec 006 FR-016).
  var project: ProjectSnapshot?
  /// Whether `status` and `project` come from an observation of the current project; false at launch and
  /// after choosing another one, until the first arrives.
  var isObserved = false
  /// The project being watched and the chosen feature.
  var target: ObservationTarget
  /// Grows by 1 on each published status, an equal one included, so that every publish is a change
  /// Observation reports (research M14).
  var publishCount = 0

  init(target: ObservationTarget) {
    self.target = target
  }
}

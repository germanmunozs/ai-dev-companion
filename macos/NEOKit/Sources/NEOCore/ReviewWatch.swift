import Foundation

/// Finds the features that start waiting for a review, by comparing each reading of a project with
/// what the earlier ones said (spec 007 data-model.md, *ReviewWatch*; research N4). Readings that
/// failed are not given to it. Another project needs a new `ReviewWatch`.
public struct ReviewWatch: Sendable, Equatable {
  private enum Known: Sendable, Equatable {
    case waiting
    case notWaiting
    /// ai-dev could never give its state, so nobody knows whether its wait is new.
    case neverReadable
  }

  /// By the id's bytes, as ai-dev tells ids apart. Nil before the first reading.
  private var known: [Data: Known]?
  /// The features that wait now, in ai-dev's order.
  public private(set) var waiting: [String] = []

  public init() {}

  /// The features that start waiting with this reading, in ai-dev's order.
  public mutating func observe(_ project: ProjectSnapshot) -> [String] {
    var updated: [Data: Known] = [:]
    var started: [String] = []
    waiting = []
    for feature in project.features {
      let key = Data(feature.id.utf8)
      let before = known?[key]
      let now: Known =
        switch feature.state {
        case .stateReported(.implemented): .waiting
        case .stateReported: .notWaiting
        case .featureUnknown, .stateInvalid: before ?? .neverReadable
        }
      updated[key] = now
      guard now == .waiting else { continue }
      waiting.append(feature.id)
      // The first reading is only the starting point.
      if known != nil, before == nil || before == .notWaiting { started.append(feature.id) }
    }
    known = updated
    return started
  }
}

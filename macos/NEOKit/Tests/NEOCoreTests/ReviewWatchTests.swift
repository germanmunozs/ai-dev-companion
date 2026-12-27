import Foundation
import Testing

@testable import NEOCore

/// Spec 007 data-model.md (*ReviewWatch*), FR-001 to FR-004 and SC-002.
struct ReviewWatchTests {
  /// What each reading gives, one feature per pair.
  private func observe(_ readings: [[(String, FeatureState)]]) -> [[String]] {
    var watch = ReviewWatch()
    return readings.map { watch.observe(project($0)) }
  }

  private func project(_ features: [(String, FeatureState)]) -> ProjectSnapshot {
    Sample.project(features.map { Sample.feature($0.0, $0.1) })
  }

  private static let implemented = FeatureState.stateReported(.implemented)
  private static let tasked = FeatureState.stateReported(.tasked)
  private static let unreadable: [FeatureState] = [.stateInvalid, .featureUnknown]

  @Test func theFirstReadingIsTheStartingPoint() {
    #expect(observe([[("a", Self.implemented), ("b", Self.tasked)]]) == [[]])
  }

  @Test(arguments: WorkflowState.allCases.filter { $0 != .implemented })
  func startsWaitingFromAnyOtherState(_ state: WorkflowState) {
    #expect(
      observe([[("a", .stateReported(state))], [("a", Self.implemented)]]) == [[], ["a"]])
  }

  @Test(arguments: WorkflowState.allCases.filter { $0 != .implemented })
  func noOtherStateStartsAWait(_ state: WorkflowState) {
    #expect(observe([[], [("a", .stateReported(state))]]) == [[], []])
  }

  @Test func aFeatureThatAppearsImplementedStartsWaiting() {
    #expect(observe([[], [("a", Self.implemented)]]) == [[], ["a"]])
  }

  @Test func aWaitThatGoesOnStartsOnce() {
    let waits = [("a", Self.implemented)]
    #expect(observe([[("a", Self.tasked)], waits, waits, waits]) == [[], ["a"], [], []])
  }

  @Test func aWaitThatEndsCanStartAgain() {
    #expect(
      observe([
        [("a", Self.implemented)], [("a", Self.tasked)], [("a", Self.implemented)],
      ]) == [[], [], ["a"]])
  }

  @Test(arguments: unreadable)
  func anUnreadableFeatureKeepsWhatItWas(_ state: FeatureState) {
    // It waited: nothing new when it can be read again.
    #expect(
      observe([[("a", Self.implemented)], [("a", state)], [("a", Self.implemented)]])
        == [[], [], []])
    // It did not wait: the change it hid is new.
    #expect(
      observe([[("a", Self.tasked)], [("a", state)], [("a", Self.implemented)]])
        == [[], [], ["a"]])
  }

  @Test(arguments: unreadable)
  func aFeatureNeverReadIsNotNew(_ state: FeatureState) {
    let implemented = [("a", Self.implemented)]
    // Unreadable since the first reading, or since it appeared.
    #expect(observe([[("a", state)], implemented]) == [[], []])
    #expect(observe([[], [("a", state)], implemented]) == [[], [], []])
    // Read once in another state, it is an ordinary feature.
    #expect(observe([[("a", state)], [("a", Self.tasked)], implemented]) == [[], [], ["a"]])
  }

  @Test func aFeatureThatIsGoneIsForgotten() {
    let waits = [("a", Self.implemented)]
    #expect(observe([waits, [], waits]) == [[], [], ["a"]])
  }

  @Test func severalStartInAIDevsOrder() {
    #expect(
      observe([
        [("a", Self.implemented), ("b", Self.tasked)],
        [("a", Self.implemented), ("b", Self.implemented), ("c", Self.implemented)],
      ]) == [[], ["b", "c"]])
  }

  /// Swift's `==` joins these two ids; ai-dev has two folders.
  @Test func idsAreComparedByTheirBytes() {
    let composed = "caf\u{E9}"
    let decomposed = "cafe\u{301}"
    var watch = ReviewWatch()
    _ = watch.observe(project([(decomposed, Self.implemented), (composed, Self.tasked)]))
    let started = watch.observe(
      project([(decomposed, Self.implemented), (composed, Self.implemented)]))
    #expect(started.map { Array($0.utf8) } == [Array(composed.utf8)])
    #expect(watch.waiting.map { Array($0.utf8) } == [decomposed, composed].map { Array($0.utf8) })
  }

  @Test func waitingHasTheFeaturesThatWaitNow() {
    var watch = ReviewWatch()
    #expect(watch.waiting.isEmpty)
    _ = watch.observe(
      project([("a", Self.implemented), ("b", Self.tasked), ("c", Self.implemented)]))
    #expect(watch.waiting == ["a", "c"])
    // `a` cannot be read now, so nobody knows that its wait ended.
    _ = watch.observe(project([("a", .stateInvalid), ("b", Self.implemented)]))
    #expect(watch.waiting == ["a", "b"])
    _ = watch.observe(project([("b", .stateReported(.approved))]))
    #expect(watch.waiting.isEmpty)
  }

  /// SC-002: random projects, against a second implementation that looks back through the whole
  /// history instead of remembering.
  @Test(arguments: 0..<200)
  func randomReadingsAgreeWithTheHistory(_ seed: Int) {
    var random = Seeded(state: UInt64(seed) + 1)
    let ids = ["a", "b", "c", "d"]
    let states: [FeatureState] = [
      Self.implemented, Self.implemented, Self.tasked, .stateReported(.approved), .stateInvalid,
    ]
    var history: [[String: FeatureState]] = []
    var watch = ReviewWatch()
    for _ in 0..<40 {
      var reading: [String: FeatureState] = [:]
      for id in ids where Int.random(in: 0..<5, using: &random) > 0 {
        reading[id] = states.randomElement(using: &random)
      }
      let started = watch.observe(project(ids.compactMap { id in reading[id].map { (id, $0) } }))
      let expected = ids.filter { startsWaiting($0, reading, after: history) }
      #expect(started == expected, "seed \(seed), reading \(history.count)")
      history.append(reading)
    }
  }

  private func startsWaiting(
    _ id: String, _ reading: [String: FeatureState], after history: [[String: FeatureState]]
  ) -> Bool {
    guard reading[id] == Self.implemented, !history.isEmpty else { return false }
    // Back to where the feature last appeared.
    let present = history.reversed().prefix { $0[id] != nil }
    if present.isEmpty { return true }
    let lastRead = present.compactMap { $0[id] }.first { !Self.unreadable.contains($0) }
    return lastRead.map { $0 != Self.implemented } ?? false
  }
}

/// SplitMix64: the same sequence for the same seed, so a failure can be repeated.
private struct Seeded: RandomNumberGenerator {
  var state: UInt64

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var value = state
    value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
    value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
    return value ^ (value >> 31)
  }
}

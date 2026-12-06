import Foundation
import NEOCore
import Testing

@testable import NEO

/// FR-015 and research R11: one refresh at a time, coalesced requests, the target read when a refresh
/// starts, `updateTarget` writes the settings and requests one refresh.
@MainActor
struct StatusRefresherTests {
  /// An observing function that suspends each call until the test releases it.
  private actor GatedObserver {
    private(set) var targets: [ObservationTarget] = []
    private(set) var running = 0
    private(set) var maxRunning = 0
    private var gates: [CheckedContinuation<Void, Never>] = []
    var result: ObservationResult = .nothingChosen

    func observe(_ target: ObservationTarget) async -> ObservationResult {
      targets.append(target)
      running += 1
      maxRunning = max(maxRunning, running)
      await withCheckedContinuation { gates.append($0) }
      running -= 1
      return result
    }

    var waiting: Int { gates.count }

    func releaseOne() {
      if !gates.isEmpty { gates.removeFirst().resume() }
    }

    func setResult(_ observation: ObservationResult) { result = observation }
  }

  private func makeSettings() -> (ObservationSettings, String) {
    let name = "io.github.germanmunozs.neo.tests.\(UUID().uuidString)"
    return (ObservationSettings(defaults: UserDefaults(suiteName: name)!), name)
  }

  private func cleanUp(_ name: String) {
    UserDefaults(suiteName: name)?.removePersistentDomain(forName: name)
  }

  /// Waits until the observer has `count` calls suspended.
  private func waitForWaiting(_ observer: GatedObserver, _ count: Int) async {
    for _ in 0..<1000 {
      if await observer.waiting == count { return }
      try? await Task.sleep(for: .milliseconds(2))
    }
    Issue.record("observer never reached \(count) waiting calls")
  }

  @Test("requests during a refresh produce exactly one more, never two at once")
  func coalesced() async {
    let (settings, name) = makeSettings()
    defer { cleanUp(name) }
    let observer = GatedObserver()
    let refresher = StatusRefresher(settings: settings) { await observer.observe($0) }

    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    refresher.requestRefresh()
    refresher.requestRefresh()
    refresher.requestRefresh()
    await observer.releaseOne()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()

    #expect(await observer.targets.count == 2)
    #expect(await observer.maxRunning == 1)
  }

  @Test("each refresh reads the target when it starts and publishes the engine's status")
  func readsTargetAtStart() async {
    let (settings, name) = makeSettings()
    defer { cleanUp(name) }
    let observer = GatedObserver()
    await observer.setResult(
      .queried(
        featureID: "f",
        .report(WorkflowStateReport(featureID: "f", outcome: .stateReported(.implemented)))))
    let refresher = StatusRefresher(settings: settings) { await observer.observe($0) }
    var published: [NEOStatus] = []
    refresher.onStatus = { published.append($0) }

    settings.setProjectPath("/one")
    settings.setFeatureID("f")
    refresher.requestRefresh()
    await waitForWaiting(observer, 1)
    settings.setProjectPath("/two")
    refresher.requestRefresh()
    await observer.releaseOne()
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()

    #expect(
      await observer.targets == [
        ObservationTarget(projectPath: "/one", featureID: "f"),
        ObservationTarget(projectPath: "/two", featureID: "f"),
      ])
    let expected = NEOStatus(state: .awaitingReview, featureID: "f", workflowState: "implemented")
    #expect(published == [expected, expected])
    #expect(refresher.status == expected)
  }

  @Test("updateTarget writes both values exactly and requests exactly one refresh")
  func updateTarget() async {
    let (settings, name) = makeSettings()
    defer { cleanUp(name) }
    let observer = GatedObserver()
    let refresher = StatusRefresher(settings: settings) { await observer.observe($0) }

    refresher.updateTarget(projectPath: "/p q", featureID: " id\n")
    #expect(settings.target == ObservationTarget(projectPath: "/p q", featureID: " id\n"))
    await waitForWaiting(observer, 1)
    await observer.releaseOne()
    await refresher.waitUntilIdle()
    #expect(await observer.targets == [ObservationTarget(projectPath: "/p q", featureID: " id\n")])
  }

  @Test("nothing runs when no request is made")
  func nothingWithoutRequest() async {
    let (settings, name) = makeSettings()
    defer { cleanUp(name) }
    let observer = GatedObserver()
    let refresher = StatusRefresher(settings: settings) { await observer.observe($0) }
    try? await Task.sleep(for: .milliseconds(50))
    #expect(await observer.targets.isEmpty)
    #expect(refresher.status == .initial)
  }
}

import Foundation
import Testing

@testable import NEO

/// FR-009 and research R5: of several NEO instances, exactly one survives: the one launched first, or,
/// at the same instant, the one with the lower process identifier. A missing launch date counts as the
/// latest.
struct SingleInstanceTests {
  private let earlier = Date(timeIntervalSince1970: 1_000)
  private let later = Date(timeIntervalSince1970: 2_000)

  private func instance(_ date: Date?, pid: pid_t) -> SingleInstance.Instance {
    SingleInstance.Instance(launchDate: date, processIdentifier: pid)
  }

  @Test("no other instance: stay")
  func noOtherInstance() {
    #expect(!SingleInstance.shouldQuit(own: instance(later, pid: 20), others: []))
  }

  @Test("the list may contain this instance itself: it is ignored")
  func ownEntryIgnored() {
    let own = instance(later, pid: 20)
    #expect(!SingleInstance.shouldQuit(own: own, others: [own]))
  }

  @Test("another instance launched earlier: quit")
  func anotherLaunchedEarlier() {
    #expect(
      SingleInstance.shouldQuit(own: instance(later, pid: 10), others: [instance(earlier, pid: 20)])
    )
  }

  @Test("another instance launched later: stay")
  func anotherLaunchedLater() {
    #expect(
      !SingleInstance.shouldQuit(
        own: instance(earlier, pid: 20), others: [instance(later, pid: 10)]))
  }

  @Test("same instant: the higher process identifier quits, so exactly one survives")
  func sameInstantTieRule() {
    let low = instance(earlier, pid: 10)
    let high = instance(earlier, pid: 20)
    #expect(SingleInstance.shouldQuit(own: high, others: [low]))
    #expect(!SingleInstance.shouldQuit(own: low, others: [high]))
  }

  @Test("a missing launch date counts as the latest")
  func missingLaunchDateIsLatest() {
    let dated = instance(later, pid: 20)
    let undated = instance(nil, pid: 10)
    #expect(SingleInstance.shouldQuit(own: undated, others: [dated]))
    #expect(!SingleInstance.shouldQuit(own: dated, others: [undated]))
  }

  @Test("two instances without launch dates: the tie rule decides")
  func bothDatesMissing() {
    let low = instance(nil, pid: 10)
    let high = instance(nil, pid: 20)
    #expect(SingleInstance.shouldQuit(own: high, others: [low]))
    #expect(!SingleInstance.shouldQuit(own: low, others: [high]))
  }

  @Test("of three instances, only the first launched stays")
  func threeInstances() {
    let all = [instance(later, pid: 5), instance(earlier, pid: 30), instance(nil, pid: 1)]
    let survivors = all.filter { own in !SingleInstance.shouldQuit(own: own, others: all) }
    #expect(survivors == [instance(earlier, pid: 30)])
  }

  @Test("running as the test host of NEOTests is detected, so the app skips its launch checks")
  func testHostDetected() {
    #expect(AppEnvironment.isTestHost(ProcessInfo.processInfo.environment))
    #expect(!AppEnvironment.isTestHost([:]))
  }
}

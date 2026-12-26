import Foundation
import NEOCore
import Testing

@testable import NEO

/// Spec 006 research P5: when the guide is read, and what is shown meanwhile.
@MainActor
struct GuideReaderTests {
  /// Answers each read when the test says so, in order.
  private actor ManualReads {
    private(set) var asked: [String] = []
    private var waiters: [CheckedContinuation<ReadResult<GuideReport>, Never>] = []

    func read(_ project: String, _ id: String) async -> ReadResult<GuideReport> {
      asked.append("\(project)|\(id)")
      return await withCheckedContinuation { waiters.append($0) }
    }

    func answer(_ result: ReadResult<GuideReport>) {
      waiters.removeFirst().resume(returning: result)
    }

    var waiting: Int { waiters.count }
  }

  @MainActor private struct Rig {
    let service = FakeObservationService(
      target: ObservationTarget(projectPath: "/p", featureID: "a"))
    let reads = ManualReads()
    let reader: GuideReader

    init() {
      reader = GuideReader(
        observation: { [service] in service.snapshot },
        read: { [reads] in await reads.read($0, $1) })
      service.publish(project: PanelSample.project([("a", .planned), ("b", .draft)]))
    }

    /// Waits until exactly `count` reads were asked for in all, and stays so for a moment.
    func asked(_ count: Int) async -> Bool {
      guard await eventually({ await reads.asked.count == count }) else { return false }
      try? await Task.sleep(for: .milliseconds(30))
      return await reads.asked.count == count
    }

    func answer(_ statement: String, _ id: String = "a") async {
      #expect(await eventually { await reads.waiting == 1 })
      await reads.answer(.report(PanelSample.guide(id, statement)))
    }

    /// The reader shown with a first answer.
    func load() async {
      reader.show()
      await answer("one")
      #expect(await eventually { reader.content == loaded("one") })
    }

    func loaded(_ statement: String, updating: Bool = false) -> GuideContent {
      .loaded("a", PanelSample.guide("a", statement), updating: updating)
    }

    func change(_ transform: (inout ProjectFeature) -> Void) {
      var feature = service.snapshot.project!.features[0]
      transform(&feature)
      service.publish(
        project: PanelSample.project([feature, service.snapshot.project!.features[1]]))
    }
  }

  @Test("nothing is read while hidden, whatever changes")
  func hidden() async {
    let rig = Rig()
    rig.change { $0.state = .stateReported(.tasked) }
    rig.reader.refresh()
    #expect(await rig.asked(0))
    #expect(rig.reader.content == .nothing)
    await rig.load()
    rig.reader.hide()
    #expect(rig.reader.content == .nothing)
    rig.change { $0.state = .stateReported(.implemented) }
    rig.reader.refresh()
    #expect(await rig.asked(1))
  }

  @Test("showing reads the chosen feature once and gives the answer")
  func show() async {
    let rig = Rig()
    rig.reader.show()
    #expect(rig.reader.content == .loading("a"))
    rig.reader.show()
    #expect(await rig.asked(1))
    #expect(await rig.reads.asked == ["/p|a"])
    await rig.answer("one")
    #expect(await eventually { rig.reader.content == rig.loaded("one") })
  }

  @Test("the state, next step, artifact statuses, agent setup and ai-dev each cause one new read")
  func rereads() async {
    let changes: [(String, @MainActor (Rig) -> Void)] = [
      ("state", { $0.change { $0.state = .stateReported(.tasked) } }),
      ("next step", { $0.change { $0.next.outcome = .stateInvalid } }),
      ("artifacts", { $0.change { $0.artifacts = [.init(name: "plan.md", status: "missing")] } }),
      (
        "agent setup",
        { rig in
          var project = rig.service.snapshot.project!
          project.setup.warnings = ["w"]
          rig.service.publish(project: project)
        }
      ),
      (
        "ai-dev",
        {
          $0.service.snapshot.inUse = AIDevInUse(
            path: "/x", version: "v0.7.0", source: .automatic, usable: true)
        }
      ),
    ]
    for (name, change) in changes {
      let rig = Rig()
      await rig.load()
      change(rig)
      #expect(await rig.asked(2), "\(name)")
      // The previous answer stays, marked, until the new one arrives.
      #expect(rig.reader.content == rig.loaded("one", updating: true), "\(name)")
      await rig.answer("two")
      #expect(await eventually { rig.reader.content == rig.loaded("two") }, "\(name)")
    }
  }

  @Test("an equal snapshot, another feature or the environment cause no read")
  func noReread() async {
    let rig = Rig()
    await rig.load()
    rig.service.publish(project: rig.service.snapshot.project!)
    var project = PanelSample.project([("a", .planned), ("b", .implemented), ("c", .draft)])
    project.environment = EnvironmentReport(
      ready: false, checks: [.init(id: "git-tool", name: "Git", failed: true)])
    rig.service.publish(project: project)
    #expect(await rig.asked(1))
    #expect(rig.reader.content == rig.loaded("one"))
  }

  @Test("another feature clears the content, and a late answer for the old one is dropped")
  func anotherFeature() async {
    let rig = Rig()
    rig.reader.show()
    #expect(await rig.asked(1))
    rig.service.snapshot.target.featureID = "b"
    #expect(await eventually { rig.reader.content == .loading("b") })
    // One read at a time: the second starts when the first ends.
    #expect(await rig.asked(1))
    await rig.answer("late")
    #expect(await rig.asked(2))
    #expect(rig.reader.content == .loading("b"))
    #expect(await rig.reads.asked.last == "/p|b")
    await rig.answer("b's", "b")
    #expect(
      await eventually {
        rig.reader.content == .loaded("b", PanelSample.guide("b", "b's"), updating: false)
      })
  }

  @Test("an answer that arrives after hiding is dropped, also when shown again meanwhile")
  func hiddenMeanwhile() async {
    let rig = Rig()
    rig.reader.show()
    #expect(await rig.asked(1))
    rig.reader.hide()
    rig.reader.show()
    #expect(await rig.asked(1))
    await rig.answer("old")
    #expect(await rig.asked(2))
    #expect(rig.reader.content == .loading("a"))
    rig.reader.hide()
    await rig.answer("older")
    #expect(await rig.asked(2))
    #expect(rig.reader.content == .nothing)
  }

  @Test("a failure replaces the content, and Refresh Now reads again")
  func failure() async {
    let rig = Rig()
    await rig.load()
    rig.reader.refresh()
    #expect(rig.reader.content == rig.loaded("one", updating: true))
    #expect(await eventually { await rig.reads.waiting == 1 })
    await rig.reads.answer(.failed(.timedOut))
    #expect(await eventually { rig.reader.content == .failed("a", .timedOut) })
    #expect(await rig.asked(2))
    rig.reader.refresh()
    #expect(rig.reader.content == .loading("a"))
    await rig.answer("two")
    #expect(await eventually { rig.reader.content == rig.loaded("two") })
  }

  @Test("no project read, or no chosen feature, means nothing to read; both are followed")
  func nothingToRead() async {
    let rig = Rig()
    await rig.load()
    rig.service.publish(NEOStatus(state: .unknown, reason: .timedOut), project: nil)
    #expect(await eventually { rig.reader.content == .nothing })
    rig.service.publish(project: PanelSample.project([("a", .planned)]))
    #expect(await rig.asked(2))
    await rig.answer("two")
    rig.service.snapshot.target.featureID = ""
    #expect(await eventually { rig.reader.content == .nothing })
    #expect(await rig.asked(2))
  }

  @Test("a chosen feature the project does not have is asked for as typed")
  func unknownFeature() async {
    let rig = Rig()
    rig.service.snapshot.target.featureID = "--help"
    rig.reader.show()
    #expect(await rig.asked(1))
    #expect(await rig.reads.asked == ["/p|--help"])
  }

  @Test("the same feature id in another project is not an update")
  func anotherProject() async {
    let rig = Rig()
    await rig.load()
    rig.service.snapshot.target.projectPath = "/q"
    #expect(await eventually { rig.reader.content == .loading("a") })
    #expect(await rig.asked(2))
    #expect(await rig.reads.asked.last == "/q|a")
  }
}

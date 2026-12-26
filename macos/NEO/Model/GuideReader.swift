import NEOCore
import Observation

/// What NEO knows of the chosen feature's guide (spec 006 data-model.md, *GuideReader*).
enum GuideContent: Equatable, Sendable {
  case nothing
  case loading(String)
  /// `updating`: a newer answer for the same feature is on its way.
  case loaded(String, GuideReport, updating: Bool)
  case failed(String, ReadFailure)
}

/// Reads `ai-dev workflow guide` for the chosen feature, only while the Now tab is shown (spec 006
/// research P5): when it appears, and again when something the guide depends on changes. One read at a
/// time; an answer to an older question is dropped.
@MainActor
@Observable
final class GuideReader {
  /// The project's path and the feature's id.
  typealias Read = @Sendable (String, String) async -> ReadResult<GuideReport>

  /// What the guide depends on. An artifact's size and time are not part of it: otherwise each save of a
  /// file would start a process.
  private struct Question: Equatable {
    var project: String
    var featureID: String
    var feature: ProjectFeature?
    var setup: SetupReport
    var inUse: AIDevInUse?
  }

  @ObservationIgnored private let observation: @MainActor () -> ObservationSnapshot
  @ObservationIgnored private let read: Read
  @ObservationIgnored private var follower: ObservationLoop?
  /// The last question asked; nil while hidden or with nothing to ask.
  @ObservationIgnored private var question: Question?
  @ObservationIgnored private var running: Task<Void, Never>?
  /// The running read answers an older question: drop its answer and read again.
  @ObservationIgnored private var isStale = false

  private(set) var content: GuideContent = .nothing

  init(observation: @escaping @MainActor () -> ObservationSnapshot, read: @escaping Read) {
    self.observation = observation
    self.read = read
  }

  isolated deinit {
    follower?.cancel()
  }

  // MARK: Requests

  func show() {
    guard follower == nil else { return }
    follower = observeChanges(
      self, read: { $0.observation() }, onChange: { reader, _ in reader.follow() })
    follow()
  }

  /// Nothing is read any more, and nothing is kept.
  func hide() {
    follower?.cancel()
    follower = nil
    forget()
  }

  /// "Refresh Now": asks the same question again, so a failed read can be retried.
  func refresh() {
    guard let question else { return }
    ask(question)
  }

  // MARK: Reading

  private func follow() {
    let next = currentQuestion()
    guard next != question else { return }
    if let next { ask(next) } else { forget() }
  }

  private func forget() {
    question = nil
    isStale = running != nil
    content = .nothing
  }

  private func currentQuestion() -> Question? {
    let snapshot = observation()
    guard let project = snapshot.project, let path = snapshot.target.chosenProject,
      let chosen = snapshot.target.chosenFeature
    else { return nil }
    let feature = project.feature(chosen)
    return Question(
      project: path, featureID: feature?.id ?? chosen, feature: feature, setup: project.setup,
      inUse: snapshot.inUse)
  }

  private func ask(_ next: Question) {
    let isSameFeature =
      question?.project == next.project && question?.featureID == next.featureID
    if isSameFeature, case .loaded(let id, let report, _) = content {
      content = .loaded(id, report, updating: true)
    } else {
      content = .loading(next.featureID)
    }
    question = next
    guard running == nil else {
      isStale = true
      return
    }
    isStale = false
    running = Task { [weak self] in await self?.readUntilCurrent() }
  }

  private func readUntilCurrent() async {
    while let question {
      isStale = false
      let result = await read(question.project, question.featureID)
      if isStale { continue }
      content =
        switch result {
        case .report(let report): .loaded(question.featureID, report, updating: false)
        case .failed(let failure): .failed(question.featureID, failure)
        }
      break
    }
    running = nil
  }
}

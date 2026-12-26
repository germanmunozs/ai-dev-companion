import Foundation

/// One artifact of a feature as `ai-dev watch` reports it, verbatim. Its size and time are not read.
public struct ArtifactStatus: Sendable, Equatable {
  public var name: String
  public var status: String

  public init(name: String, status: String) {
    self.name = name
    self.status = status
  }
}

/// One feature of a project (spec 006 data-model.md, *ProjectFeature*).
public struct ProjectFeature: Sendable, Equatable {
  /// ai-dev's id, verbatim.
  public var id: String
  public var state: FeatureState
  public var next: NextStepReport
  public var artifacts: [ArtifactStatus]

  public init(
    id: String, state: FeatureState, next: NextStepReport, artifacts: [ArtifactStatus] = []
  ) {
    self.id = id
    self.state = state
    self.next = next
    self.artifacts = artifacts
  }

  /// ai-dev cannot give this feature's workflow state (spec 006 research P4).
  public var isUnreadable: Bool {
    switch state {
    case .stateReported: false
    case .featureUnknown, .stateInvalid: true
    }
  }
}

/// Everything NEO knows about a project, from one `ai-dev watch` (spec 006 data-model.md,
/// *ProjectSnapshot*).
public struct ProjectSnapshot: Sendable, Equatable {
  /// In ai-dev's order: by the UTF-8 bytes of the id. Ids are unique.
  public private(set) var features: [ProjectFeature]
  public var setup: SetupReport
  public var environment: EnvironmentReport

  /// Nil when two features have the same id. Ids are compared as ai-dev compares them, byte by byte:
  /// Swift's `==` also joins ids that differ only in how an accent is written.
  public init?(
    features: [ProjectFeature], setup: SetupReport, environment: EnvironmentReport
  ) {
    guard Set(features.map { Data($0.id.utf8) }).count == features.count else { return nil }
    self.features = features
    self.setup = setup
    self.environment = environment
  }

  /// The feature with this id. An id typed by hand may write an accent in another way than the
  /// folder's name, so it matches when no id has exactly its bytes.
  public func feature(_ id: String) -> ProjectFeature? {
    index(of: id).map { features[$0] } ?? features.first { $0.id == id }
  }

  private func index(of id: String) -> Int? {
    features.firstIndex { $0.id.utf8.elementsEqual(id.utf8) }
  }

  /// Adds a feature in ai-dev's order, or replaces the one with the same id.
  mutating func insert(_ feature: ProjectFeature) {
    if let index = index(of: feature.id) {
      features[index] = feature
      return
    }
    // Swift compares strings by Unicode canonical order, ai-dev by bytes (research P2).
    let position = features.firstIndex {
      feature.id.utf8.lexicographicallyPrecedes($0.id.utf8)
    }
    features.insert(feature, at: position ?? features.endIndex)
  }

  mutating func remove(_ id: String) {
    if let index = index(of: id) { features.remove(at: index) }
  }

  /// Changes one feature; false when the project does not have it.
  mutating func change(_ id: String, _ transform: (inout ProjectFeature) -> Void) -> Bool {
    guard let index = index(of: id) else { return false }
    transform(&features[index])
    return true
  }
}

extension ObservationResult {
  /// Interprets a completed `ai-dev watch --format json --once` (spec 006
  /// contracts/ai-dev-project-consumption.md, *Accepting a `--once` read*).
  public static func interpretOnce(exitCode: Int32, standardOutput: Data) -> ObservationResult {
    if exitCode == 2 { return .projectFailed(.exit2) }
    var lines = standardOutput.split(
      separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
    if lines.last?.isEmpty == true { lines.removeLast() }
    guard lines.count == 1, let event = WatchEvent.decode(line: Data(lines[0])) else {
      return .projectFailed(.unreadable)
    }
    switch (exitCode, event.kind) {
    case (0, .snapshot(let project)) where event.seq == 1: return .project(project)
    case (1, .watchStopped(_, let detail, _)): return .projectUnreadable(detail: detail)
    default: return .projectFailed(.unreadable)
    }
  }
}

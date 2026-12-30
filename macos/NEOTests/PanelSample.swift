import Foundation
import NEOCore
import Observation

@testable import NEO

/// Projects, guides and fixtures for the panel's tests (spec 006).
enum PanelSample {
  static let setup = SetupReport(
    outcome: .notConfigured, source: .builtIn, agents: [], roles: [], warnings: [], reasons: [])
  static let healthy = EnvironmentReport(
    ready: true, checks: [.init(id: "git-tool", name: "Git", failed: false)])

  static func project(_ features: [(String, WorkflowState)]) -> ProjectSnapshot {
    project(
      features.map { id, state in
        ProjectFeature(
          id: id, state: .stateReported(state),
          next: NextStepReport(
            featureID: id, outcome: .stepRecommended(state: state, activity: "do \(state.token)")))
      })
  }

  static func project(_ features: [ProjectFeature]) -> ProjectSnapshot {
    ProjectSnapshot(features: features, setup: setup, environment: healthy)!
  }

  static func project(setup: SetupReport = setup, environment: EnvironmentReport = healthy)
    -> ProjectSnapshot
  {
    ProjectSnapshot(features: [], setup: setup, environment: environment)!
  }

  /// The cases of one command in both fixture folders, with their exit code and output.
  static func cases(_ command: String) throws -> [(name: String, exitCode: Int32, output: Data)] {
    try ["ai-dev/v0.7.0/", "fake-ai-dev/synthetic/"].flatMap {
      try FileManager.default.contentsOfDirectory(
        at: fixtures.appending(path: $0 + command), includingPropertiesForKeys: nil)
    }
    .filter { $0.hasDirectoryPath }
    .sorted { $0.path < $1.path }
    .map { url in
      let exit = try String(contentsOf: url.appending(path: "exit"), encoding: .utf8)
      return (
        url.lastPathComponent, Int32(exit.trimmingCharacters(in: .whitespacesAndNewlines))!,
        try Data(contentsOf: url.appending(path: "stdout"))
      )
    }
  }

  /// The project in the first line of a `watch` case, such as `fake-ai-dev/synthetic/watch/x`.
  static func watched(_ path: String) throws -> ProjectSnapshot? {
    let output = try Data(contentsOf: fixtures.appending(path: path).appending(path: "stdout"))
    guard let line = output.split(separator: UInt8(ascii: "\n")).first,
      case .snapshot(let project) = WatchEvent.decode(line: Data(line))?.kind
    else { return nil }
    return project
  }

  static func guide(_ id: String, _ statement: String) -> GuideReport {
    GuideReport(featureID: id, outcome: .featureUnknown, templates: [], statement: statement)
  }

  /// `fixtures/`; this file is `macos/NEOTests/PanelSample.swift`.
  static let fixtures = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "fixtures")

  /// The `workflow guide` cases of both fixture folders.
  static func guideCases() throws -> [URL] {
    try ["ai-dev/v0.7.0/workflow-guide", "fake-ai-dev/synthetic/workflow-guide"].flatMap {
      try FileManager.default.contentsOfDirectory(
        at: fixtures.appending(path: $0), includingPropertiesForKeys: nil)
    }
    .filter { $0.hasDirectoryPath }
    .sorted { $0.path < $1.path }
  }

  /// What a guide case gives, and the id it asks for.
  static func read(_ guideCase: URL) throws -> (id: String, result: ReadResult<GuideReport>) {
    func text(_ file: String) throws -> String {
      try String(contentsOf: guideCase.appending(path: file), encoding: .utf8)
    }
    let id = String(try text("argv").dropLast().split(separator: "\n").last!)
    let exitCode = Int32(try text("exit").trimmingCharacters(in: .whitespacesAndNewlines))!
    return (
      id,
      GuideReport.interpret(
        exitCode: exitCode,
        standardOutput: try Data(contentsOf: guideCase.appending(path: "stdout")), requestedID: id)
    )
  }
}

/// A guide service the test drives.
@MainActor
@Observable
final class FakeGuide: GuideService {
  var content: GuideContent = .nothing
  @ObservationIgnored private(set) var isShown = false
  @ObservationIgnored private(set) var refreshes = 0

  func show() { isShown = true }
  func hide() { isShown = false }
  func refresh() { refreshes += 1 }
}

/// Records what the menu asks of the panel.
@MainActor
final class FakePanel: PanelCommands {
  private(set) var calls: [String] = []

  /// False as if a dialog were open.
  var canShow = true
  private(set) var isOpen = false
  var isDialogOpen = false
  private(set) var openings = 0

  func open() { calls.append("open") }

  func show(_ tab: PanelTab) -> Bool {
    calls.append("show \(tab)")
    guard canShow else { return false }
    if !isOpen { openings += 1 }
    isOpen = true
    return true
  }

  func close() { isOpen = false }

  func refreshGuide() { calls.append("refreshGuide") }
}

/// A hot key the test controls: it refuses the combinations in `refused`.
@MainActor
final class FakeHotKey: PanelHotKeyRegistering {
  var refused: [PanelShortcut] = []
  private(set) var calls: [String] = []

  func register(_ shortcut: PanelShortcut) -> Bool {
    calls.append("register \(shortcut.display)")
    return !refused.contains(shortcut)
  }

  func unregister() { calls.append("unregister") }
}

final class FakeShortcutPreferences: ShortcutPreferences, @unchecked Sendable {
  private(set) var panelShortcut: PanelShortcut?

  init(_ shortcut: PanelShortcut?) { panelShortcut = shortcut }

  func setPanelShortcut(_ shortcut: PanelShortcut?) { panelShortcut = shortcut }
}

/// A shortcut dialog whose use is scripted by `body`.
@MainActor
final class FakeShortcutDialog: ShortcutDialogPresenting {
  var body: (PanelShortcut?, (PanelShortcut) -> Bool) -> Void = { _, _ in }

  func recordShortcut(current: PanelShortcut?, use: (PanelShortcut) -> Bool) { body(current, use) }
}

/// A `ShortcutViewModel` on fakes.
@MainActor
struct ShortcutRig {
  let panelRig = PanelRig()
  let hotKey = FakeHotKey()
  let dialog = FakeShortcutDialog()
  let preferences: FakeShortcutPreferences
  let shortcut: ShortcutViewModel

  init(stored: PanelShortcut? = nil) {
    preferences = FakeShortcutPreferences(stored)
    shortcut = ShortcutViewModel(
      preferences: preferences, hotKey: hotKey, dialog: dialog, panel: panelRig.panel)
  }
}

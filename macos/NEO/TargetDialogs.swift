import AppKit
import NEOCore

/// The dialogs of NEO's menu (research R6, FR-022, contracts/ui-surface.md *Menu*). NEO is active
/// only while a dialog is open; the previously active app gets focus back when it closes (FR-006 as
/// amended).
@MainActor
struct TargetDialogs {
  let settings: ObservationSettings
  let refresher: StatusRefresher
  var bundle: Bundle = .main

  private var text: StatusText { StatusText(bundle: bundle) }

  /// "Choose Project…": the system folder picker, one directory.
  func chooseProject() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.allowsMultipleSelection = false
    panel.canCreateDirectories = false
    panel.prompt = text.localized("dialog.choose")
    if let current = settings.target.projectPath, !current.isEmpty {
      panel.directoryURL = URL(fileURLWithPath: current, isDirectory: true)
    }
    let response = whileActive { panel.runModal() }
    guard response == .OK, let url = panel.url else { return }
    refresher.updateTarget(
      projectPath: url.path, featureID: settings.target.featureID ?? "")
  }

  /// "Feature…": a text field prefilled with the current id. OK saves the text exactly as typed;
  /// Cancel keeps the current id.
  func chooseFeature() {
    let alert = NSAlert()
    alert.messageText = text.localized("dialog.feature.title")
    alert.informativeText = text.localized("dialog.feature.message")
    alert.addButton(withTitle: text.localized("dialog.ok"))
    alert.addButton(withTitle: text.localized("dialog.cancel"))
    let field = NSTextField(string: settings.target.featureID ?? "")
    field.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
    field.setAccessibilityLabel(text.localized("dialog.feature.title"))
    alert.accessoryView = field
    alert.window.initialFirstResponder = field
    let response = whileActive { alert.runModal() }
    guard response == .alertFirstButtonReturn else { return }
    refresher.updateTarget(
      projectPath: settings.target.projectPath ?? "", featureID: field.stringValue)
  }

  /// "Set ai-dev Path…": the system file picker, one file, aliases resolved (spec 002 research W8).
  /// Returns the chosen absolute path, or nil when cancelled.
  func chooseAIDev() -> String? {
    let panel = NSOpenPanel()
    panel.title = text.localized("dialog.chooseAIDev.title")
    panel.prompt = text.localized("dialog.use")
    panel.canChooseFiles = true
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    panel.canCreateDirectories = false
    panel.resolvesAliases = true
    if let current = settings.manualAIDevPath {
      panel.directoryURL = URL(fileURLWithPath: current).deletingLastPathComponent()
    }
    let response = whileActive { panel.runModal() }
    guard response == .OK, let url = panel.url else { return nil }
    return url.path
  }

  /// Activates NEO for the dialog, then gives focus back to the app that had it.
  private func whileActive<Result>(_ body: () -> Result) -> Result {
    let previous = NSWorkspace.shared.frontmostApplication
    NSApplication.shared.activate()
    defer {
      if let previous, previous != NSRunningApplication.current {
        previous.activate()
      }
    }
    return body()
  }
}

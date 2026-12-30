import AppKit
import NEOCore

/// The dialogs of NEO's menu (research R6, FR-022, contracts/ui-surface.md *Menu*). NEO is active
/// only while a dialog is open; the previously active app gets focus back when it closes (FR-006 as
/// amended). Each dialog only returns the choice; `MenuViewModel` decides what to do with it (spec
/// 003 research M6).
@MainActor
struct TargetDialogs: TargetDialogPresenting {
  var bundle: Bundle = .main

  private var text: StatusText { StatusText(bundle: bundle) }

  /// "Choose Project…": the system folder picker, one directory. Returns the chosen absolute path, or
  /// nil when cancelled.
  func chooseProject(current: String?) -> String? {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.allowsMultipleSelection = false
    panel.canCreateDirectories = false
    panel.prompt = text.localized("dialog.choose")
    if let current, !current.isEmpty {
      panel.directoryURL = URL(fileURLWithPath: current, isDirectory: true)
    }
    let response = Self.whileActive { panel.runModal() }
    guard response == .OK, let url = panel.url else { return nil }
    return url.path
  }

  /// "Feature…": a text field prefilled with the current id. OK returns the text exactly as typed;
  /// Cancel returns nil, which keeps the current id.
  func chooseFeature(current: String) -> String? {
    let alert = NSAlert()
    alert.messageText = text.localized("dialog.feature.title")
    alert.informativeText = text.localized("dialog.feature.message")
    alert.addButton(withTitle: text.localized("dialog.ok"))
    alert.addButton(withTitle: text.localized("dialog.cancel"))
    let field = NSTextField(string: current)
    field.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
    field.setAccessibilityLabel(text.localized("dialog.feature.title"))
    alert.accessoryView = field
    alert.window.initialFirstResponder = field
    let response = Self.whileActive { alert.runModal() }
    guard response == .alertFirstButtonReturn else { return nil }
    return field.stringValue
  }

  /// "Set ai-dev Path…": the system file picker, one file, aliases resolved (spec 002 research W8).
  /// Returns the chosen absolute path, or nil when cancelled.
  func chooseAIDev(current: String?) -> String? {
    let panel = NSOpenPanel()
    panel.title = text.localized("dialog.chooseAIDev.title")
    panel.prompt = text.localized("dialog.use")
    panel.canChooseFiles = true
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    panel.canCreateDirectories = false
    panel.resolvesAliases = true
    if let current {
      panel.directoryURL = URL(fileURLWithPath: current).deletingLastPathComponent()
    }
    let response = Self.whileActive { panel.runModal() }
    guard response == .OK, let url = panel.url else { return nil }
    return url.path
  }

  /// Activates NEO for the dialog, then gives focus back to the app that had it.
  static func whileActive<Result>(_ body: () -> Result) -> Result {
    let previous = NSWorkspace.shared.frontmostApplication
    NSApplication.shared.activate()
    defer {
      if let previous, previous != NSRunningApplication.current {
        // A decision or the approver can still be open under this dialog (spec 008 H1).
        DialogWindow.inFront?.takeKeyboardWhenNEOLeaves()
        previous.activate()
      }
    }
    return body()
  }
}

import Foundation
import NEOCore
import Observation

/// What the ViewModels need from the observation service (spec 003 research M1, M13): its snapshot,
/// which Observation tracks, and the requests the user can make.
@MainActor
protocol ObservationService: AnyObject, Observable {
  var snapshot: ObservationSnapshot { get }
  func requestRefresh()
  func updateTarget(projectPath: String, featureID: String)
  func updateAIDevPath(_ path: String?)
}

/// The displays, as plain values (research M3). A view adapter reads them from AppKit.
@MainActor
protocol ScreenProviding {
  func screens() -> [ScreenDescriptor]
}

/// The menu's dialogs (research M6). Each one is modal and returns nil when cancelled.
@MainActor
protocol TargetDialogPresenting {
  /// The chosen project folder, as an absolute path.
  func chooseProject(current: String?) -> String?
  /// The feature id exactly as typed.
  func chooseFeature(current: String) -> String?
  /// The chosen ai-dev executable, as an absolute path.
  func chooseAIDev(current: String?) -> String?
}

/// The dialog that records the panel's shortcut (spec 006 US5).
@MainActor
protocol ShortcutDialogPresenting {
  /// Modal. `use` is called for each combination accepted with OK; while it returns false, the dialog
  /// says that it was refused and stays open.
  func recordShortcut(current: PanelShortcut?, use: (PanelShortcut) -> Bool)
}

/// The system's global hot key (spec 006 research P9).
@MainActor
protocol PanelHotKeyRegistering: AnyObject {
  /// Replaces the registered one. False when the system refuses it, and then the previous one stays.
  func register(_ shortcut: PanelShortcut) -> Bool
  func unregister()
}

/// What the panel needs from the guide's reader (spec 006 research P5). Hidden, it reads nothing.
@MainActor
protocol GuideService: AnyObject, Observable {
  var content: GuideContent { get }
  func show()
  func hide()
  func refresh()
}

/// What the menu asks of the panel (spec 006).
@MainActor
protocol PanelCommands: AnyObject {
  func open()
  /// Reads the guide again, if it is shown.
  func refreshGuide()
}

/// Effects only AppKit can produce (research M6).
@MainActor
protocol AppEffects {
  func open(_ url: URL)
  /// Replaces the pasteboard's content with this plain text.
  func copy(_ text: String)
  func quit()
}

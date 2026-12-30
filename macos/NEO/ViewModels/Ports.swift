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

/// Runs a decision a person confirmed (spec 008 research H4 and H5).
@MainActor
protocol DecisionRunning: AnyObject {
  /// Once, exactly this command.
  func run(_ command: GateCommand, project: String) async -> GateRun
  /// Ends after a reading that started later.
  func readAgain() async
}

/// The decision's dialog, as the panel sees it. Opening it runs nothing.
@MainActor
protocol DecisionPresenting: AnyObject {
  /// False when another one is open. `onClose` is called once, when the dialog closes.
  func open(_ decision: Decision, onClose: @escaping () -> Void) -> Bool
}

/// The dialog for the approver of the project, as the menu sees it.
@MainActor
protocol ApproverPresenting: AnyObject {
  /// False without a project, or when it is already open. `onClose` is called once, when it closes.
  func open(onClose: @escaping () -> Void) -> Bool
}

/// A dialog in a window of its own (spec 008 research H1).
@MainActor
protocol DialogModel: AnyObject, Observable {
  var isOpen: Bool { get }
  /// It cannot be closed now.
  var isRunning: Bool { get }
  var title: String { get }
  func close()
}

/// What the menu asks of the panel (spec 006).
@MainActor
protocol PanelCommands: AnyObject {
  func open()
  /// Opens on this tab, or changes the tab of an open panel; false when it cannot be on screen.
  func show(_ tab: PanelTab) -> Bool
  var isOpen: Bool { get }
  /// One of NEO's dialogs is open, and the panel hidden.
  var isDialogOpen: Bool { get }
  /// How many times it has opened.
  var openings: Int { get }
  /// Reads the guide again, if it is shown.
  func refreshGuide()
}

/// Whether macOS lets NEO show notifications.
enum NotificationPermission: Sendable, Equatable {
  case notAsked
  case allowed
  case denied
}

/// A notification that is still in Notification Center.
struct DeliveredNotification: Sendable, Equatable {
  var id: String
  var subject: NotificationSubject
}

/// macOS's notifications (spec 007 research N5). They are plain text, without sound, buttons or text
/// fields.
@MainActor
protocol NotificationCenterPort: AnyObject {
  /// Called with what the clicked notification is about, nil when it cannot be read. It returns whether NEO
  /// has the panel or a dialog open, whose end gives the keyboard back.
  var onClick: ((NotificationSubject?) -> Bool)? { get set }
  func permission() async -> NotificationPermission
  /// Lets macOS ask the user, once. An error counts as `denied`: macOS can refuse without asking.
  func requestPermission() async -> NotificationPermission
  func send(id: String, title: String, body: String, subject: NotificationSubject) async
  func delivered() async -> [DeliveredNotification]
  func remove(ids: [String]) async
}

/// Effects only AppKit can produce (research M6).
@MainActor
protocol AppEffects {
  func open(_ url: URL)
  /// Replaces the pasteboard's content with this plain text.
  func copy(_ text: String)
  func quit()
}

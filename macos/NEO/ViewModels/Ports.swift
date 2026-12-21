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

/// Effects only AppKit can produce (research M6).
@MainActor
protocol AppEffects {
  func open(_ url: URL)
  func quit()
}

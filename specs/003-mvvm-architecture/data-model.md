# Data Model: MVVM Architecture of the macOS App (spec 003)

All types live in the app target (`macos/NEO/`). Domain types (`NEOStatus`, `UpdateMode`, `AIDevInUse`,
`ObservationTarget`, `Placement`, `ScreenDescriptor`) come unchanged from `NEOCore`. The folder of each
type is given because G8 checks it (research M8).

## Model (`Model/`)

### ObservationSnapshot *(new, value)*

What the observation service publishes. `Equatable`, `Sendable`.

| Field | Type | Meaning | Initial value |
|---|---|---|---|
| `status` | `NEOStatus` | The last published status (state and reason). | `.initial` |
| `mode` | `UpdateMode` | How NEO learns about changes now. | `.off` |
| `inUse` | `AIDevInUse?` | The ai-dev in use, as the live updater last reported it. | `nil` |
| `target` | `ObservationTarget` | The project and feature being watched. | The stored target, read at `init` |
| `publishCount` | `Int` | Grows by 1 on each published status, even an equal one (research M14). | `0` |

**Updates.** The fields change only at the points where v0.1.0 changed its stored values:
- `status` and `publishCount` on each publish (a live observation, or a poll that was not discarded);
- `mode` and `inUse` on each `LiveUpdate`;
- `target` in `updateTarget`.

### ObservationPreferences *(new protocol)* / ObservationSettings *(existing, conforms)*

`Sendable`. Members: `target`, `manualAIDevPath`, `setProjectPath(_:)`, `setFeatureID(_:)` and
`setManualAIDevPath(_:)`. Keys and behavior are unchanged: `observation.projectPath`,
`observation.featureID` and `aidev.manualPath`.

### StatusRefresher *(existing, changed)*

- `@MainActor @Observable`. Its one observable property is `private(set) var snapshot`.
- `init(preferences: any ObservationPreferences, observe:, live:, applyAIDevPath:, events: (any SystemEventSource)?, pollInterval:)`.
- **Kept**: `start()`, `stop()`, `startLive()`, `timerTick()`, `handleWake()`, `requestRefresh()`,
  `updateTarget(projectPath:featureID:)`, `updateAIDevPath(_:)` and `waitUntilIdle()`. Their behavior
  does not change (FR-023).
- **Removed**: `status`, `mode`, `inUse` and `onStatus` (now `snapshot`); the `NSWorkspace` wake
  observer (now the `.wake` events); `import AppKit`.

It conforms to `ObservationService` (below) through an extension in
`ViewModels/StatusRefresher+ObservationService.swift`; nothing in `Model/` names a ViewModel type
(research M13).

### SystemEvent / SystemEventSource *(new)*

- `enum SystemEvent: Sendable { case wake, screensChanged }`.
- `protocol SystemEventSource: Sendable { func events() -> AsyncStream<SystemEvent> }`. Each call gives
  its caller a new stream.

### Moved here unchanged

`LiveUpdating`, `AppEnvironment`, `Log` and the pure `SingleInstance` rule (`Instance`,
`shouldQuit(own:others:)`).

## ViewModel (`ViewModels/`)

### ObservationService *(new protocol)*

`@MainActor protocol ObservationService: AnyObject, Observable`. Members: `snapshot`,
`requestRefresh()`, `updateTarget(projectPath:featureID:)` and `updateAIDevPath(_:)`.
`StatusRefresher` conforms, and the tests use a fake.

### NEOViewModel *(new, `@MainActor @Observable`)*

| Member | Kind | Source / rule |
|---|---|---|
| `faceState` | computed `NEOState` | `service.snapshot.status.state` |
| `placement` | stored `Placement?` | Set by `refreshPlacement()` from `NotchLayout.placement(for: screens.screens())`. |
| `placementRevision` | stored `Int` | Grows by 1 on each `refreshPlacement()`, an equal placement included; the window applies each one (research M15). |
| `accessibilityLabel` | computed `String` | `StatusText.localized("accessibility.label")` ("NEO") |
| `accessibilityValue` | computed `String` | `StatusText.full(snapshot.status)`, never cut |
| `statusRevision` | computed `Int` | `snapshot.publishCount`; the bridge posts `valueChanged` when it changes (research M2, M14). |
| `mode` | computed `UpdateMode` | `snapshot.mode` |
| `inUse` | computed `AIDevInUse?` | `snapshot.inUse` |
| `refreshPlacement()` | intent | Reads the screens and sets `placement` (nil when there is no placement). It logs the result, "Placed NEO …" or "No placement for … screen(s); NEO hidden" (category `layout`), as v0.1.0's controller did. |
| `screensChanged()` | intent | Coalesces bursts: it cancels the pending relayout and calls `refreshPlacement()` after `relayoutDelay` (200 ms). |
| `start()` / `stop()` | lifecycle | `start()` calls `refreshPlacement()` at once, which is how NEO appears with the initial face. Then both consume the `SystemEventSource` events (`.wake` and `.screensChanged` both call `screensChanged()`) and follow the snapshot. When a snapshot arrives with `placement == nil`, `refreshPlacement()` is called. |

Dependencies: `any ObservationService`, `any ScreenProviding`, `any SystemEventSource`, `StatusText`.

### MenuViewModel *(new, `@MainActor @Observable`)*

- `entries: [MenuEntry]` is computed when the menu opens, from `service.snapshot` and
  `preferences.manualAIDevPath`.
- `perform(_ intent: MenuIntent)` runs an intent (below).
- `static let installPage` is the fixed URL
  `https://github.com/germanmunozs/ai-dev#installation-and-requirements`.
- `static func offersInstall(status:mode:) -> Bool` follows v0.1.0's rule: `unsupported` mode, or
  *Unknown* for `aiDevNotFound`, `aiDevTooOld`, `aiDevVersionUnreadable` or `manualAIDevUnusable`.

Dependencies: `any ObservationService`, `any ObservationPreferences`, `any TargetDialogPresenting`,
`any AppEffects`, `StatusText`.

**Entry order**. This is exactly v0.1.0's order; `(d)` marks a disabled item.

1. The status line, cut to 60 characters (d).
2. Refresh Now → `.refresh`.
3. —
4. Choose Project… → `.chooseProject`.
5. The project line: the path made single-line and cut to 60 characters, or "No project chosen" (d).
6. Feature… → `.chooseFeature`.
7. —
8. The ai-dev line (d).
9. The mode line, never cut (d).
10. Set ai-dev Path… → `.setAIDevPath`.
11. Use Automatic Search → `.useAutomaticSearch`, only when a manual path is set.
12. Install or Update ai-dev… → `.openInstallPage`, only when `offersInstall`.
13. —
14. Quit NEO → `.quit`.

### MenuEntry, MenuItem, MenuIntent *(new values)*

- `enum MenuEntry: Equatable { case item(MenuItem), separator }`.
- `struct MenuItem: Equatable { title: String; intent: MenuIntent? }`, with a computed
  `isEnabled == (intent != nil)`, so the two can never disagree.
- `enum MenuIntent: Equatable, CaseIterable { refresh, chooseProject, chooseFeature, setAIDevPath, useAutomaticSearch, openInstallPage, quit }`.
  The enum has no case that approves or abandons a feature (FR-014).

**What each intent does**. Each one makes the same calls v0.1.0 made.

| Intent | Calls |
|---|---|
| `refresh` | `service.requestRefresh()` |
| `chooseProject` | `dialogs.chooseProject(current: target.projectPath)`. If a path comes back: `service.updateTarget(projectPath: path, featureID: target.featureID ?? "")`. |
| `chooseFeature` | `dialogs.chooseFeature(current: target.featureID ?? "")`. If text comes back: `service.updateTarget(projectPath: target.projectPath ?? "", featureID: text)`, with the text exactly as typed. |
| `setAIDevPath` | `dialogs.chooseAIDev(current: preferences.manualAIDevPath)`. If a path comes back: `service.updateAIDevPath(path)`. |
| `useAutomaticSearch` | `service.updateAIDevPath(nil)` |
| `openInstallPage` | `effects.open(MenuViewModel.installPage)` |
| `quit` | `effects.quit()` |

A cancelled dialog (`nil`) calls nothing.

### Effect protocols *(new)*

- `@MainActor protocol TargetDialogPresenting` declares `chooseProject(current: String?) -> String?`,
  `chooseFeature(current: String) -> String?` and `chooseAIDev(current: String?) -> String?`.
- `@MainActor protocol AppEffects` declares `open(_ url: URL)` and `quit()`.
- `@MainActor protocol ScreenProviding` declares `screens() -> [ScreenDescriptor]`.

### Moved here unchanged

`StatusText` (it uses `PlainText` from `NEOCore`).

## View (`Views/`)

| Type | Role after the change |
|---|---|
| `NEOFaceView` | Reads `NEOViewModel.placement` and `faceState`. `NotchViewModel` is removed. |
| `NEOHostingView` | Accessibility comes from `NEOViewModel`: the label and value, and `valueChanged` posted on `statusRevision` through `postValueChanged`, a closure that defaults to `NSAccessibility.post(element:notification:)` so tests can count the posts. It builds the menu from `MenuViewModel.entries` through `StatusMenu`. `statusValue` and `makeMenu` are removed. |
| `NotchWindowController` | Observes `placement` and `placementRevision`, then sets the frame and orders the panel in or out (research M15). Its notification observers are removed. |
| `NotchPanel` | Unchanged. |
| `StatusMenu` | `makeMenu(entries:perform:) -> NSMenu`. `ClosureMenuItem` stays. |
| `TargetDialogs` | Implements `TargetDialogPresenting`. It keeps `whileActive` and no longer knows the service or the preferences. |
| `ScreenReader` | Implements `ScreenProviding`. |
| `SystemEventsAdapter` *(new)* | Implements `SystemEventSource` from `NSWorkspace` and `NSApplication` notifications. |
| `AppKitEffects` *(new)* | Implements `AppEffects` with `NSWorkspace.shared.open` and `NSApplication.shared.terminate`. |
| `observeChanges(_:read:onChange:)` *(new helper)* | Re-registering `withObservationTracking` (research M2), stopped by the `ObservationLoop` it returns. |

## Composition root (`App/`)

`NEOApp` and `AppDelegate`, plus `SingleInstance.shouldQuitAtLaunch()`, the part that reads
`NSRunningApplication`.

`AppDelegate` keeps its launch and stop sequence:
1. Test-host check.
2. Single-instance check.
3. The window shows `.initial` at once, through `NEOViewModel.start()`.
4. The stored manual path goes to the client before the first observation.
5. `start()`.
6. On termination, `refresher.stop()` and then `ChildProcessRegistry.shared.terminateAll()`.

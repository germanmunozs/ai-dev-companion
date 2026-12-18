# Research: MVVM Architecture of the macOS App (spec 003)

Decisions taken while planning spec 003. Each one implements [ADR-007](../../docs/architecture/adr-007-mvvm-app-architecture.md)
without changing what the user sees (FR-001, FR-002). The starting point is `dev` at `1b97e7b`, which is
the same app code as v0.1.0.

## M1. How the observation service publishes its snapshot

- **Decision**: `StatusRefresher` becomes an `@Observable` class with one observable property,
  `snapshot: ObservationSnapshot`. Its internal bookkeeping (`running`, `pending`, tasks, counters) is
  `@ObservationIgnored`. `NEOViewModel` keeps a reference to the service behind a protocol and
  *derives* its presentation values from `service.snapshot` with computed properties. The status
  callback `onStatus` and the stored `status`, `mode` and `inUse` disappear.
- **Rationale**: Observation tracking is transitive. A SwiftUI view or a `withObservationTracking`
  block that reads `viewModel.faceState` also tracks `service.snapshot`, so there is one copy of the
  data (SC-005), no callback (FR-007), and no extra task hop, which keeps the timing identical (FR-002).
  The Observation framework is part of the standard library, not SwiftUI, so the Model stays free of
  AppKit and SwiftUI (FR-019).
- **Alternatives considered**:
  - An `AsyncStream<ObservationSnapshot>`: it adds a task hop per update and a second copy in the
    ViewModel, and it is harder to test synchronously.
  - A delegate or sink protocol: it is the `onStatus` callback under another name.
  - The `Observations` async sequence: it needs macOS 26, and NEO supports macOS 14.

## M2. How AppKit code reacts to ViewModel changes

- **Decision**: SwiftUI (`NEOFaceView`) reads the ViewModel directly. The AppKit bridge
  (`NotchWindowController`, `NEOHostingView`) uses a small helper, `observeChanges(_:read:onChange:)`. It is not
  named `observe`, which `NSObject` already has for key-value observing. The helper
  wraps `withObservationTracking`, registers again after each change, and runs the change on the main
  actor. It lives in `Views/`.
- **Rationale**: `withObservationTracking` is available from macOS 14, and the helper is the only
  place that re-registers.
- **Accessibility notification**: v0.1.0 posted `valueChanged` every time a status was published,
  even an identical one. The bridge now posts it each time the published accessibility value is
  *assigned*: `statusRevision` is the snapshot's publish counter (M14), and the bridge observes it. This keeps the v0.1.0 behavior exactly and pins it in
  `AccessibilityTests`.

## M3. Where the placement lives and how screen changes arrive

- **Decision**:
  - `NEOViewModel` stores `placement: Placement?` and has an intent `refreshPlacement()`. The intent
    reads the displays through a `ScreenProviding` protocol and computes the placement with
    `NotchLayout.placement(for:)`.
  - `ScreenReader` (a view) implements `ScreenProviding`.
  - The 200 ms coalescing of bursts of screen notifications (`relayoutDelay`) moves into the
    ViewModel, as `screensChanged()`. Its timing logic can then be tested.
  - On each new snapshot, if the placement is still nil, the ViewModel calls `refreshPlacement()`.
    v0.1.0 did the same in `show(_:)`.
  - `NotchWindowController` observes `placement` and only sets the panel frame or orders the panel out.
- **Rationale**: Placement is presentation state (ADR-007), and the `NotchLayout` call is pure. The
  controller keeps only the AppKit effects.
- **Alternative considered**: keeping the placement in the controller. That leaves state in a view,
  which goes against FR-006.

## M4. System events (wake, screen changes)

- **Decision**:
  - One AppKit adapter, `SystemEventsAdapter` in `Views/`, observes
    `NSWorkspace.didWakeNotification` and `NSApplication.didChangeScreenParametersNotification`.
  - It implements `SystemEventSource` (in `Model/`): `func events() -> AsyncStream<SystemEvent>`, with
    `SystemEvent` being `.wake` or `.screensChanged`. Each call returns a new stream, so the refresher
    and the ViewModel each get their own.
  - `StatusRefresher` consumes `.wake` and calls its existing `handleWake()`.
  - `NEOViewModel` consumes both events and calls `screensChanged()`. v0.1.0 also relaid out after a
    wake.
  - The `AppKit` import leaves `StatusRefresher`.
- **Rationale**: FR-025, ADR-007 (*Platform events and effects*). Observers registered on the main
  queue already ran in a later run-loop turn, so the extra main-actor hop does not change any timing
  a user can see.
- **Alternative considered**: two adapters, one per event. That doubles the code for no gain.

## M5. Menu as data

- **Decision**: `MenuViewModel.entries` returns `[MenuEntry]`. A `MenuEntry` is either `.separator` or
  `.item(MenuItem)`. A `MenuItem` has a `title: String` and an `intent: MenuIntent?`; `isEnabled` is computed as
  `intent != nil`.
  - `MenuIntent` is the closed set `refresh`, `chooseProject`, `chooseFeature`, `setAIDevPath`,
    `useAutomaticSearch`, `openInstallPage` and `quit`.
  - `MenuViewModel.perform(_:)` runs an intent.
  - `StatusMenu.makeMenu(entries:perform:)` only creates `NSMenuItem`s and sets
    `autoenablesItems = false`.
  - `offersInstall`, `installPage`, the 60-character cut and the order of the lines move from
    `StatusMenu` into `MenuViewModel`.
- **Rationale**: FR-010 to FR-013. Approve and Abandon cannot be expressed, because they are not in
  the enum (FR-014).
- **Alternative considered**: one closure per item. It cannot be compared in tests and does not form
  a closed set.

## M6. Dialogs and platform effects

- **Decision**:
  - The ViewModels call two protocols declared in `ViewModels/`:
    - `TargetDialogPresenting`, with `chooseProject(current:) -> String?`,
      `chooseFeature(current:) -> String?` and `chooseAIDev(current:) -> String?`. These are modal and
      synchronous on the main actor, as in v0.1.0.
    - `AppEffects`, with `open(_ url: URL)` and `quit()`.
  - `TargetDialogs` and `AppKitEffects` (in `Views/`) implement them.
  - `TargetDialogs` keeps `whileActive` (FR-017) and loses its `settings` and `refresher` members.
  - The intents read the current values from the preferences and call the service. For example,
    `chooseProject` keeps the current feature id, exactly as v0.1.0 did.
- **Rationale**: FR-015 to FR-018. When ANP-5 adds confirmations, they go into the same place
  (ADR-007).

## M7. Preferences behind a protocol

- **Decision**:
  - `ObservationPreferences` is a `Sendable` protocol with `target`, `manualAIDevPath`,
    `setProjectPath(_:)`, `setFeatureID(_:)` and `setManualAIDevPath(_:)`.
  - The existing `ObservationSettings` struct conforms to it, with no change to keys or behavior.
  - The tests get an in-memory fake.
- **Rationale**: FR-024. It is the smallest change, so `ObservationSettingsTests` stays as it is.

## M13. Where `StatusRefresher` conforms to `ObservationService`

- **Decision**: `ObservationService` is declared in `ViewModels/Ports.swift`, and the conformance of
  `StatusRefresher` is declared in `ViewModels/StatusRefresher+ObservationService.swift`, an empty
  extension. Nothing in `Model/` names a ViewModel type.
- **Rationale**: the ViewModel adapts to the Model, and never the other way. Declaring the conformance
  in `Model/` would make the Model depend on a ViewModel type, against View → ViewModel → Model. G8
  cannot see that, because both folders are in the same module.
- **Alternative considered**: declaring the protocol in `Model/`. It describes what a ViewModel needs,
  so it belongs to the ViewModel layer.

## M14. A publish counter in the snapshot

- **Decision**: `ObservationSnapshot` has `publishCount: Int`. It starts at 0 and grows by 1 each time
  a status is published, and never for a mode or ai-dev change. `NEOViewModel.statusRevision` is
  `snapshot.publishCount`, and the bridge posts `valueChanged` when it changes.
- **Rationale**: an `@Observable` property does not notify when it is assigned a value equal to the
  one it has. This was checked on 2026-12-08 with Swift 6.4.2: an equal assignment gave 0
  notifications, a different one gave 1. v0.1.0 posts `valueChanged` for every published status,
  including a repeated one, and `StatusRefresherTests` checks two equal publishes. The counter makes
  every publish a different snapshot, so both stay as they are (FR-001, FR-003). It replaces M2's
  stored counter in the ViewModel, which could not have seen a repeated status.
- **Owner's decision** (2026-12-08): "Add a counter (Recommended)".
- **Alternative considered**: accept that a repeated status is not announced. That is a visible
  change in VoiceOver, which the spec forbids.

## M15. A relayout counter in NEOViewModel

- **Decision**:
  - `NEOViewModel` has `placementRevision: Int`, which grows by 1 on every `refreshPlacement()`.
  - `NotchWindowController` observes `placement` and `placementRevision` together, and applies the
    current placement each time either changes:
    - with a placement, it sets the frame and calls `orderFrontRegardless()`;
    - without one, it orders the panel out.
  - The placement log lines ("Placed NEO …", "No placement for … screen(s); NEO hidden") move to
    `refreshPlacement()`, which knows the screen count.
- **Rationale**: this follows from M14, since an equal value does not notify. v0.1.0 set the frame and
  ordered the panel in front on every relayout, even when the placement had not changed. An equal
  placement must therefore still reach the window.
- **Applied on 2026-12-08** as a direct consequence of the owner's M14 decision; it was reported to the
  owner in the phase 5 summary.

## M8. Source layout and how G8 knows each file's layer

- **Decision**: one folder per layer inside `macos/NEO/`. Every `.swift` file of the app target must
  be in one of them.

  | Folder | Layer | Import rule |
  |---|---|---|
  | `App/` | Composition root | Any import (the declared exception). |
  | `Model/` | Model (app part) | No AppKit, SwiftUI or Cocoa. |
  | `ViewModels/` | ViewModel | No AppKit, SwiftUI or Cocoa. |
  | `Views/` | View and AppKit adapters | No `AIDevClient`, and no mention of the app's Model service types. |

  - The forbidden Model types are `StatusRefresher`, `ObservationSettings`, `ObservationPreferences`,
    `LiveUpdater` and `LiveUpdating`.
  - `NEOKit/Sources/NEOCore` may import only `Foundation`.
  - The app target uses Xcode file-system-synchronized groups, so the folders need no project-file
    edits.
- **Rationale**: the folder makes the layer visible, and the gate needs no manifest that could go out
  of date. A file outside the four folders fails G8, so no file goes unclassified (spec edge case).
- **Alternatives considered**:
  - A comment in each file naming its layer: easy to forget or to get wrong.
  - A manifest file: a second list that has to be kept in sync.

## M9. The G8 gate

- **Decision**:
  - `scripts/check-architecture.sh [ROOT]` checks the rules of M8 under `ROOT` (default: the
    repository). Each violation prints `G8 FAIL: <file>:<line>: <rule>` and the script exits 1.
  - The import pattern catches the plain, attributed (`@preconcurrency`) and scoped
    (`import struct SwiftUI.Color`) forms.
  - `scripts/test-architecture-gate.sh` copies the sources into a temporary directory. For each rule it
    injects one deliberate violation and expects exit 1 with that rule's message. It also expects the
    clean copy to pass.
  - Each self-test case compares the checker's output on the modified copy with its output on the
    untouched copy. The case passes when a **new** line with its rule id appears. The self-test
    therefore does not depend on the real tree being clean; only `check-architecture.sh` on the real tree
    requires that.
  - `ci-gates.sh` runs G8 as "self-test, then the real tree", after G5/G6 and before G7.
- **Rationale**:
  - FR-020 and FR-021. The proof runs on every CI run, not only once.
  - The violations exist only in a temporary copy, so they never reach a commit.
  - The scripts use only `grep`, `find` and `bash`, like the other gates.

## M10. The composition root and the remaining app types

- **Decision**:
  - `App/NEOApp.swift` keeps `NEOApp`. `App/AppDelegate.swift` creates the preferences, client,
    live updater, refresher, adapters, both ViewModels and the window controller, connects them, and
    starts and stops them. It has no menu code and no presentation closures. The only closures left
    adapt `AIDevClient`'s `observe` and `setManualPath` to the refresher's initializer.
  - `SingleInstance.shouldQuitAtLaunch()`, the AppKit part that reads `NSRunningApplication`, moves
    to `App/`, which may import anything.
  - The pure rule (`SingleInstance.shouldQuit`), `AppEnvironment` and `Log` move to `Model/`, since
    they import only Foundation and `os`.
  - `StatusText` goes to `ViewModels/`. `PlainText` stays in `NEOCore`.
- **Rationale**: FR-026, and each file sits in the folder whose rule it meets.

## M11. Animation

- **Decision**: no change. v0.1.0 has no animation: the face is static and changes only when the
  state changes. FR-008 holds because the face is drawn from `faceState` alone.

## M12. Idle measurement and manual checks

- **Decision**:
  - Run `scripts/measure-idle.sh` with its defaults: 120 s warm-up, then 600 s sampled every 10 s.
    Use the same MacBook Pro M1 Pro and setup as ANP-10, with live updates on, and record the result
    in `evidence.md` next to v0.1.0's figures (0.027 % CPU, 24.5 MB).
  - Repeat these manual checks on the new build:
    - spec 001: **M3**, the clicks go through and NEO never becomes the active app; **M4**, Refresh
      Now and the 30 s poll; **M5**, ai-dev missing; **M8**, every menu item, dialogs, focus, VoiceOver,
      Spanish; **M9**, a single instance and a refresh on wake.
    - spec 002: **M10**, live changes; **M12**, kill and restart; **M13**, manual path; **M14**,
      install page; **M15**, no watch left after quitting; **M17**, the menu in Spanish.
  - M1, M2 (placement on real displays) and M7 (faces) are repeated too, because the placement code
    moves.
  - M6, M11 and M16, which compare projects, are not repeated. The refactor does not touch how ai-dev
    is called (G5/G6 still check it).
- **Rationale**: SC-003 and SC-007. Every surface that the refactor touches gets a check.

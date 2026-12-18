# Implementation Plan: MVVM Architecture of the macOS App

**Branch**: `feature/003-mvvm-architecture` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/003-mvvm-architecture/spec.md` (approved 2026-12-08), which
implements [ADR-007](../../docs/architecture/adr-007-mvvm-app-architecture.md).

**Approval**: The owner approved this plan as written on 2026-12-08 ("Sí, apruebo"), answering whether to
approve it and go on to `/speckit-tasks`. This is a declared, unauthenticated assertion.

## Summary

The app layer `macos/NEO/` is reorganized into **Model, ViewModel, View and composition root**, with one
folder per layer. No visible behavior changes. In outline:

- **Model**:
  - `StatusRefresher` keeps every rule it has. It stops holding state for the views and publishes one
    observable `ObservationSnapshot`.
  - The preferences go behind `ObservationPreferences`.
  - Wake and screen events reach the Model through an AppKit adapter.
- **ViewModels**:
  - `NEOViewModel` derives the face state, accessibility texts, mode and ai-dev in use from the
    snapshot, and owns the placement.
  - `MenuViewModel` turns the state into a list of menu entries with typed intents, and runs each
    intent through the service, the dialogs or the platform effects.
- **Views** only render the ViewModels and send intents.
- **`AppDelegate`** only creates and connects objects.
- **Gate G8** checks the import rules per folder. It proves itself on every run with deliberate
  violations made in a temporary copy.

Technical decisions: [research.md](research.md) (M1–M13). Types: [data-model.md](data-model.md). Rules and gate:
[contracts/architecture.md](contracts/architecture.md). Validation: [quickstart.md](quickstart.md).

## Technical Context

**Language/Version**: Swift 6, language mode 6, with strict concurrency, as in specs 001 and 002.

**Primary Dependencies**: AppKit, SwiftUI, Observation and Foundation; `NEOKit` (`NEOCore`,
`AIDevClient`); `os` for logging. **No new dependency.**

**Storage**: `UserDefaults`, domain `io.github.germanmunozs.neo`. Keys unchanged.

**Testing**: Swift Testing in `NEOTests`, hosted by NEO.app, with fakes for the service, preferences,
dialogs, effects, screens and system events; `NEOKit` tests unchanged. G8's self-test is a shell script.

**Target Platform**: macOS 14 or later, Apple Silicon and Intel.

**Project Type**: Desktop agent app (`LSUIElement`), plus a local Swift package.

**Performance Goals**: Idle use stays under 1 % CPU and 150 MB (ANP-10); v0.1.0 measured 0.027 % and
24.5 MB.

**Constraints**:
- No visible change from v0.1.0 (FR-001, FR-002).
- No `Observations` sequence, because it needs macOS 26.
- Xcode file-system-synchronized groups, so new folders need no project-file edits.

**Scale/Scope**:
- 11 app source files become about 20.
- 2 new ViewModel test suites; 6 existing test suites adapted or kept.
- 2 new scripts, and one gate added to `ci-gates.sh`.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-checked after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Specification first | Spec 003 names ANP-38 to ANP-44 and was approved on 2026-12-08. The plan and tasks wait for the owner's approval. | Pass |
| II. ai-dev owns workflow state | No change to how ai-dev is called. G5/G6 stay. `AIDevClient` stays untouched. | Pass |
| III. Human authority | No state-changing action is added. `MenuIntent` cannot express Approve or Abandon (FR-014). Future confirmations go to the ViewModel (ADR-007). | Pass |
| IV. Security and privacy | Project text still passes through `PlainText` and plain `NSMenuItem` titles. The install URL is still a literal. No network, no new permissions, public APIs only. | Pass |
| V. Native, quiet, accessible | Native frameworks only. Accessibility is kept and tested (`AccessibilityTests`). No animation is added. Idle use is measured again (FR-004). | Pass |
| VI. Simplicity | It adds layers: 2 ViewModels, 6 small protocols, 2 adapters and 1 gate. Justified in *Complexity Tracking*; approved in ADR-007 on 2026-12-08. | Pass, justified |
| VII. Testable by design | Every FR is covered by an automated test or a manual check (*Quality Gates*). Tests come before code in `tasks.md`. The fixtures are unchanged. | Pass |
| VIII. AI-assisted engineering | The independent review (`/code-review`) runs before the pull request, and its findings are recorded. | Pass |

**Post-design re-check (after Phase 1)**: still passing. The design adds no dependency, permission,
network use or state-changing path. Every new type has a test or a declared manual check.

## Project Structure

### Documentation (this feature)

```text
specs/003-mvvm-architecture/
├── spec.md
├── plan.md               # this file
├── research.md           # M1–M13
├── data-model.md
├── contracts/
│   └── architecture.md   # layer rules, G8 messages, self-test cases
├── quickstart.md
├── checklists/requirements.md
├── evidence.md           # created during implementation (gates, manual checks, idle)
└── tasks.md              # /speckit-tasks
```

### Source Code (repository root)

```text
macos/NEO/
├── Localizable.xcstrings           # unchanged
├── App/                            # composition root (any import)
│   ├── NEOApp.swift                # @main
│   ├── AppDelegate.swift           # creates and connects; starts and stops
│   └── SingleInstance+Launch.swift # shouldQuitAtLaunch() (NSRunningApplication)
├── Model/                          # no AppKit, SwiftUI or Cocoa
│   ├── StatusRefresher.swift       # @Observable, publishes `snapshot`; no wake observer
│   ├── ObservationSnapshot.swift
│   ├── ObservationSettings.swift   # + ObservationPreferences protocol
│   ├── SystemEvents.swift          # SystemEvent, SystemEventSource
│   ├── LiveUpdating.swift          # moved out of StatusRefresher.swift
│   ├── SingleInstance.swift        # pure rule
│   └── AppEnvironment.swift        # AppEnvironment + Log
├── ViewModels/                     # no AppKit, SwiftUI or Cocoa
│   ├── NEOViewModel.swift
│   ├── MenuViewModel.swift         # + MenuEntry, MenuItem, MenuIntent
│   ├── Ports.swift                 # ObservationService, TargetDialogPresenting, AppEffects, ScreenProviding
│   ├── StatusRefresher+ObservationService.swift  # conformance only (research M13)
│   └── StatusText.swift            # moved
└── Views/                          # no AIDevClient, no Model service types
    ├── NEOFaceView.swift           # NotchViewModel removed
    ├── NEOHostingView.swift        # split out of NotchWindowController.swift
    ├── NotchWindowController.swift
    ├── NotchPanel.swift
    ├── StatusMenu.swift            # makeMenu(entries:perform:)
    ├── TargetDialogs.swift         # TargetDialogPresenting
    ├── ScreenReader.swift          # ScreenProviding
    ├── SystemEventsAdapter.swift   # new
    ├── AppKitEffects.swift         # new
    └── ObservationTracking.swift   # observe(_:onChange:) helper

macos/NEOTests/                     # see Test inventory
scripts/check-architecture.sh       # new: G8 rules
scripts/test-architecture-gate.sh   # new: G8 self-test
scripts/ci-gates.sh                 # + G8
CLAUDE.md                           # §8 documents G8
```

**Structure Decision**: one folder per layer (research M8), so that G8 can enforce the rules without a
manifest. `NEOKit` does not change.

## Order of Work

Each step leaves the app building and every test passing, so a regression shows up at the step that
caused it.

1. **G8 scripts first.** Write the self-test cases, then `check-architecture.sh` and
   `test-architecture-gate.sh` (tests first). The self-test passes from the start, because it works on
   temporary copies. `ci-gates.sh` runs G8 only from step 6, when the real tree passes.
2. **Move the files into the four folders, with no code change.**
   - `Log`, `AppEnvironment`, `SingleInstance` and `LiveUpdating` are split out of their files.
   - The build and all tests stay green.
   - G8 then shows only the violations that exist today: `StatusRefresher` imports AppKit, and
     `TargetDialogs` names `StatusRefresher` and `ObservationSettings`. The next steps remove them.
3. **Model (ANP-43, part).**
   - Add `ObservationPreferences`, `ObservationSnapshot`, `SystemEventSource` and `SystemEventsAdapter`.
   - `StatusRefresher` publishes `snapshot` and consumes `.wake`.
   - Adapt `StatusRefresherTests` first (see the inventory).
4. **NEOViewModel (ANP-40).**
   - Write `NEOViewModelTests` first.
   - Then add `NEOViewModel`, `ScreenProviding` and the observation helper.
   - The face, the hosting view and the controller read only from it.
   - Remove `NotchViewModel`, `statusValue`, `onStatus` and the controller's observers.
5. **MenuViewModel and intents (ANP-41, ANP-42).**
   - Write `MenuViewModelTests` first.
   - Then add `MenuViewModel`, the ports, `AppKitEffects` and the slimmed `StatusMenu` and
     `TargetDialogs`.
   - Split `StatusMenuTests` (see the inventory).
6. **Composition root (ANP-43, rest).** `AppDelegate` only creates and connects. Add G8 to `ci-gates.sh`,
   which now blocks, and update the gate count in the comment at the top of `.github/workflows/ci.yml`.
7. **Docs and evidence.**
   - `CLAUDE.md` §8 documents G8, and the gates summary in `ci-gates.sh` names it.
   - Run the manual checks and the idle measurement, and record them in `evidence.md`.
   - Run `/code-review`.

## Test Inventory (FR-003)

Every app test that exists at `1b97e7b`, and what happens to it.

| Suite / test | Fate |
|---|---|
| `LocalizationCatalogTests` (4 tests) | **Kept** unchanged. |
| `ObservationSettingsTests` (4 tests) | **Kept** unchanged. One test is added: `ObservationSettings` conforms to `ObservationPreferences`. |
| `SingleInstanceTests` (9 tests) | **Kept** unchanged; the files they cover move. |
| `StatusTextTests` (10 tests) | **Kept** unchanged; `StatusText` moves to `ViewModels/`. |
| `AccessibilityTests` (3 tests) | **Adapted**: the view is built from an `NEOViewModel` with a fake service. The same assertions on role, label "NEO" in English and Spanish, the full untruncated value following a new snapshot, and press → menu. One assertion is added: `valueChanged` is posted for each published snapshot, an identical one included (research M2). |
| `StatusRefresherTests` (23 tests) | **Adapted**, with the same rules and the same names. `refresher.status`, `.mode` and `.inUse` become `refresher.snapshot.…`. The `onStatus` lists become a test helper, `SnapshotRecorder`, that records each `snapshot` change through Observation. Where two publishes could fall into one main-actor turn, the test waits between them with `eventually`. `ObservationSettings` with a test suite becomes the in-memory fake preferences. "a wake calls retryNow and polls once" now sends `.wake` through a fake `SystemEventSource`, and still checks one `retryNow` and one poll. |
| `StatusMenuTests` "the first item is the status text, disabled, cut to 60 characters" | **Moved** → `MenuViewModelTests`. |
| "the second item is Refresh Now / Actualizar ahora, enabled, with an action" | **Moved** → `MenuViewModelTests` (item 2 is enabled with `.refresh`). |
| "the menu does not enable items automatically" | **Kept** in `StatusMenuTests` (rendering). |
| "ids in the status line appear verbatim after sanitization" | **Moved** → `MenuViewModelTests`. |
| "the full menu in English and Spanish, ignoring separators" | **Kept** in `StatusMenuTests`. It renders `MenuViewModel.entries` built from fakes and compares the same titles. A separators-included order check is added. |
| "without a project the project line reads No project chosen / Ningún proyecto elegido" | **Moved** → `MenuViewModelTests`. |
| "the project line is plain text, truncated, and disabled" | **Moved** → `MenuViewModelTests`. |
| "every enabled item has an action, and each runs its own handler" | **Split**. `MenuViewModelTests`: every enabled item has an intent, and each intent makes its own call (data-model *What each intent does*). `StatusMenuTests`: choosing each rendered item calls `perform` with that item's intent. |
| "the ai-dev and mode lines are disabled, between Feature… and Quit NEO, separated from both" | **Moved** → `MenuViewModelTests`. |
| "a long unavailable detail is cut so the line fits 60 characters; the fixed text stays whole" | **Moved** → `MenuViewModelTests`. |
| "fixed mode lines are never cut, even over 60 characters (M17, owner's option A)" | **Moved** → `MenuViewModelTests`. |
| "the ai-dev line shows the ai-dev in use, disabled" | **Moved** → `MenuViewModelTests`. |
| "Set ai-dev Path… is always there; Use Automatic Search only with a manual path, in order" | **Moved** → `MenuViewModelTests`. |
| "the install item appears for not found, too old, unreadable and unusable manual path" | **Moved** → `MenuViewModelTests`. |
| "for unsupported, the install item and the no-live-updates line appear" | **Moved** → `MenuViewModelTests`. |
| "the install item is absent for every other reason and mode" | **Moved** → `MenuViewModelTests`. |
| "choosing it passes exactly the fixed installation page to the opener" | **Moved** → `MenuViewModelTests` (`.openInstallPage` → `effects.open(installPage)`). |

**New suites**:

- **`NEOViewModelTests`**:
  - for each state, each *Unknown* reason and each of the 7 update modes: `faceState`,
    `accessibilityLabel`, `accessibilityValue`, `mode` and `inUse`, in English and Spanish;
  - `statusRevision` grows on every published status, an equal one included (research M14);
  - the placement is computed from the fake screens, and is nil without screens;
  - a burst of `screensChanged()` gives one relayout after the delay;
  - `.wake` triggers a relayout;
  - a snapshot with no placement retries `refreshPlacement()`.
- **`MenuViewModelTests`**:
  - the moved rules above;
  - one test per intent with the fakes, including a cancelled dialog → no call;
  - `chooseProject` keeps the current feature id, and `chooseFeature` keeps the text exactly as typed;
  - no intent approves or abandons a feature (`MenuIntent.allCases` is exactly the seven listed).

## Quality Gates

| Gate | How it runs | Pass condition |
|---|---|---|
| G1 Format | `swift format lint --strict --recursive macos/` | No findings. |
| G2 Package build | `swift build --package-path macos/NEOKit --build-tests` | 0 warnings. |
| G3 Package tests | `swift test --package-path macos/NEOKit` | All pass, unchanged. |
| G4 App build | `xcodebuild … build` | 0 warnings and 0 errors. |
| G5/G6 Greps | `ci-gates.sh` | No matches, unchanged. |
| **G8 Architecture rules** *(new)* | `scripts/test-architecture-gate.sh`, then `scripts/check-architecture.sh` | Every self-test case is caught with its rule id; the real tree prints `OK`. |
| G7 App tests | `xcodebuild … test` | All pass, including the inventory above. |
| Manual checks | Spec 001: M1, M2, M3, M4, M5, M7, M8, M9. Spec 002: M10, M12, M13, M14, M15, M17. Recorded in `evidence.md`. | No visible difference from v0.1.0 (SC-007). |
| Idle measurement | `scripts/measure-idle.sh` on the M1 Pro, as for ANP-10 | CPU < 1 %, memory < 150 MB (SC-003). |
| Independent review | `/code-review` before the pull request | Findings fixed, or each one answered and recorded. |

Not run: M6, M11 and M16, which compare project files. The refactor does not touch how ai-dev is
called, and G5/G6 keep checking it (research M12).

## Risks

- **Coalesced observation in tests.** Observation reports a change before the value is set, so the
  test recorder reads the value on the next main-actor turn. Two publishes in one turn would look like
  one. Tests that need each publish wait between them. Production code never relies on seeing each
  intermediate value, except the accessibility notification, which uses the `statusRevision` counter,
  the snapshot's `publishCount` (research M14)
  (research M2).
- **Moving files in a synchronized group.** Xcode picks the files up from disk. Step 2 moves files
  only, so a build problem shows up before any logic changes.
- **Timing.** Wake and screen events now arrive through a stream, one main-actor hop later than the
  observer callbacks of v0.1.0. That is far below the 200 ms coalescing delay and the 2 s goals. M2,
  M4 and M9 check it on hardware.

## Complexity Tracking

| Addition | Why it is needed | Simpler alternative rejected because |
|---|---|---|
| `NEOViewModel` and `MenuViewModel` | One source of the presentation state, and menu rules testable without AppKit (ANP-40, ANP-41). | Keeping the state in `StatusRefresher` and the views is the duplication ADR-007 removes. |
| 6 small protocols (`ObservationService`, `ObservationPreferences`, `TargetDialogPresenting`, `AppEffects`, `ScreenProviding`, `SystemEventSource`) | Fakes for the ViewModel and Model tests, and no AppKit outside views (FR-018, FR-024, FR-025). | Concrete types would force the tests to show real dialogs and touch real preferences. |
| `SystemEventsAdapter` and `AppKitEffects` | Keep AppKit out of the Model and the ViewModels (FR-025). | Leaving `NSWorkspace` in `StatusRefresher` breaks rule A1. |
| G8 with its self-test (2 scripts) | Keeps the architecture from decaying, and proves it on every run (ANP-44). | A one-time manual proof would not catch a gate that later stops working. |

The owner approved these additions in ADR-007 on 2026-12-08 ("Sí, apruébalo"), as constitution VI
requires. This is a declared, unauthenticated assertion.

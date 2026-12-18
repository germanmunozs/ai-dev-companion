# Evidence: MVVM Architecture of the macOS App

**Feature**: [spec.md](spec.md) · **Tasks**: [tasks.md](tasks.md) · **Checks**: [quickstart.md](quickstart.md)

Every task marked `[X]` in tasks.md points here: either the command run and its result, or the manual
check and what was observed. Files such as idle samples live in [evidence/](evidence/).

## Environment

| Item | Value |
|---|---|
| Date started | 2026-12-08 |
| Mac | MacBookPro18,3 (14-inch MacBook Pro, Apple Silicon, built-in display with a notch) |
| macOS | 27.2.1 |
| Xcode | 27.2 (27B52) |
| Swift | 6.4.2 |
| ai-dev | v0.7.0 (commit c4e6b47951f7, go1.27.4, darwin/arm64) in `~/.local/bin/ai-dev` |
| Starting commit | `1b97e7b` on `feature/003-mvvm-architecture`; same app code as tag `v0.1.0` |

## Owner approvals

These are the owner's words. Each is a declared, unauthenticated assertion.

| Date | Question | Owner's answer |
|---|---|---|
| 2026-12-08 | Approve ADR-007 | "Sí, apruébalo" |
| 2026-12-08 | Start ANP-39 and record it in Jira | "si, empieza y deja todo registrado en jira" |
| 2026-12-08 | Approve spec 003 and go on to `/speckit-plan`? | "Sí, apruebo" |
| 2026-12-08 | Approve the plan and go on to `/speckit-tasks`? | "Sí, apruebo" |
| 2026-12-08 | Approve tasks.md and go on to `/speckit-analyze`? | "Sí, apruebo" |
| 2026-12-08 | Apply the 10 fixes from the analysis, then start phase 1? | "Sí, aplícalas" |
| 2026-12-08 | Phase 2, then phase 3, then phase 4? | "Sí, sigue" (each time) |
| 2026-12-08 | An equal value does not notify: add a publish counter to the snapshot, or accept the VoiceOver change? | "Add a counter (Recommended)" (research M14) |
| 2026-12-08 | Close the running NEO for the manual checks and the idle measurement? | "Sí, ciérralo" |
| 2026-12-17 | Run the independent review (T045)? | "Sí, sigue" |
| 2026-12-18 | Post the T046 comments on ANP-40 to ANP-44? | "Sí, publícalos" |
| 2026-12-18 | Commit, push and open the pull request into `dev`? | "Sí, ábrelo" |
| 2026-12-18 | Turn on Auto-fix for the pull request? | "Turn on Auto-fix" |
| 2026-12-18 | Move ANP-40 to ANP-44 to Done after the merge | "Ya lo fusioné, mueve los tickets a Done" |
| 2026-12-18 | Move ANP-39 and the epic ANP-38 to Done? | "Sí, muévelos" |
| 2026-12-18 | Open the closeout pull request for spec 003? | "Sí, ábrelo" |

## FR-028: architecture record

Done before the tasks, on this branch:

- `docs/architecture/adr-007-mvvm-app-architecture.md` and its Spanish copy
  `docs/architecture/adr-007-mvvm-app-architecture.es.md`.
- `CLAUDE.md` §6, with the MVVM rule, and §7, with `NEO/` and `docs/architecture/`.
- The Confluence copy of ADR-007 (page 1277953), kept the same as the Spanish file.

## Baseline (T002, T003)

**T002, 2026-12-08.** Ran `scripts/ci-gates.sh` on `1b97e7b`, with only docs and specs changed in the
working tree. Result: `=== All gates passed ===`, exit 0.

| Gate | Result |
|---|---|
| G1 Format | no findings |
| G2 Package build | 0 warnings |
| G3 Package tests | 89 tests in 11 suites passed, plus 81 tests in 6 suites passed |
| G4 App build | `warningCount 0, errorCount 0` |
| G5/G6 Greps | no matches |
| G7 App tests | `** TEST SUCCEEDED **`, 113 test cases passed (70 `@Test` functions in 7 suites, some with arguments), `warningCount 0, errorCount 0` |

These are the numbers T041 compares against: **70 `@Test` functions and 113 test cases**.

**How to count.** The `xcodebuild` text output is not reliable for counting: it sometimes loses a
`Test case … passed` line, mixed in with log text. At T008 the same tests gave 112 lines while the
result bundle said 113. Counts are therefore taken from a result bundle (`-resultBundlePath`), with
`xcrun xcresulttool get test-results tests`: one per `Test Case` node, plus one per `Arguments` child.

**T003, 2026-12-08.** Built the v0.1.0 reference from the tag with no change to this clone's git state:
`git archive v0.1.0 | tar -x`, then `xcodebuild … -configuration Release build`, into the session
scratchpad. Result: `** BUILD SUCCEEDED **`, giving `NEO.app` under `DerivedData/Build/Products/Release/`.
The scratchpad can be cleared, so if it is gone at T042 it is rebuilt the same way, or the published
`NEO-0.1.0` zip of the v0.1.0 GitHub Release is used.

## Layout move (T004–T008)

**T004–T007, 2026-12-08.** Created `macos/NEO/{App,Model,ViewModels,Views}/`, moved the ten files with
`git mv`, and split six new files out of them by moving code with no change:

| Folder | Files |
|---|---|
| `App/` | `NEOApp.swift`, `AppDelegate.swift`, `SingleInstance+Launch.swift` |
| `Model/` | `StatusRefresher.swift`, `ObservationSettings.swift`, `LiveUpdating.swift`, `AppEnvironment.swift`, `SingleInstance.swift` |
| `ViewModels/` | `StatusText.swift` |
| `Views/` | `NEOFaceView.swift`, `NEOHostingView.swift`, `NotchWindowController.swift`, `NotchPanel.swift`, `StatusMenu.swift`, `TargetDialogs.swift`, `ScreenReader.swift` |

Only the `import` lines of the split files were adjusted, each to what the moved code uses.
`Localizable.xcstrings` stays in `macos/NEO/`.

**T008, 2026-12-08.**
- `git diff --stat macos/NEO.xcodeproj` is empty, so the synchronized group picked up the folders with no
  project-file change.
- `scripts/ci-gates.sh` passed, with exit 0 and `=== All gates passed ===`:
  - G1 had no findings.
  - G2 and G4 had 0 warnings.
  - G3 ran 89 + 81 tests.
  - G7 ended with `** TEST SUCCEEDED **`.
- A separate `xcodebuild … test -resultBundlePath` run gives `Passed`: 70 tests, 0 failed, 0 skipped.
  That is **70 `@Test` functions, 113 test cases, 7 suites**, the same as T002.

## G8 scripts (T009–T011)

**T009, 2026-12-08.** I wrote `scripts/test-architecture-gate.sh` first. Run before the checker existed,
it failed as it should: `FAIL  baseline: the checker exited 127 on an untouched copy`, exit 1.

**T010, 2026-12-08.** Then I wrote `scripts/check-architecture.sh`, using only `bash`, `find` and
`grep -E`. The self-test then passes, with exit 0:

```text
Baseline: exit 1, 3 violation line(s)
PASS  A0 file outside the layer folders
PASS  A1 import AppKit in Model
PASS  A2 @preconcurrency import SwiftUI in ViewModels
PASS  A2 import struct AppKit.NSColor in ViewModels
PASS  A3 import AIDevClient in Views
PASS  A4 StatusRefresher named in Views
PASS  A5 import os in NEOCore
PASS  commented import in ViewModels
PASS  a root with no macos/NEO exits 2
G8 self-test: OK
```

I also ran a probe tree in the scratchpad, outside the self-test.
- Caught:
  - `@_spi(Foo) @preconcurrency import Cocoa` in `Model/` (A1);
  - `import FoundationX` and `@_exported import Darwin` in NEOCore (A5).
- Not reported:
  - `import AppKitty`;
  - `"StatusRefreshers"` inside a string;
  - `/// StatusRefresher` in a doc comment;
  - `import Foundation.NSString` in NEOCore;
  - an indented `// import os`.
- Two arguments give a usage error, exit 2.

Both scripts ran under macOS's `/bin/bash` 3.2. `shellcheck` is not installed, so the scripts have not
been through it.

**T011, 2026-12-08.** `scripts/check-architecture.sh` on the real tree exits 1 with exactly the expected
violations, and nothing else:

```text
G8 FAIL: macos/NEO/Model/StatusRefresher.swift:2: A1 a Model file imports AppKit, SwiftUI or Cocoa (ADR-007)
G8 FAIL: macos/NEO/Views/TargetDialogs.swift:9: A4 a view refers to a Model service type (ADR-007)
G8 FAIL: macos/NEO/Views/TargetDialogs.swift:10: A4 a view refers to a Model service type (ADR-007)
```

Lines 9 and 10 of `TargetDialogs.swift` are its `settings: ObservationSettings` and
`refresher: StatusRefresher` members. Phases 4 and 6 remove all three.

## Model: snapshot, preferences, system events (T012–T019)

**Design finding, 2026-12-08.** A probe with Swift 6.4.2 showed that an `@Observable` property does not
notify when it is assigned an equal value: an equal assignment gave 0 notifications, a different one
gave 1. Under the approved design, a repeated status would not be seen. That would lose v0.1.0's
VoiceOver `valueChanged` for it, and break the test that checks two equal publishes. The owner chose a
publish counter in the snapshot, `publishCount` (research M14), and plan, data-model and tasks were
updated before coding.

**Tests first (T012–T014).**
- I wrote `Fakes.swift` (`FakePreferences`, `FakeSystemEvents` and `SnapshotRecorder`).
- I added the conformance test to `ObservationSettingsTests`.
- I adapted `StatusRefresherTests`:
  - same names and rules;
  - `snapshot.…` replaces `status`, `mode` and `inUse`;
  - `SnapshotRecorder` replaces `onStatus`, and its checks wait with `eventually`;
  - `FakePreferences` replaces the `UserDefaults` suites;
  - the wake test sends `.screensChanged` and then `.wake` through `FakeSystemEvents`, after the poll at
    start, and expects exactly one `retryNow` and one more poll;
  - one test is new: "the snapshot carries the target, updated by updateTarget".

  Before the implementation, `build-for-testing` failed (exit 65): `cannot find type
  'ObservationSnapshot' / 'SystemEvent' / 'SystemEventSource' / 'ObservationPreferences'`, `value of
  type 'StatusRefresher' has no member 'snapshot'`.

**Implementation (T015–T019).**
- New files: `Model/ObservationSnapshot.swift`, `Model/SystemEvents.swift` and
  `Views/SystemEventsAdapter.swift`. The adapter logs each notification once and sends it to every
  stream.
- `ObservationPreferences` is declared in `Model/ObservationSettings.swift`, and `ObservationSettings`
  conforms to it.
- `StatusRefresher` is now `@Observable`:
  - its one observable property is `snapshot`, and everything else is `@ObservationIgnored`;
  - each publish is one assignment that sets `status` and adds 1 to `publishCount`;
  - it consumes `.wake`;
  - `status`, `mode`, `inUse`, `onStatus`, the `NSWorkspace` observer and `import AppKit` are gone;
  - all the other logic is unchanged.
- `AppDelegate` passes the preferences and a `SystemEventsAdapter`. It shows each publish through a
  temporary `withObservationTracking` bridge that compares `publishCount`, and T027 removes it.

Until phase 5, two things are temporary:
- `NotchWindowController` still has its own screen and wake observers, so each such notification is
  logged twice (category `layout`).
- The window gets each status one main-actor turn later than through `onStatus`.

**Checks, 2026-12-08.**
- `scripts/ci-gates.sh` passed, with exit 0 and `=== All gates passed ===`:
  - G1 had no findings.
  - G2 and G4 had 0 warnings.
  - G3 ran 89 + 81 tests.
  - G7 ended with `** TEST SUCCEEDED **`.
- Result bundle: `Passed`, **72 `@Test` functions, 115 test cases**. That is T002's 70 and 113 plus
  the two new tests. `StatusRefresherTests` now has 24 functions (23 + 1) and
  `ObservationSettingsTests` 5 (4 + 1).
- `StatusRefresherTests` and `ObservationSettingsTests` with `-test-iterations 10
  -run-tests-until-failure`: `** TEST SUCCEEDED **`, every test passed 10 times.
- G8: the self-test is OK. On the real tree only the two A4 lines of `Views/TargetDialogs.swift` (lines
  9 and 10) are left, and A1 is gone.

## NEOViewModel (T020–T028)

**Tests first (T020–T022).**
- `Fakes.swift` gained `FakeObservationService`, `FakeScreens` (with a 14-inch notch screen) and a
  shared `eventually`.
- `NEOViewModelTests` has 7 tests:
  - face, label and full value for 16 statuses (both known states and the 12 unknown reasons) in
    English and Spanish;
  - mode and ai-dev in use for the 8 update modes;
  - `statusRevision` on equal publishes;
  - `refreshPlacement()` on a notch screen and on no screen;
  - three `screensChanged()` giving one read after the delay;
  - `.wake` and `.screensChanged` each giving a relayout;
  - a snapshot without a placement reading the screens again, and not reading them once placed.
- `AccessibilityTests` builds the hosting view from an `NEOViewModel`. Its 3 tests keep their
  assertions. One test is new, "valueChanged is posted for every published snapshot, an identical one
  included". It also checks that two publishes in one main-actor turn give two posts, and a mode change
  none.

Before the implementation, `build-for-testing` failed (exit 65): `cannot find type 'NEOViewModel' /
'ObservationService' / 'ScreenProviding' in scope`.

**Implementation (T023–T027).**
- `ViewModels/Ports.swift` and `ViewModels/StatusRefresher+ObservationService.swift`, an empty
  extension (M13).
- `ViewModels/NEOViewModel.swift`, which imports Foundation, NEOCore and Observation.
- `Views/ObservationTracking.swift` and `LiveScreens` in `Views/ScreenReader.swift`.
- `NEOFaceView` reads `NEOViewModel`.
- `NEOHostingView` reads label and value from the ViewModel and posts `valueChanged` once per revision.
- `NotchWindowController` only applies placements.
- `AppDelegate` creates the ViewModel, starts it before the refresher, and stops it at termination;
  the T019 bridge is gone.

**Design notes.**
- Research M15, which follows from M14: an equal placement must still be applied, so the ViewModel
  counts relayouts.
- The helper is named `observeChanges`, because `observe` collides with `NSObject`'s key-value
  observing method on `NEOHostingView`.
- There are two timing differences from v0.1.0, neither visible:
  - The panel is placed one main-actor turn after `start()`, not synchronously.
  - v0.1.0 also posted `valueChanged` once at launch for the initial status, before the panel was on
    screen; nothing is published at launch now.

  T042 checks both on hardware.

**Checks, 2026-12-08.**
- `scripts/ci-gates.sh` passed, with exit 0 and `=== All gates passed ===`:
  - G1 had no findings.
  - G2 and G4 had 0 warnings.
  - G3 ran 89 + 81 tests.
  - G7 ended with `** TEST SUCCEEDED **`.
- Result bundle: `Passed`, **80 `@Test` functions, 123 test cases**. That is 72 + 8:
  `NEOViewModelTests` 7, and `AccessibilityTests` 4 (3 + 1).
- `NEOViewModelTests`, `AccessibilityTests` and `StatusRefresherTests` with `-test-iterations 10
  -run-tests-until-failure`: `** TEST SUCCEEDED **`, every test passed 10 times.
- T028: `grep -rn "NotchViewModel\|onStatus\|statusValue" macos/NEO` found no match (exit 1).
- G8: the self-test is OK. The real tree still has only the two A4 lines of `Views/TargetDialogs.swift`,
  for phase 6.
- No smoke launch: an installed NEO (pid 8987) was running, so the new build quit at once under the
  single-instance rule, and the installed one was left alone. The app is checked on hardware in T042.

## The menu as data, and intents (T029–T036)

Phases 6 and 7 were done together. Between them `perform(_:)` would have been a stub, and the app
could not have wired `MenuViewModel` without the dialog and effect ports.

**Tests first (T029–T031, T034).**
- `Fakes.swift` gained `FakeDialogs`, `FakeEffects` and `MenuFixture`.
- `MenuViewModelTests` has 25 tests:
  - the 14 rule tests moved from `StatusMenuTests` under the same names, now asserting on `entries`;
  - "the entries in English and Spanish, with separators, in v0.1.0's order", the 14 entries of the
    data-model table;
  - "every enabled item has an intent and every disabled one has none";
  - "every enabled item has an intent, and each intent makes its own call", the model half of the split
    test;
  - "MenuIntent has exactly the seven intents; none approves or abandons";
  - one test per intent, with cancelled dialogs, the current values passed to the dialogs, the feature
    id kept when choosing a project, and the text kept exactly as typed.
- `StatusMenuTests` has 4 rendering tests:
  - "the menu does not enable items automatically" and "the full menu in English and Spanish, ignoring
    separators", both kept with the same expected titles;
  - "choosing each rendered item performs its intent", the rendering half of the split test;
  - "titles, order, enabled flags and separators match the entries".
- Comparing the `@Test` names at `HEAD` with the new files, the only old name that is gone is the split
  test, "every enabled item has an action, and each runs its own handler".

Before the implementation, `build-for-testing` failed (exit 65): `cannot find 'MenuViewModel' in
scope`, `cannot find type 'MenuEntry' / 'MenuIntent' / 'MenuItem' in scope`.

**Implementation (T032, T033, T035, T036).**
- `ViewModels/MenuViewModel.swift`, which imports Foundation, NEOCore and Observation, has
  `MenuEntry`, `MenuItem`, `MenuIntent`, `installPage`, `offersInstall`, `entries` and `perform`. The
  entry logic moved from `StatusMenu` unchanged.
- `StatusMenu.makeMenu(entries:perform:)` only renders.
- `TargetDialogs` implements `TargetDialogPresenting`. Its panels, alerts and `whileActive` are
  unchanged, and its `settings` and `refresher` members are gone.
- `Views/AppKitEffects.swift` is new.
- `NEOHostingView` renders the menu from the `MenuViewModel` it is given.
- `AppDelegate` creates the `MenuViewModel` and has no menu code left.

**Checks, 2026-12-08.**
- `scripts/ci-gates.sh` passed, with exit 0 and `=== All gates passed ===`:
  - G1 had no findings.
  - G2 and G4 had 0 warnings.
  - G3 ran 89 + 81 tests.
  - G7 ended with `** TEST SUCCEEDED **`.
- Result bundle: `Passed`, **92 `@Test` functions, 135 test cases**. That is 80 − 13 + 25:
  `StatusMenuTests` went from 17 to 4 and `MenuViewModelTests` has 25.
- **G8 on the real tree: `G8 architecture rules: OK`, exit 0.** No violation is left.

## Composition root and G8 in CI (T037–T040)

**T037.** `AppDelegate` only creates, connects, starts and stops.
- The launch order is: test-host check, single instance, preferences, client (with the stored manual
  path), live updater, system events adapter, refresher, `NEOViewModel`, `MenuViewModel` (with
  `TargetDialogs` and `AppKitEffects`), controller, then `viewModel.start()` (NEO placed with the initial
  face) and `refresher.start()`.
- The termination order is: `refresher.stop()`, `viewModel.stop()`,
  `ChildProcessRegistry.shared.terminateAll()`.
- It has no menu code and no presentation closures. The two closures left only adapt `AIDevClient`'s
  `observe` and `setManualPath` to the refresher's initializer.

**T038.** `scripts/ci-gates.sh` runs `gate "G8 Architecture rules"` after G5/G6 and before G7: the
self-test, then the checker on the real tree. The header comments of `ci-gates.sh` and
`.github/workflows/ci.yml` now say G1–G8.

**T039, 2026-12-08.**
1. I appended `import AIDevClient` to `macos/NEO/Views/NotchPanel.swift`:

   ```text
   G8 FAIL: macos/NEO/Views/NotchPanel.swift:31: A3 a view imports AIDevClient (ADR-007)
   ```

   Exit 1.
2. I restored the file from a copy. `git diff --stat` on it is empty, and the checker prints `G8
   architecture rules: OK` (exit 0).
3. `scripts/test-architecture-gate.sh` gives `Baseline: exit 0, 0 violation line(s)`, all 9 cases
   `PASS` and `G8 self-test: OK`. With the T010 run, on a tree that still had violations, this shows the
   self-test passes either way.

**T040.** `CLAUDE.md` §8 lists both scripts, says G1–G8, and describes what G8 enforces.

## Gates

| Gate | Result | Task |
|---|---|---|
| G1 Format | No findings, after `swift format --in-place --recursive macos/` | T041 |
| G2 Package build | 0 warnings | T041 |
| G3 Package tests | 89 tests in 11 suites and 81 tests in 6 suites passed, unchanged | T041 |
| G4 App build | `warningCount 0, errorCount 0` | T041 |
| G5/G6 Greps | No matches | T041 |
| G7 App tests | `** TEST SUCCEEDED **`, `warningCount 0, errorCount 0`; result bundle: 92 functions, 135 cases, all passed | T041 |
| G8 Architecture rules | Self-test OK, 9 of 9 cases; real tree: 3 expected violations at T011, 2 after T019, **OK** since T036 and in the T041 run | T011, T039, T041 |

## Test inventory (FR-003)

**T041, 2026-12-08.** `scripts/ci-gates.sh` (G1–G8) gave exit 0 and `=== All gates passed ===`. The
result bundle gives `Passed` for every test.

| Suite | T002 (functions / cases) | Now | Fate |
|---|---|---|---|
| `LocalizationCatalogTests` | 4 / 4 | 4 / 4 | Kept unchanged. |
| `SingleInstanceTests` | 9 / 9 | 9 / 9 | Kept unchanged. |
| `StatusTextTests` | 10 / 15 | 10 / 15 | Kept unchanged. |
| `ObservationSettingsTests` | 4 / 4 | 5 / 5 | Kept, plus the conformance test. |
| `StatusRefresherTests` | 23 / 61 | 24 / 62 | Adapted under the same names, plus the snapshot target test. |
| `AccessibilityTests` | 3 / 3 | 4 / 4 | Adapted, plus the `valueChanged` test. |
| `StatusMenuTests` | 17 / 17 | 4 / 4 | 2 kept, 14 moved, 1 split; plus 2 rendering tests. |
| `NEOViewModelTests` | — | 7 / 7 | New. |
| `MenuViewModelTests` | — | 25 / 25 | 14 moved under the same names, 1 from the split, and 10 new: 3 entry tests and 7 intent tests. |
| **Total** | **70 / 113** | **92 / 135** | |

The arithmetic matches T041's rule:
- T002: 70.
- New tests, plus 23:
  - 1 conformance test, 1 target test and 1 accessibility test;
  - 7 in `NEOViewModelTests`;
  - 11 in `MenuViewModelTests` that were not moved;
  - 2 rendering tests added to `StatusMenuTests`.
- The split test is gone, minus 1. Its two halves are among the new tests above.
- The 14 moved tests do not change the count.

That gives 70 + 23 − 1 = **92**, the same as the result bundle and as the sum of the suites.

Moved names: every `@Test` name in `StatusMenuTests` at `HEAD` exists in `MenuViewModelTests` or
`StatusMenuTests`, except the split test, whose two halves have new names (plan, *Test Inventory*).

## Manual checks (T042), compared with v0.1.0

**Setup, 2026-12-08.**
- The running NEO (pid 8987) was quit with a quit Apple Event. It was the v0.1.0 reference launched
  earlier from the scratchpad (`verify-v0.1.0/zip/NEO.app`), not an installed copy. It exited with its
  `ai-dev watch` child (no `ai-dev watch` left).
- The new code was built in Release (`** BUILD SUCCEEDED **`) and launched with the stored target, the
  scratchpad sample project, feature `implemented`.

**Done from the shell, 2026-12-08, 16:12** (logs read with `/usr/bin/log`):
- Launch:
  - `Placed NEO (notchWing) on display 1`;
  - then `Status awaitingReview` from the first poll;
  - then `Live observation seq 1` and a second publish with the same status (the repeated publish M14
    keeps);
  - one `ai-dev watch --format json --feature implemented` child.
- A screen capture of the notch area shows the black wing right of the notch with the *awaiting
  review* face (eyes up-right, exclamation mark), as in v0.1.0: [m1-notch-wing.png](evidence/m1-notch-wing.png).
- M9, single instance: a second `open -n` logged `Another NEO is already running; this instance quits`,
  and only one NEO stayed.


| Check | Result |
|---|---|
| 001 M1 | **Pass (owner, 2026-12-08).** Release build of spec 003 on the MacBook alone: NEO in the black wing right of the notch; visible in 3 Spaces, in 2 full-screen apps, and with "Automatically hide and show the menu bar" on and off. Owner: "Sí, pasó". Same as v0.1.0. |
| 001 M2 | **Pass (owner, 2026-12-17).** MacBook (notch) plus external Odyssey G95SC (no notch). 10 changes: lid open with the external display, MacBook as main, Odyssey as main, MacBook scaling "More Space" and back, lid closed, lid opened, external disconnected, reconnected, final state. Owner: "todo OK": NEO fully visible after each change, notch wing on the built-in display when it is main, centered pill otherwise (already seen 2026-12-09: "Placed NEO (pill) on display 2" with the lid closed). Info-level log lines live only in memory, so only the last changes kept timings: each "Received NSApplicationDidChangeScreenParametersNotification" was followed by "Placed NEO (notchWing) on display 1" 0.17–0.23 s later (21:47:22.877 → 23.096, 21:48:36.835 → 37.068, 21:48:37.224 → 37.441, 21:48:46.568 → 46.789, two notifications coalesced into one read; 21:48:51.737 → 51.958), within 2 s. Same as v0.1.0. |
| 001 M3 | **Pass (owner, 2026-12-08).** About 20 clicks on menu bar items, status items and windows around NEO: every click reached its target; NEO never became the active app; no Dock icon, not in Command-Tab. Owner: "Sí, pasó". Same as v0.1.0. |
| 001 M4 | **Pass (2026-12-08).** Sample `m10-project`, feature `implemented`, live updates on. (a) `ai-dev workflow approve --approver fixtures@example.invalid --reason "003 M4" implemented approved` (`transition_applied`) ended 22:33:13.29 → log "Status idle" 22:33:13.539 (0.25 s, live; criterion 30 s). (b) Owner chose "Actualizar ahora" ("Hecho, ya pulsé Actualizar ahora") → the only other published status, "Status idle" at 22:33:43.829; no poll runs while live (M15), so it is the click's read. The ai-dev reads of one refresh take 0.03 s here (`/usr/bin/time`), far under 2 s. The face stays *Idle*, so the owner could not see the refresh itself; the click time is not logged (same limit as spec 001 M4, where the owner reported it as instant). |
| 001 M5 | **Pass.** NEO quit; `~/.local/bin/ai-dev` moved to the scratchpad (no ai-dev in `/opt/homebrew/bin` or `/usr/local/bin`); NEO started at 16:31:11 → "ai-dev was not found" and *Unknown* at 16:31:11.333 (under 1 s); ai-dev moved back at 16:31:17 → the 30 s poll at 16:31:42.050 returned a report (*awaiting review*), "retrying live updates", live at 16:31:42.091 (24.9 s after restoring, within 30 s). Same as v0.1.0. |
| 001 M7 | **Pass, 3 of 3 (owner, 2026-12-08).** Release build of spec 003; sample `m10-project`, features `999-no-existe` (*Unknown*), `tasked` (`implemented`, *Waiting for review*) and `draft` (`approved`, *Idle*), one restart each; `screencapture` of the menu bar strip, faces cropped without text, gray with `sips --matchTo` (Generic Gray), shuffled in a new order (A unknown, B awaiting review, C idle). Owner: "A Desconocida, B Esperando revisión, C Reposo". [A](evidence/m7-face-A-gray.png), [B](evidence/m7-face-B-gray.png), [C](evidence/m7-face-C-gray.png). |
| 001 M8 | **Pass (owner, 2026-12-08 to 2026-12-17).** NEO in Spanish, then English. (1) Owner read the whole menu: natural Spanish, ids and state names verbatim. (2) "Feature…" → `tasked` saved → *Esperando revisión* at once (log "Status awaitingReview" 22:38:28.175), focus back to the previous app. (3) Edge case, snapshot while a dialog is open: "Feature…" left open; `ai-dev workflow approve --approver fixtures@example.invalid --reason "003 M8 dialog open" tasked approved` at 22:38:54 → live seq 3 and "Status idle" at 22:38:54.368; the face changed to *Reposo* behind the dialog, the dialog stayed usable, Cancel kept `tasked` and returned focus. Owner: "Sí, todo bien". (4) "Elegir proyecto…" → `m10-project` chosen with Cmd+Shift+G: still *Reposo*, focus back. (5) "Salir de NEO" at 09:36:51 (no `watch` left) → reopened at 09:37:05: `ai-dev watch --feature tasked` on the same project, *Idle*, placed as a centered pill on the external display (lid closed). Owner: "Sí, todo bien". (6) VoiceOver (Cmd+F5, menu bar navigation): did not reach NEO. Owner: "No llegó, como v0.1.0": the known v0.1.0 limitation (NEO's panel sits above the menu bar), unchanged; the element itself (one button, label "NEO", value = full status, press opens the menu) is covered by `AccessibilityTests` (4). (7) "Feature…" → `999-no-existe`: *Desconocida* face, the menu's first line gives the reason in natural Spanish with the id verbatim; then back to `tasked`. Owner: "Sí, se lee bien". (8) Interruption 2026-12-17: a routine cleanup of the scratchpad emptied the sample project and removed files from the Release build (`codesign --verify`: "invalid Info.plist"; no `Info.plist`, so no bundle id, no preferences read, menu showing string keys). The copy already running kept working until it quit. Not a code issue: sample rebuilt with `scripts/capture-fixtures.sh --keep-project` in the same folder, Release rebuilt from the same tree (`BUILD SUCCEEDED`, `codesign --verify --deep --strict` OK, bundle id `io.github.germanmunozs.neo`), NEO relaunched on feature `implemented` (*Waiting for review*, live seq 1). (9) English (`open -n NEO.app --args -AppleLanguages '(en)'`): menu and "Feature…" dialog in English, Cancel returned focus. Owner: "Sí, todo bien". Same as v0.1.0, VoiceOver limitation included. |
| 001 M9 | **Pass**: single instance passes (`open -n` → "Another NEO is already running; this instance quits", one NEO). Sleep/wake (owner, 2026-12-17, "Listo, ya desperté el Mac"): two wakes, each "Received NSWorkspaceDidWakeNotification" → "Refreshing after wake" at once → published status 15 ms (22:02:14.197 → 14.212) and 236 ms (22:02:57.565 → 57.801) later, plus a relayout ("Placed NEO (notchWing)" 0.2–0.3 s later), not at a 30-second cycle; `pmset` shows the full wake 22:02:57 (DarkWake to FullWake). Appearance Light → Dark → Light and a light wallpaper, then the owner's own: NEO's area always black. Owner: "Sí, siempre negra". Same as v0.1.0. |
| 002 M10 | **Pass.** Two new sample projects (`scripts/capture-fixtures.sh --keep-project`, real ai-dev v0.7.0), feature `draft`, 5 `workflow approve` each (`specified` → `approved`, approver `fixtures@example.invalid`), 8 s apart. 10 of 10 changes observed live, command end → `live` observation **0.223–0.232 s** (v0.1.0: 0.236–0.246 s). Face to *awaiting review* at `implemented`, back to *idle* at `approved`; every `Status` line follows a live observation (no poll). |
| 002 M12 | **Pass.** (a) `pkill -TERM` the watch at 16:28:46.4 → "Live process failed (watch_stopped signal); restart in 1.0 seconds", a read with the face unchanged, live again at 16:28:47.579 (1.1 s). (b) Project moved away at 16:28:50 → "Live updates not retried: projectGone", "Project folder not found", *Unknown*, no `watch`; moved back at 16:28:58 → the 30 s poll at 16:29:12.737 "A poll returned a report; retrying live updates", live at 16:29:12.768. (c) Feature `..` → "Live updates not retried: rejected", *Unknown*; polls at 16:29:57 and 16:30:28 with no `watch` relaunched (sampled every 5 s for 70 s). Same as v0.1.0 after spec 002's option A. The menu lines are checked by the owner with M17. |
| 002 M13 | **Pass (owner, 2026-12-17), NEO in Spanish.** `~/.local/bin/ai-dev` copied to `~/neo-m13/ai-dev` (outside every searched directory). "Fijar ruta de ai-dev…" → menu shows the copy "set by hand", state read (`aidev.manualPath` stored; `watch` run from the copy). NEO restarted → `watch` again from `/Users/german/neo-m13/ai-dev`. Copy deleted; "Actualizar ahora" → "A poll found the ai-dev unusable; restarting live updates" (22:11:18.778), *Desconocida* naming the path, "Instalar o actualizar ai-dev…" shown. "Usar búsqueda automática" → key removed, `watch` from `~/.local/bin/ai-dev`, *Esperando revisión* at 22:11:48.403. Owner: "Listo, todo bien". Same as v0.1.0. |
| 002 M14 | **Pass (owner, 2026-12-17), NEO in Spanish.** `~/.local/bin/ai-dev` moved to the scratchpad (none in `/opt/homebrew/bin` or `/usr/local/bin`); "Actualizar ahora" → *Desconocida*, "ai-dev no encontrado"; "Instalar o actualizar ai-dev…" → the default browser opened ai-dev's installation page (`MenuViewModel.installPage`, `https://github.com/germanmunozs/ai-dev#installation-and-requirements`, opened through `AppEffects`). Owner: "se abrió la página de instalación en el navegador". NEO itself made no request: `lsof -i -p <NEO>` lists no socket and `nettop -p <NEO> -L 1` lists no flow after the click; no network API in `macos/NEO` or `NEOKit/Sources` (grep for URLSession, NWConnection, CFNetwork, socket). ai-dev moved back afterwards. Same as v0.1.0. |
| 002 M15 | **Pass.** `m15-003.sh`: 10 cycles of open, wait for the `watch`, quit by Apple Event (the `terminate` path of "Quit NEO"), `pgrep`: 10 of 10 `watch=[] neo=[]` (16:25:50–16:26:23). Idle part: during the 10-minute T043 window only the one `ai-dev watch` child ran and NEO logged nothing between 16:12:59 and 16:25 (no poll). |
| 002 M17 | **Pass (owner, 2026-12-17).** The menu checks of M10–M14 with NEO in Spanish (M4, M8, M13, M14 above): every new item and mode line ("ai-dev:" line, "Actualización en vivo", "Fijar ruta de ai-dev…", "Usar búsqueda automática", "Instalar o actualizar ai-dev…") reads naturally; ai-dev's texts verbatim. Owner: "los textos se leen naturales". |

## Idle measurement (T043)

**2026-12-08, 19:01–19:13 UTC.** `scripts/measure-idle.sh specs/003-mvvm-architecture/evidence/idle`
was run with its defaults: 120 s warm-up, then 600 s sampled every 10 s. The setup was:
- the MacBookPro18,3 (Apple M1 Pro, 16 GB), macOS 27.2.1;
- the Release build of this branch;
- live updates on, on the scratchpad sample project, feature `implemented`;
- NEO left alone.

| | Average CPU | Max footprint | Max RSS |
|---|---|---|---|
| NEO (pid 59851) | 0.007 % | 15.0 MB | 60.0 MB |
| `ai-dev watch` (pid 60058) | 0.012 % | 10.0 MB | 17.4 MB |
| **NEO with its children** | **0.018 %** | **25.0 MB** | 74.5 MB |
| v0.1.0 reference (ANP-10) | 0.027 % | 24.5 MB | — |

The script's verdict: goal CPU < 1 %: met; goal memory < 150 MB (footprint): met; (RSS): met. The
results are within the noise of v0.1.0's (SC-003). Files: [summary.txt](evidence/idle/summary.txt),
[samples.csv](evidence/idle/samples.csv).

## Independent review (T045)

2026-12-17: `/code-review` at high effort on the whole uncommitted change against `dev` (app sources, tests, G8 scripts, CI). Result: no important issues.

## Merge and Jira (closeout)

- 2026-12-18: #9 (`feature/003-mvvm-architecture`, head `bb35c16`) merged into `dev` by the owner as `6bf1996`. Its CI run 50293759641 on `bb35c16` passed (`Gates G1-G7 (macOS)` job, which runs `scripts/ci-gates.sh`, G8 included).
- Jira, 2026-12-18: evidence comments on ANP-40 to ANP-44 (10051–10055) before the merge; after it, merge comments and Done for ANP-40 to ANP-44 (10056–10060), ANP-39 (10061) and the epic ANP-38 (10062).

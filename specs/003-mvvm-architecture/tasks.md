---

description: "Task list for feature 003: MVVM Architecture of the macOS App"
---

# Tasks: MVVM Architecture of the macOS App

**Input**: Design documents from `specs/003-mvvm-architecture/`:
- [spec.md](spec.md), approved 2026-12-08
- [plan.md](plan.md), approved 2026-12-08
- [research.md](research.md), decisions M1–M12
- [data-model.md](data-model.md)
- [contracts/architecture.md](contracts/architecture.md)
- [quickstart.md](quickstart.md)

The work is governed by `.specify/memory/constitution.md` v1.0.0 and
[ADR-007](../../docs/architecture/adr-007-mvvm-app-architecture.md).

**Jira**: epic ANP-38, stories ANP-39 to ANP-44.

**Status**: Approved by the owner on 2026-12-08 ("Sí, apruebo"; declared, unauthenticated assertion).
Updated the same day with the ten `/speckit-analyze` remediations the owner approved ("Sí, aplícalas"):
the G8 self-test compares against a baseline (I1); the `ObservationService` conformance lives in
`ViewModels/` (I2); and eight smaller fixes to edge cases, wording, the test count and evidence.

**Tests**: constitution VII, FR-003 and the plan's *Test Inventory* ask for tests.
- Within each phase, the test tasks come first. Each one MUST fail for the expected reason, or fail to
  compile because the type does not exist yet, before the implementation task that makes it pass.
- App tests use Swift Testing in `macos/NEOTests/` and run with
  `xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' test`.
- No test starts the real `ai-dev`.

**No visible change**: every task keeps the texts, menu order, VoiceOver output and timing of v0.1.0
(FR-001, FR-002). A task that needs a visible change MUST stop and ask the owner.

**Evidence**: each task is marked `[X]` only with evidence, recorded in `evidence.md`: the command run
and its result, or the manual check and what was observed.

**Git**: no commit, push or merge unless the owner asks.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task).
- **[USn]**: the user story of spec.md the task serves.
- Paths are relative to the repository root.

---

## Phase 1: Setup

**Purpose**: a baseline to compare against, and the evidence file.

- [X] T001 Create `specs/003-mvvm-architecture/evidence.md`. It needs one section per gate (G1–G8), one
  for the test inventory, one for each manual check (spec 001: M1, M2, M3, M4, M5, M7, M8, M9; spec 002:
  M10, M12, M13, M14, M15, M17), one for the idle measurement and one for the review. It also has a
  section for FR-028, pointing to `docs/architecture/adr-007-mvvm-app-architecture.md`, its `.es.md`
  and `CLAUDE.md` §6 and §7, which were done before the tasks.
- [X] T002 Baseline: run `scripts/ci-gates.sh` on the starting tree (`1b97e7b`) and record the pass, the
  number of app tests and the G7 result in `evidence.md`.
- [X] T003 [P] Build or unpack the v0.1.0 reference. Use the release zip of tag `v0.1.0`, or
  `git worktree add` on `v0.1.0` outside the repository, and record its path in `evidence.md` for the
  manual comparison.

---

## Phase 2: Foundational — one folder per layer, no code change (research M8, M10)

**Purpose**: put every app file in `App/`, `Model/`, `ViewModels/` or `Views/` before any logic moves.
A build problem caused by the move then shows up alone.

**⚠️ CRITICAL**: no user story work starts until T008 is green.

- [X] T004 Create `macos/NEO/{App,Model,ViewModels,Views}/` and move the files with `git mv`:
  - `NEOApp.swift` → `App/`;
  - `StatusRefresher.swift`, `ObservationSettings.swift` → `Model/`;
  - `StatusText.swift` → `ViewModels/`;
  - `NEOFaceView.swift`, `NotchWindowController.swift`, `NotchPanel.swift`, `StatusMenu.swift`,
    `TargetDialogs.swift`, `ScreenReader.swift` → `Views/`.

  `Localizable.xcstrings` stays where it is.
- [X] T005 Split types out of `macos/NEO/App/NEOApp.swift`, moving code with no change:
  - `AppEnvironment` and `Log` → `macos/NEO/Model/AppEnvironment.swift` (`import Foundation`, `os`);
  - the pure `SingleInstance` (`Instance`, `shouldQuit`) → `macos/NEO/Model/SingleInstance.swift`;
  - `shouldQuitAtLaunch()` → `macos/NEO/App/SingleInstance+Launch.swift`, as an extension;
  - `AppDelegate` → `macos/NEO/App/AppDelegate.swift`.
- [X] T006 Split `LiveUpdating` and its `LiveUpdater` conformance out of
  `macos/NEO/Model/StatusRefresher.swift` into `macos/NEO/Model/LiveUpdating.swift`.
- [X] T007 Split `NEOHostingView` out of `macos/NEO/Views/NotchWindowController.swift` into
  `macos/NEO/Views/NEOHostingView.swift`, moving code with no change.
- [X] T008 Check: `swift format lint --strict --recursive macos/`, the app build with 0 warnings, and the
  app tests (all from T002 still passing, same count). Confirm that the Xcode synchronized group picked up
  the folders with no `project.pbxproj` change (`git diff --stat macos/NEO.xcodeproj` is empty). Record
  this in `evidence.md`.

**Checkpoint**: same app, new layout.

---

## Phase 3: User Story 6 — the G8 scripts (Priority: P3, built first per plan step 1)

**Goal**: a checker for rules A0–A5 that proves itself (contracts/architecture.md). It joins
`ci-gates.sh` in T037, once the tree passes.

**Independent Test**: `scripts/test-architecture-gate.sh` exits 0.

- [X] T009 [US6] Write `scripts/test-architecture-gate.sh` (bash, `set -euo pipefail`). It copies
  `macos/NEO` and `macos/NEOKit/Sources/NEOCore` into a `mktemp -d` directory and cleans up with
  `trap`.
  - It runs `scripts/check-architecture.sh <copy>` on an untouched copy and keeps the output as the
    baseline.
  - On a fresh copy per case, it applies every case of the contract's *Deliberate violations* table and
    asserts exit 1 and a **new** line, not in the baseline, containing `G8 FAIL:`, the modified file and
    the expected rule id.
  - The commented import must add no new line.

  It passes whether or not the real tree is clean (contracts/architecture.md).

  Running it now MUST fail because the checker does not exist.
- [X] T010 [US6] Write `scripts/check-architecture.sh [ROOT]` to make T009 pass. It implements A0–A5,
  the import pattern, the message format and the exit codes 0, 1 and 2 of
  `contracts/architecture.md`. It uses only `bash`, `find` and `grep -nE`, and skips comment lines
  (`^\s*//`).
- [X] T011 [US6] Run `scripts/check-architecture.sh` on the real tree and record the output in
  `evidence.md`. The **expected** violations are A1 (`Model/StatusRefresher.swift` imports AppKit) and
  A4 (`Views/TargetDialogs.swift` names `StatusRefresher` and `ObservationSettings`). Any other line
  means T004–T007 put a file in the wrong place, and it must be fixed now.

**Checkpoint**: the gate exists and is proven; the real tree still has the 2 known violations.

---

## Phase 4: User Story 5, Model part — the snapshot, preferences and system events (Priority: P2)

**Goal**: `StatusRefresher` keeps every rule, publishes `snapshot`, takes its preferences through a
protocol and gets wake events from an adapter. It no longer imports AppKit (FR-023 to FR-025, FR-027;
research M1, M4, M7).

**Independent Test**: all 23 `StatusRefresherTests` and `ObservationSettingsTests` pass, and
`check-architecture.sh` no longer reports A1.

### Tests first

- [X] T012 [P] [US5] Create `macos/NEOTests/Fakes.swift` with test doubles:
  - `FakePreferences` (in-memory `ObservationPreferences`);
  - `FakeSystemEvents` (a `SystemEventSource` whose `send(_:)` yields to every stream it handed out);
  - `SnapshotRecorder`, which records `refresher.snapshot` after each change. It re-registers
    `withObservationTracking` and reads the value on the next main-actor turn (plan *Risks*).

  The file does not compile until T015 exists; that is expected.
- [X] T013 [P] [US5] In `macos/NEOTests/ObservationSettingsTests.swift`, add the test "ObservationSettings
  is the ObservationPreferences of the app": it reads and writes through `any ObservationPreferences`
  and gets the same keys and values. The 4 existing tests stay unchanged.
- [X] T014 [US5] Adapt `macos/NEOTests/StatusRefresherTests.swift`, keeping every test name and rule
  (plan *Test Inventory*):
  - `refresher.status`, `.mode` and `.inUse` become `refresher.snapshot.status`, `.mode` and `.inUse`;
  - each `onStatus` list becomes `SnapshotRecorder`;
  - between two publishes that could share a main-actor turn, the test waits with `eventually`;
  - the settings built on a `UserDefaults` suite become `FakePreferences`;
  - "a wake calls retryNow and polls once" sends `.wake` through `FakeSystemEvents` and expects one
    `retryNow` and one poll.

  Add one test: "the snapshot carries the target, updated by updateTarget". It must fail to compile
  until T015–T018.

### Implementation

- [X] T015 [P] [US5] Create `macos/NEO/Model/ObservationSnapshot.swift`: `ObservationSnapshot`
  (`status`, `mode`, `inUse`, `target`, `publishCount` (research M14); `Equatable`, `Sendable`), with the initial values of
  data-model.md.
- [X] T016 [P] [US5] In `macos/NEO/Model/ObservationSettings.swift`, add `protocol ObservationPreferences:
  Sendable` with `target`, `manualAIDevPath`, `setProjectPath(_:)`, `setFeatureID(_:)` and
  `setManualAIDevPath(_:)`. `ObservationSettings` conforms with no behavior change.
- [X] T017 [P] [US5] Create `macos/NEO/Model/SystemEvents.swift` (`SystemEvent`: `.wake`,
  `.screensChanged`; `SystemEventSource`: `events() -> AsyncStream<SystemEvent>`, a new stream per
  call). Create `macos/NEO/Views/SystemEventsAdapter.swift`: the AppKit implementation, which observes
  `NSWorkspace.didWakeNotification` on the workspace center and
  `NSApplication.didChangeScreenParametersNotification` on the default center. Each notification is
  logged as `NotchWindowController` logs it today (category `layout`, the notification name `.public`).
  Observers are removed when the adapter is released.
- [X] T018 [US5] Change `macos/NEO/Model/StatusRefresher.swift` (research M1, M4):
  - Make it `@Observable` with `private(set) var snapshot: ObservationSnapshot`. Every other stored
    property is `@ObservationIgnored`.
  - Take `preferences: any ObservationPreferences` and `events: (any SystemEventSource)?`.
  - Consume `.wake` → `handleWake()` (log "Refreshing after wake" as today) and ignore
    `.screensChanged`.
  - Set `snapshot.status` and add 1 to `snapshot.publishCount` in `publish`, `mode` and `inUse` in `apply`, and `target` at `init` and in
    `updateTarget`.
  - Remove `status`, `mode`, `inUse`, `onStatus`, the `NSWorkspace` observer and `import AppKit`.

  Every other line of logic stays as it is (FR-023).
- [X] T019 [US5] Bridge `macos/NEO/App/AppDelegate.swift` and `macos/NEO/Views/NotchWindowController.swift`
  just enough to compile and behave the same:
  - the delegate passes `ObservationSettings()` and a `SystemEventsAdapter`;
  - it shows statuses by observing `refresher.snapshot` with a temporary
    `withObservationTracking` loop, which T027 removes.

  Run T013 and T014: all pass. Run `check-architecture.sh`: only A4 for `TargetDialogs` is left.

**Checkpoint**: the Model publishes one snapshot; the observation rules are unchanged and tested.

---

## Phase 5: User Story 2 — NEOViewModel, one source of what NEO shows (Priority: P1)

**Goal**: the face, the accessibility element and the window read only from `NEOViewModel`. No
duplicated state and no callback (FR-006 to FR-009; research M2, M3).

**Independent Test**: `NEOViewModelTests` and the adapted `AccessibilityTests` pass without showing a
window.

### Tests first

- [X] T020 [P] [US2] Add these fakes to `macos/NEOTests/Fakes.swift`:
  - `FakeObservationService`: `@Observable`, a settable `snapshot`, and recorded calls to
    `requestRefresh`, `updateTarget` and `updateAIDevPath`;
  - `FakeScreens`: a `ScreenProviding` with settable screens and a count of reads.
- [X] T021 [US2] Write `macos/NEOTests/NEOViewModelTests.swift`:
  - for each state, each *Unknown* reason (the same list as `StatusTextTests`) and each of the 7 update
    modes, in English and Spanish: `faceState`, `accessibilityLabel == "NEO"`, `accessibilityValue`
    (equal to `StatusText.full`, never cut), `mode` and `inUse`;
  - `statusRevision` grows on every published status, an identical one included (it is `snapshot.publishCount`, research M14);
  - `refreshPlacement()` with a notch screen and with an empty list gives `nil`;
  - three `screensChanged()` within the delay give one read of the screens after the delay (injected
    short delay);
  - `.wake` and `.screensChanged` from `FakeSystemEvents` each lead to a relayout;
  - a snapshot that arrives while `placement == nil` calls `refreshPlacement()`.
- [X] T022 [US2] Adapt `macos/NEOTests/AccessibilityTests.swift` (plan *Test Inventory*):
  - build `NEOHostingView` from an `NEOViewModel` with `FakeObservationService`;
  - keep the 3 tests' assertions (role button, label "NEO" in both languages, the full value following a
    new snapshot, press → menu);
  - add "valueChanged is posted for every published snapshot, an identical one included", which counts
    the posts through `NEOHostingView.postValueChanged` (data-model.md).

### Implementation

- [X] T023 [P] [US2] Create `macos/NEO/ViewModels/Ports.swift` with `ObservationService` (`@MainActor`,
  `AnyObject`, `Observable`), `ScreenProviding`, `TargetDialogPresenting` and `AppEffects`, as in
  data-model.md. Declare the conformance of `StatusRefresher` in
  `macos/NEO/ViewModels/StatusRefresher+ObservationService.swift`, an empty extension; nothing in
  `macos/NEO/Model/` names a ViewModel type (research M13).
- [X] T024 [US2] Create `macos/NEO/ViewModels/NEOViewModel.swift` as in data-model.md:
  - `@MainActor @Observable`;
  - the computed properties derived from `service.snapshot`;
  - `placement`, `statusRevision`, `refreshPlacement()`, `screensChanged()` with `relayoutDelay =
    .milliseconds(200)` (injectable for tests), and `start()`/`stop()`, which consume the system events
    and observe the snapshot.

  It imports only Foundation, Observation and NEOCore. Make T021 pass.
- [X] T025 [P] [US2] Create `macos/NEO/Views/ObservationTracking.swift`: the `observeChanges(_:read:onChange:)`
  helper, a re-registering `withObservationTracking` with `onChange` hopped to the main actor and a
  cancel token.
- [X] T026 [P] [US2] `macos/NEO/Views/ScreenReader.swift`: add `struct LiveScreens: ScreenProviding`,
  which calls `ScreenReader.screens()`. The conversion code is unchanged.
- [X] T027 [US2] Change the views:
  - `macos/NEO/Views/NEOFaceView.swift`: take `NEOViewModel` and remove `NotchViewModel`.
  - `macos/NEO/Views/NEOHostingView.swift`:
    - label and value come from the ViewModel;
    - it posts `valueChanged` when `statusRevision` changes;
    - remove `statusValue`, `show(_:)` and `statusText`.
  - `macos/NEO/Views/NotchWindowController.swift`:
    - it observes `placement` only: set the frame and `orderFrontRegardless()`, or `orderOut`, with the
      same log lines;
    - remove the notification observers, `pendingRelayout`, `show(_:)` and the temporary loop of T019.

  Make T022 pass.
- [X] T028 [US2] Check, and record in `evidence.md`, that the app builds with 0 warnings, all tests
  pass and `NotchViewModel`, `onStatus` and `statusValue` no longer exist (`grep -rn` gives no match
  in `macos/NEO`).

**Checkpoint**: one source of presentation state (SC-005).

---

## Phase 6: User Story 3 — the menu as data (Priority: P2)

**Goal**: `MenuViewModel` produces the entries, and `StatusMenu` only renders them (FR-010 to FR-014;
research M5).

**Independent Test**: `MenuViewModelTests` passes without building an `NSMenu`, and the slimmed
`StatusMenuTests` passes.

### Tests first

- [X] T029 [P] [US3] Add `FakeDialogs` (`TargetDialogPresenting`, with scripted answers and recorded
  calls with their `current` argument) and `FakeEffects` (`AppEffects`, with recorded `open` URLs and a
  `quit` count) to `macos/NEOTests/Fakes.swift`.
- [X] T030 [US3] Write `macos/NEOTests/MenuViewModelTests.swift` with the 14 rule tests **moved** from
  `StatusMenuTests`, under the same names. The plan's *Test Inventory* lists them, and each asserts on
  `entries` instead of `NSMenu`:
  - the status line, cut to 60;
  - Refresh Now, enabled, with `.refresh`;
  - ids verbatim after sanitization;
  - no project;
  - the project line, plain, cut and disabled;
  - the ai-dev and mode lines, disabled, with their position and separators;
  - a long unavailable detail cut;
  - fixed mode lines never cut;
  - the ai-dev line;
  - Set ai-dev Path / Use Automatic Search order;
  - the install item for its 4 reasons;
  - unsupported;
  - the install item absent otherwise;
  - the install page URL.

  Add:
  - "the entries in English and Spanish, with separators, in v0.1.0's order" (the data-model table);
  - "every enabled item has an intent and every disabled one has none";
  - "MenuIntent has exactly the seven intents; none approves or abandons" (FR-014).
- [X] T031 [US3] Reduce `macos/NEOTests/StatusMenuTests.swift` to rendering tests:
  - "the menu does not enable items automatically" (kept);
  - "the full menu in English and Spanish, ignoring separators" (kept: `makeMenu(entries:perform:)` from
    `MenuViewModel.entries` built on fakes, with the same expected titles);
  - "choosing each rendered item performs its intent" (the rendering half of the split test);
  - "titles, order, enabled flags and separators match the entries".

  The 14 moved tests are deleted here only after T030 has them under the same names.

### Implementation

- [X] T032 [US3] Create `macos/NEO/ViewModels/MenuViewModel.swift` with `MenuEntry`, `MenuItem`,
  `MenuIntent`, `installPage`, `offersInstall(status:mode:)` and `entries`, moving the logic from
  `StatusMenu` unchanged (data-model *Entry order*). It imports only Foundation, Observation and
  NEOCore. Leave `perform(_:)` as a stub until T035. Make T030's entry tests pass.
- [X] T033 [US3] Change `macos/NEO/Views/StatusMenu.swift`:
  - `makeMenu(entries: [MenuEntry], perform: @escaping @MainActor (MenuIntent) -> Void) -> NSMenu`
    builds a plain-title disabled item, a `ClosureMenuItem` or a separator, and sets
    `autoenablesItems = false`;
  - remove `installPage`, `offersInstall` and the 12-parameter `makeMenu`.

  `NEOHostingView` builds its menu from a `MenuViewModel` it is given. Make T031 pass.

**Checkpoint**: menu rules are tested without AppKit; the rendered menu is the same.

---

## Phase 7: User Story 4 — user actions through one place (Priority: P2)

**Goal**: each user action is a `MenuIntent` performed by `MenuViewModel`. The dialogs only return
values (FR-015 to FR-018; research M6).

**Independent Test**: the intent tests in `MenuViewModelTests` pass with fakes.

### Tests first

- [X] T034 [US4] Add one test per intent to `macos/NEOTests/MenuViewModelTests.swift`, following the
  data-model table *What each intent does*:
  - `refresh` → one `requestRefresh`;
  - `chooseProject` with an answer → `updateTarget(path, current feature id or "")`, with `current` set
    to the stored project; cancelled → no call;
  - `chooseFeature` with an answer → `updateTarget(current project or "", text exactly as typed,
    spaces included)`; cancelled → no call;
  - `setAIDevPath` with an answer → `updateAIDevPath(path)`, with `current` set to the manual path;
    cancelled → no call;
  - `useAutomaticSearch` → `updateAIDevPath(nil)`;
  - `openInstallPage` → `open(installPage)` exactly;
  - `quit` → one `quit`.

### Implementation

- [X] T035 [US4] Implement `MenuViewModel.perform(_:)` with `TargetDialogPresenting`, `AppEffects`,
  `ObservationService` and `ObservationPreferences`. Make T034 pass.
- [X] T036 [P] [US4] Change `macos/NEO/Views/TargetDialogs.swift` to implement `TargetDialogPresenting`:
  - `chooseProject(current:)`, `chooseFeature(current:)` and `chooseAIDev(current:)` return the
    choice or `nil`;
  - every panel and alert setting and `whileActive` stay identical (FR-017);
  - remove `settings` and `refresher`.

  Create `macos/NEO/Views/AppKitEffects.swift`, with `open` through `NSWorkspace.shared.open` and `quit`
  through `NSApplication.shared.terminate(nil)`. After this, `check-architecture.sh` reports nothing.

**Checkpoint**: views no longer call services.

---

## Phase 8: User Story 5, rest, and User Story 6, wiring — composition root and G8 in CI

- [X] T037 [US5] Rewrite `macos/NEO/App/AppDelegate.swift` as a composition root only (FR-026).
  - Keep the launch order of data-model.md:
    1. test-host check;
    2. single instance;
    3. the controller shows `.initial` at once, through `NEOViewModel` with the initial snapshot;
    4. the client gets the stored manual path;
    5. create `LiveUpdater`, `StatusRefresher`, `SystemEventsAdapter`, `NEOViewModel` (with
       `LiveScreens`), `TargetDialogs`, `AppKitEffects`, `MenuViewModel` and `NotchWindowController`;
    6. `viewModel.start()`, then `refresher.start()`.
  - Keep the termination order: `refresher.stop()`, `viewModel.stop()`,
    `ChildProcessRegistry.shared.terminateAll()`.
  - No closures and no menu code.
- [X] T038 [US6] Add G8 to `scripts/ci-gates.sh`, after the G5/G6 block and before G7:
  `gate "G8 Architecture rules"`, then `scripts/test-architecture-gate.sh` and
  `scripts/check-architecture.sh`. Update
  the header comments of `scripts/ci-gates.sh` and `.github/workflows/ci.yml` to read G1–G8.
- [X] T039 [US6] Prove G8 (FR-021, quickstart §2):
  1. Add `import AIDevClient` to `macos/NEO/Views/NotchPanel.swift` and run `check-architecture.sh`.
     Expect exit 1 and the A3 line.
  2. Revert, and check that `git diff --stat` shows no change to the file.
  3. Run `scripts/test-architecture-gate.sh` and expect all cases caught.

  Record the outputs in `evidence.md`.
- [X] T040 [P] [US6] `CLAUDE.md` §8: document G8. Add `scripts/check-architecture.sh` and
  `scripts/test-architecture-gate.sh` to the command list, and change the gates line to "G1–G8".

---

## Phase 9: User Story 1 — no visible change, and polish (Priority: P1)

**Goal**: show that NEO looks and behaves exactly like v0.1.0 (FR-001 to FR-005, SC-001 to SC-007).

- [X] T041 [US1] Run `swift format --in-place --recursive macos/`, then the whole `scripts/ci-gates.sh`
  (G1–G8). Record the full pass and the app-test count, taken from a result bundle as evidence.md
  explains ("How to count"). Check the inventory in `evidence.md`:
  - every kept, adapted and moved test exists by name;
  - the total is the T002 count plus the new tests: the `ObservationSettings` conformance test, the
    refresher's target test, the accessibility posting test, every `NEOViewModelTests` test, the
    `MenuViewModelTests` tests that are not moved, and the rendering tests added to `StatusMenuTests`.
    Moving the 14 rule tests does not change the total.
- [X] T042 [US1] Manual checks on the new build, side by side with v0.1.0 (quickstart §4):
  - spec 001: M1, M2, M3, M4, M5, M7, M8, M9;
  - spec 002: M10, M12, M13, M14, M15, M17.

  Record each result in `evidence.md`. Any difference fails the task and goes back to the owner.

  Done 2026-12-08 to 2026-12-17: all 14 checks pass, no difference from v0.1.0 (VoiceOver still does not
  reach NEO, the known v0.1.0 limitation); evidence in `evidence.md` (manual checks table, M7 images in
  `evidence/`). A scratchpad cleanup on 2026-12-17 damaged the Release build and the sample project;
  both were rebuilt from the same tree before M8 (English), M9, M13, M14 and M17.
- [X] T043 [US1] Idle measurement (quickstart §5): `scripts/measure-idle.sh
  specs/003-mvvm-architecture/evidence/idle`, run on the M1 Pro with live updates on. Record the average
  CPU and memory next to v0.1.0's 0.027 % and 24.5 MB. The goal is CPU < 1 % and memory < 150 MB.
- [X] T044 Write deviations back: if implementation departed from plan.md, research.md or
  data-model.md, update those files (constitution, *Development Workflow*).
  Done 2026-12-08. As each was found:
  - M14, the publish counter (owner's decision);
  - M15, the relayout counter;
  - the helper's name, `observeChanges`;
  - phases 6 and 7 done together.

  At the end:
  - `MenuItem.isEnabled` is computed;
  - the composition root keeps 2 adapter closures;
  - the placement log lines live in `refreshPlacement()`;
  - `start()` places NEO at once.
- [X] T045 Independent review: run `/code-review` on the branch, fix or answer every finding, and
  record the findings and how each was resolved in `evidence.md` (constitution VIII).

  Done 2026-12-17: `/code-review` (high) on the working tree against `dev`: no important issues.
- [X] T046 Jira: comment on ANP-40 to ANP-44 with the evidence for each, and tell the owner. Move a
  ticket to Done only with the evidence linked, and only once the pull request into `dev` is merged.

  Comments posted 2026-12-18 on ANP-40 to ANP-44 (comment ids 10051–10055), owner told. After the
  merge of #9 into `dev` (`6bf1996`), ANP-38 to ANP-44 were moved to Done the same day, each with a
  comment linking the pull request and `evidence.md` (comment ids 10056–10062).

---

## Dependencies and Order

- **Phase 1 → Phase 2 → Phases 3 to 9, in order.** Each phase leaves the app building and every test
  passing (plan *Order of Work*).
- **US6 scripts (Phase 3)** depend only on Phase 2. The G8 wiring (T038) waits until
  `check-architecture.sh` reports nothing (end of T036).
- **US5, Model (Phase 4)** comes before US2: `NEOViewModel` reads `snapshot`.
- **US2 (Phase 5)** comes before US3: `NEOHostingView` must already take a ViewModel when it starts
  building the menu from `MenuViewModel`.
- **US3 (Phase 6)** comes before US4: `perform` and the intents need `MenuIntent`.
- **T037** needs every type from Phases 4 to 7.
- **US1 (Phase 9)** checks the whole result, so it is last.

## Parallel Opportunities

- T003 can run alongside T001 and T002.
- T012 and T013, then T015, T016 and T017.
- T020, then T023, T025 and T026 (different files).
- T029 can run alongside T028.
- T036 can run alongside T035 once T034 is written.
- T040 can run alongside T039.

## Implementation Strategy

1. **Phases 1 and 2**: the baseline and the layout. Stop if the synchronized group needs project
   edits; that would be a plan deviation, to report to the owner.
2. **Phases 3 and 4**: the gate, then the Model. After T019, NEO already runs from one snapshot.
3. **Phases 5 to 7**: one ViewModel per phase. Every phase is a working app.
4. **Phase 8**: the composition root, then G8 starts blocking.
5. **Phase 9**: evidence, review, then the pull request into `dev`, only when the owner asks.

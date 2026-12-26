---

description: "Task list for feature 006: Bubble and Panel"
---

# Tasks: Bubble and Panel (macOS)

**Input**: design documents from `specs/006-bubble-panel/`:
- [spec.md](spec.md), approved 2026-12-21;
- [plan.md](plan.md), approved 2026-12-21;
- [research.md](research.md), with decisions P1–P11;
- [data-model.md](data-model.md);
- contracts: [ai-dev-project-consumption.md](contracts/ai-dev-project-consumption.md),
  [state-map.md](contracts/state-map.md), [ui-surface.md](contracts/ui-surface.md);
- [quickstart.md](quickstart.md).

The work is governed by `.specify/memory/constitution.md` v1.0.0 and
[ADR-007](../../docs/architecture/adr-007-mvvm-app-architecture.md).

**Jira**: ANP-22 (macOS).

**Status**: Approved by the owner on 2026-12-21 ("Sí, apruebo"; declared, unauthenticated assertion).

**Tests**: constitution VII asks for tests.
- In each phase the test tasks come first. Each MUST fail for the expected reason, or fail to compile
  because the type does not exist yet, before the task that makes it pass.
- No test starts the real `ai-dev`. Only `scripts/capture-fixtures.sh` does.

**Evidence**: a task is marked `[X]` only with evidence in `evidence.md`: the command and its result, or the
check and what was observed.

**Hard limits for every task**:
- Nothing approves, abandons, runs an agent or runs a template (FR-017). The patterns of G5 and G6 in
  `scripts/ci-gates.sh` do not change.
- No permission request, no network, no file of ai-dev read (FR-020, FR-025).
- Text from ai-dev or the project reaches a view only through `PlainText` (FR-022).
- Every new text is added in English and Spanish in the same task (FR-023).
- `import Carbon` only in `macos/NEO/Views/PanelHotKey.swift`.

**Git**: no commit, push or merge unless the owner asks. **Jira**: any update is told to the owner.
**⚠️ OWNER**: the task needs the owner at the Mac or their answer first.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task).
- **[Story]**: US1–US5 from spec.md.

---

## Phase 1: Setup

**Purpose**: settle the one risk that could change the design, and get the outputs every test reads.

- [X] T001 ⚠️ OWNER Hardware spike (M24, research P6). Build a throw-away app in the session scratchpad, not
  in the repository: a borderless `.nonactivatingPanel` that can become key. Over a normal and a full-screen
  app, check that it receives keys and that after closing it the previous window receives them without a
  click. Check also whether VoiceOver reaches it. Record the result in `specs/006-bubble-panel/evidence.md`.
  If a check fails, write the fallback of P6 into `plan.md` before going on.
- [X] T002 Extend the watch section of `scripts/capture-fixtures.sh`, before `approval-live`, with real cases
  in `fixtures/ai-dev/v0.7.0/watch/`, each checked with `check_watch_case`:
  - `project-snapshot`: `watch --format json --once` in the sample project;
  - `project-empty`: the same in an empty folder;
  - `project-approval-live`: `watch --format json` while the script approves a feature, then SIGTERM. It needs
    a feature of its own, so the existing `approval-live` case does not change.

  Correct the comment that says NEO never passes `--once`. Capture, and check that existing cases
  differ only in what the README lists as varying (times, dates, `approval-live`) and that no personal data
  appears.
- [X] T003 [P] Add synthetic cases in `fixtures/fake-ai-dev/synthetic/watch/`, with both READMEs:
  - `project-several`: features in every state, two `implemented`, one `state_invalid`, ids whose byte order
    differs from Swift's string order;
  - `project-events`: one of each event of data-model.md, *ProjectSession*;
  - `project-unknown-feature-event`, `project-malformed-setup`, `project-malformed-feature`,
    `project-repeated-id`;
  - `project-hostile-text`: the texts of the spec's *Edge Cases* in ids, activity, labels, commands and
    remediation;
  - `project-once-stopped`: `watch_stopped` with `detail`, exit 1.

  Commands and labels of templates are not in `watch`, so their hostile text is a guide case,
  `synthetic/workflow-guide/hostile-text`.
- [X] T004 Write the replay tests in `macos/NEOKit/Tests/AIDevClientTests/FakeAIDevReplayTests.swift`, then
  extend `fixtures/fake-ai-dev/ai-dev` and its READMEs with exactly `watch --format json` and `watch --format
  json --once`, each reading its case from an environment variable. Any other arguments stay a usage error.

**Checkpoint**: M24's answer is recorded, and the fixtures replay byte for byte.

---

## Phase 2: Foundational (NEO knows the whole project)

**Purpose**: the reads, the engine and the Model that every story uses (FR-001 to FR-007).

### Tests first

- [X] T005 [P] Rewrite `macos/NEOKit/Tests/NEOCoreTests/WatchEventTests.swift` for `ProjectSnapshot`, `ProjectFeature`,
  `artifactsChanged` and `agentsConfigChanged`: every real and synthetic case, and one mutated line per rule
  of contracts/ai-dev-project-consumption.md, *Accepting a `snapshot`*. Add the `--once` table there.
- [X] T006 [P] Create `macos/NEOKit/Tests/NEOCoreTests/ProjectSessionTests.swift` from `LiveSessionTests.swift`:
  keep every sequence, gap, resync and ending case, and add each row of data-model.md, *ProjectSession*.
- [X] T007 [P] Rewrite `macos/NEOKit/Tests/NEOCoreTests/StateEngineTests.swift` for contracts/state-map.md: one
  test per rule, *Naming*, `others`, no chosen feature, an empty project and moments. Add an exhaustive
  comparison with a second, simple implementation over combinations of up to three features (SC-001).
- [X] T008 [P] Update `macos/NEOKit/Tests/AIDevClientTests/AIDevClientTests.swift` and `LiveUpdaterTests.swift`, and
  remove `AIDevClientNextDoctorTests.swift` once its cases exist in T005: exact argument lists, each row of
  the `--once` table, one process per project, the project path carried by each update.
- [X] T009 [P] Update `macos/NEOTests/StatusRefresherTests.swift`: late results of another project are ignored; a new
  chosen feature re-runs the engine at once without restarting live updates; approval of any feature; none at
  launch, after a project change or from a snapshot; the snapshot's `project` is nil after a failed read.

### Implementation

- [X] T010 Add `macos/NEOKit/Sources/NEOCore/ProjectSnapshot.swift`, and change `WatchEvent.swift` and
  `SetupReport.swift` (validation of an embedded object) to pass T005.
- [X] T011 Replace `macos/NEOKit/Sources/NEOCore/LiveSession.swift` with `ProjectSession.swift` to pass T006.
- [X] T012 Change `Observation.swift`, `EngineInputs.swift`, `NEOStatus.swift` and `StateEngine.swift` in
  `macos/NEOKit/Sources/NEOCore/` to pass T007. Remove `FeatureReads`, `nextStepUnreadable` and
  `environmentUnreadable`.
- [X] T013 Change `macos/NEOKit/Sources/AIDevClient/AIDevClient.swift` (one read) and `LiveUpdater.swift` (by
  project) to pass T008.
- [X] T014 Change `macos/NEO/Model/StatusRefresher.swift`, `ObservationSnapshot.swift` and `LiveUpdating.swift` to pass
  T009.
- [X] T015 Update `macos/NEO/ViewModels/StatusText.swift`, `macos/NEO/Localizable.xcstrings` and
  `macos/NEOTests/StatusTextTests.swift` (tests first) with the table *Status text* of contracts/ui-surface.md,
  and repair the remaining tests in `macos/NEOTests/` that used the removed types.
- [X] T016 Run `scripts/ci-gates.sh`. Then run NEO on the sample project and check M26 with live updates and
  with the wrapper of research P11. ⚠️ OWNER: M26 moves a feature with `ai-dev workflow approve`, which the
  developer runs.

**Checkpoint**: NEO's face and menu follow the whole project. This can be tried before any new window exists.

---

## Phase 3: User Story 1 - NEO watches the whole project (P1) 🎯 MVP

**Goal**: the bubble says which feature needs attention and why.

**Independent Test**: M25 and M26.

- [X] T017 [P] [US1] Create `macos/NEOKit/Tests/NEOCoreTests/PanelLayoutTests.swift`: bubble and panel under the notch
  wing and the pill, at both screen edges, on a small display and with a long text (research P7).
- [X] T018 [P] [US1] Create `macos/NEOTests/BubbleViewModelTests.swift`: shown after 200 ms with an injected clock, not
  shown when the pointer leaves earlier, hidden while the panel is open (an injected value until T029) or NEO
  has no placement, one line of
  plain text for the hostile case.
- [X] T019 [US1] Add `macos/NEOKit/Sources/NEOCore/PanelLayout.swift` and `Placement.visibleFrame` in
  `NotchLayout.swift` to pass T017.
- [X] T020 [US1] Add `macos/NEO/ViewModels/BubbleViewModel.swift` to pass T018.
- [X] T021 [US1] Add `macos/NEO/Views/BubbleWindowController.swift` and a tracking area that works while another app
  is active in `NEOHostingView.swift`; connect them in `macos/NEO/App/AppDelegate.swift`. Test in
  `macos/NEOTests/PanelWindowTests.swift` that the bubble ignores the pointer and can never become key.
- [X] T022 [US1] Check M25 and record it.

**Checkpoint**: user story 1 is complete.

---

## Phase 4: User Story 2 - The panel says what to do next (P1)

**Goal**: a click opens the panel with ai-dev's guidance for the chosen feature.

**Independent Test**: the Now tab matches `ai-dev workflow guide` in each workflow state.

- [X] T023 [P] [US2] Add tests to `macos/NEOKit/Tests/AIDevClientTests/AIDevClientTests.swift` for the guide: exact
  arguments with `--`, an id such as `--help`, exit 2, a timeout and unreadable output.
- [X] T024 [P] [US2] Create `macos/NEOTests/GuideReaderTests.swift` for each rule of research P5: nothing is read while
  hidden, each change that causes a new read, artifact size and time that do not, dropped answers, "updating",
  failures, and "Refresh Now" reading again only while shown.
- [X] T025 [P] [US2] Create `macos/NEOTests/PanelViewModelTests.swift`: open, close and toggle; Now on each opening; the
  guide shown and hidden with the tab; hidden during a dialog, when `toggle` does nothing; a new placement
  moves the open panel, and no placement closes it; no snapshot, failure or approval opens it or asks for the
  keyboard (FR-021); no intent that changes ai-dev's state.
- [X] T026 [P] [US2] Create `macos/NEOTests/PanelRowsTests.swift` for Now: every value of each guide fixture is present
  and equal (SC-004), the status text uncut, each situation of the table *States of each tab*, hostile text
  (SC-008). Add `PlainText.multiline` cases to `macos/NEOKit/Tests/NEOCoreTests/PlainTextTests.swift`.
- [X] T027 [US2] Add `guide(project:featureID:)` to `macos/NEOKit/Sources/AIDevClient/AIDevClient.swift` and `multiline`
  to `macos/NEOKit/Sources/NEOCore/PlainText.swift`.
- [X] T028 [US2] Add `macos/NEO/Model/GuideReader.swift` and its port in `macos/NEO/ViewModels/Ports.swift` to pass T024.
- [X] T029 [US2] Add `macos/NEO/ViewModels/PanelViewModel.swift` and `PanelRows.swift` (Now) to pass T025 and T026, with
  the texts in `macos/NEO/Localizable.xcstrings`.
- [X] T030 [US2] Add `macos/NEO/Views/PanelWindow.swift`, `PanelWindowController.swift` and `PanelView.swift`, following
  the result of T001: placement, following NEO when the displays change, closing by Escape, a second click or a click outside (a mouse-down monitor
  only while open; a secondary click on NEO does not close it), content released on closing, light and dark, no animation. Extend
  `macos/NEOTests/PanelWindowTests.swift` for style, level and who can become key.
- [X] T031 [US2] Open the panel from `NEOHostingView.swift` (primary click and VoiceOver press) and from "Open Panel" in
  `macos/NEO/ViewModels/MenuViewModel.swift`, with tests first in `MenuViewModelTests.swift`,
  `StatusMenuTests.swift` and `AccessibilityTests.swift`. Hide the panel during `TargetDialogs`. Connect all in
  `AppDelegate.swift`.
- [X] T032 [US2] Add copying a command to `macos/NEO/Views/AppKitEffects.swift` and its port, with a test that the copied
  text is the shown single line (research P10).
- [X] T055 [US2] Add the known folders to the `PATH` ai-dev receives (FR-026, added on 2026-12-22): tests in
  `macos/NEOKit/Tests/AIDevClientTests/AIDevLocatorTests.swift`, then `AIDevLocator.swift` and
  `AIDevClient.swift`.
- [X] T033 [US2] Compare the Now tab with `ai-dev workflow guide` for each state of the sample project, and check M24
  again on the real panel. Record both.

**Checkpoint**: NEO answers "what do I do next" without a terminal.

---

## Phase 5: User Story 3 - All the features at a glance (P2)

**Goal**: list every feature and choose one.

**Independent Test**: the list matches `ai-dev watch --once`, and choosing a row changes Now.

- [X] T034 [US3] Add tests to `macos/NEOTests/PanelRowsTests.swift` and `PanelViewModelTests.swift`: order, state, next
  step and marks of each feature; no features; 200 features; a feature added or removed while open, keeping the
  highlight on the same feature; choosing one stores it and moves to Now.
- [X] T035 [US3] Implement them in `macos/NEO/ViewModels/PanelRows.swift`, `PanelViewModel.swift` and
  `macos/NEO/Views/PanelView.swift`, with a symbol and a text for each mark.
- [X] T036 [US3] Check the independent test of the story in the app, with a restart in between, and M26 again
  with the Features tab open (SC-002; ⚠️ OWNER for its `workflow approve`). Record both.

---

## Phase 6: User Story 4 - Agents and environment (P2)

**Goal**: explain who does each step and what fails in the environment.

**Independent Test**: each value of the `setup show` and `doctor` fixtures is shown.

- [X] T037 [US4] Add tests to `macos/NEOTests/PanelRowsTests.swift` for Agents (configured, not configured, warnings,
  invalid with reasons) and Environment (all pass, some fail, only one integration fails) with every fixture,
  including hostile text.
- [X] T038 [US4] Implement both tabs in `macos/NEO/ViewModels/PanelRows.swift` and `macos/NEO/Views/PanelView.swift`.
- [ ] T039 [US4] Check M27: four tabs in light and dark, at an edge, with a display change, with 200 features, and the
  opening time (SC-003). Record it.

---

## Phase 7: User Story 5 - Everything from the keyboard (P2)

**Goal**: no pointer needed, with an optional global shortcut.

**Independent Test**: M28.

- [X] T040 [P] [US5] Add tests to `macos/NEOTests/PanelViewModelTests.swift` for every row of *Keys while the panel has
  the keyboard* in contracts/ui-surface.md.
- [X] T041 [P] [US5] Create `macos/NEOKit/Tests/NEOCoreTests/PanelShortcutTests.swift` and
  `macos/NEOTests/ShortcutViewModelTests.swift`: at least one of Command, Control or Option; none at first; a
  refused shortcut keeps the previous one; remove; restore at launch; a bad stored value counts as none; the
  shortcut only sends `toggle`.
- [X] T042 [P] [US5] Add rule A6 and the new names of A4 to `scripts/test-architecture-gate.sh`, see it fail, then to
  `scripts/check-architecture.sh`. In the same task, write the approved exception into `CLAUDE.md` §3 rule 8.
- [X] T043 [US5] Implement the key map in `macos/NEO/ViewModels/PanelViewModel.swift` and `macos/NEO/Views/PanelView.swift`:
  visible highlight, scrolling into view, a long row scrolls first, one VoiceOver label per row, the selected
  tab announced.
- [X] T044 [US5] Add `macos/NEOKit/Sources/NEOCore/PanelShortcut.swift`, `macos/NEO/Model/ShortcutSettings.swift` and
  `macos/NEO/ViewModels/ShortcutViewModel.swift` to pass T041.
- [X] T045 [US5] Add `macos/NEO/Views/PanelHotKey.swift` (research P9: exclusive; the new one before releasing the old
  one) and `ShortcutDialog.swift`, the menu items of contracts/ui-surface.md with their tests, and connect
  them in `AppDelegate.swift`.
- [X] T046 [US5] ⚠️ OWNER Check M28, M29 and M30 (VoiceOver in English and Spanish). If VoiceOver does not reach the
  panel, apply the fallback of research P6 and check again. Record them.

**Checkpoint**: all stories are complete.

---

## Phase 8: Polish

- [X] T047 [P] Update `CLAUDE.md`: §4 (commands and the project-wide watch), §5
  (the priority map) and §8 (G8's new rule).
- [X] T048 [P] Update `README.md`, `README.es.md`, `CHANGELOG.md` and `CHANGELOG.es.md`. In
  `specs/005-adapter-fixtures/evidence.md`, add that the Python halves moved to ANP-46 and ANP-47.
- [X] T049 Run `scripts/ci-gates.sh` on the final tree and record the result.
- [X] T050 ⚠️ OWNER Check M31 and M32. The developer runs the approval of M32.
- [X] T051 Measure idle use (SC-007) as quickstart.md §4 says and record it.
- [X] T052 Check SC-001 to SC-008 and FR-001 to FR-026 against `evidence.md`.
- [X] T053 Run `/code-review` on the branch. Record each finding and its resolution.
- [ ] T054 ⚠️ OWNER With the owner's go-ahead: commit, push `feature/006-bubble-panel` and open a pull request into
  `dev`. After the merge, comment on ANP-22 with the evidence, move it to Done, and close its sprint if all its
  tickets are Done, telling the owner. Comment on ANP-13 and ANP-20 what this feature already covers.

---

## Dependencies and Execution Order

- **Phase 1**: T001 can run at any time before T030, but goes first because it can change the plan. T002 and
  T003 are independent. T004 follows both.
- **Phase 2**: follows T002–T004. T005–T009 in parallel, then T010 → T011 → T012 → T013 → T014 → T015 → T016.
  The package does not build between T010 and T013, nor the app between T010 and T015.
- **US1**: follows Phase 2.
- **US2**: follows Phase 2 and T019. It also needs T001. Its panel hides the bubble, so T031 follows T020.
- **US3 and US4**: follow US2. They edit the same files, so they go one after the other.
- **US5**: T041, T042 and T044 need only Phase 2. T040, T043 and T045 follow US2; T046 follows US3 and US4.
- **Polish**: T047 and T048 after US5; T049 to T054 in order.

## Parallel Opportunities

- T002 and T003; T005 to T009; T017 and T018; T023 to T026; T040 to T042; T047 and T048.

## Implementation Strategy

1. **MVP**: Phases 1 to 3. NEO already warns about any feature. Stop and try it.
2. **Add US2**, the most useful part of the panel. Stop and try it.
3. **Add US3 and US4**, two more lists over the same window.
4. **Add US5**, then polish, measure, review and open the pull request.

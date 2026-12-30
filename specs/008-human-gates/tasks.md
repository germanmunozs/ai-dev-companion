---

description: "Task list for feature 008: Approve and Abandon from the Panel"
---

# Tasks: Approve and Abandon from the Panel (macOS)

**Input**: design documents from `specs/008-human-gates/`:
- [spec.md](spec.md) and [plan.md](plan.md), approved 2026-12-27;
- [research.md](research.md), with decisions H1–H10;
- [data-model.md](data-model.md);
- [contracts/ui-surface.md](contracts/ui-surface.md);
- [quickstart.md](quickstart.md).

The work is governed by `.specify/memory/constitution.md` v1.0.0 and
[ADR-007](../../docs/architecture/adr-007-mvvm-app-architecture.md).

**Jira**: ANP-25 and ANP-26 (macOS).

**Status**: Approved by the owner on 2026-12-27 ("Sí, apruebo"; declared, unauthenticated assertion).

**Tests**: constitution VII asks for tests.
- In each phase the test tasks come first. Each MUST fail for the expected reason, or fail to compile because the type
  does not exist yet, before the task that makes it pass.
- No test starts the real `ai-dev` or the real git: they use `fixtures/fake-ai-dev/ai-dev` and `fixtures/fake-git/git`.

**Evidence**: a task is marked `[X]` only with evidence in `evidence.md`: the command and its result, or the check and
what was observed.

**Hard limits for every task**:
- **Claude never runs a real `workflow approve` or `workflow abandon`, and never presses Confirm in a real NEO.** Only the
  owner does, and only in the throw-away project of quickstart.md §2.
- Nothing runs before Confirm, and one Confirm runs one command (FR-007, FR-010).
- What is run is the `GateCommand` that was shown (FR-005).
- "Applied" only with `transition_applied` (FR-013). An unclear answer is "unknown" (FR-014).
- The approver never reaches a log (FR-022). Neither do the reason and the command.
- No shell, no network, no file of ai-dev or of the project read or written (FR-010, FR-017).
- Text from ai-dev, git or the project is plain text (FR-023).
- Every new text is added in English and Spanish in the same task (FR-025).

**Git**: no commit, push or merge unless the owner asks. **Jira**: any update is told to the owner.
**⚠️ OWNER**: the task needs the owner at the Mac or their answer first.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task).
- **[Story]**: US1–US4 from spec.md.

---

## Phase 1: Setup (gates)

**Purpose**: decide where the commands may exist before any code can build them.

- [X] T001 In `scripts/test-architecture-gate.sh`, add the failing cases for A4: `ApproverSettings`, `ApproverPreferences`,
  `ApproverSource` and `DecisionService` named in `Views/`. Run it and see them fail.
- [X] T002 In `scripts/check-architecture.sh`, add those names to A4. In `scripts/ci-gates.sh`, narrow G5 as research H9 says:
  `"approve"` and `"abandon"` only in `NEOCore/GateCommand.swift`; `"agent"` nowhere; git as a program only in
  `AIDevClient/GitIdentity.swift`, and `/usr/bin/git` nowhere; the call that confirms a decision only in
  `Views/DecisionView.swift`. Prove each search with a deliberate violation in a temporary copy, and record it in
  `specs/008-human-gates/evidence.md`.
- [X] T003 Update `CLAUDE.md`: §3 rule 3 (where both actions live; Confirm is its button or ⌘Return, never Return alone), §4 (what NEO runs today, with git's one reading) and §8
  (G5 and A4).

**Checkpoint**: `scripts/ci-gates.sh` passes on the unchanged app.

---

## Phase 2: Foundational (pure rules)

**Purpose**: the command, the verdict and the celebration, without macOS or processes.

- [X] T004 [P] Tests in `macos/NEOKit/Tests/NEOCoreTests/WorkflowStateTests.swift`: `next` for the seven states (FR-003).
- [X] T005 [P] Tests in `macos/NEOKit/Tests/NEOCoreTests/GateCommandTests.swift`:
  - the arguments equal each valid `argv` of `fixtures/ai-dev/v0.7.0/workflow-approve` and `workflow-abandon`;
  - no command without an approver, nor without a reason to abandon; only spaces count as missing (FR-006);
  - typed text is cleaned to one line, and the clean text is in both the arguments and the display;
  - the display has every argument in order; quotes, `$`, backquotes, spaces, a leading `-`, an empty text, line breaks,
    `U+202E` and `U+200B` are visible and unambiguous (FR-023).
- [X] T006 [P] Tests in `macos/NEOKit/Tests/NEOCoreTests/GateRunTests.swift`: every row of data-model.md, *GateRun*, with every
  fixture of spec 005 (FR-013, FR-014).
- [X] T007 [P] Tests in `macos/NEOKit/Tests/NEOCoreTests/ApprovalLogTests.swift`: the same approval from both sources, in both
  orders, counts once; another feature, or the same one after 60 s, counts again; a change of project empties it (FR-016).
- [X] T008 [P] Add `next` to `macos/NEOKit/Sources/NEOCore/WorkflowState.swift`.
- [X] T009 Create `macos/NEOKit/Sources/NEOCore/GateCommand.swift`, with the cleaning of typed text and the display (H3).
- [X] T010 [P] Create `macos/NEOKit/Sources/NEOCore/GateRun.swift`: the result, the warnings and the verdict.
- [X] T011 [P] Create `macos/NEOKit/Sources/NEOCore/ApprovalLog.swift`.

**Checkpoint**: `swift test --package-path macos/NEOKit` passes.

---

## Phase 3: User Story 3 - NEO knows the approver (P1)

**Goal**: the right approver for each project, without the user typing it. The menu's dialog comes in Phase 7, because it
uses the window of Phase 4.

**Independent Test**: every case of research H7 with the fake git, and what is saved per project.

### Tests

- [X] T012 [US3] Create `fixtures/fake-git/git`, a script that answers only `config --null --get user.email`, with a value, none,
  a failure or a delay, and records its arguments and `GIT_…` variables. Tests in
  `macos/NEOKit/Tests/AIDevClientTests/GitIdentityTests.swift`: the search order; `/usr/bin/git` never chosen, not even when
  it is the only one; no git; exit codes 1 and 128; two values, an empty one, one that is not UTF-8; more than 3 s;
  exact arguments; the project's folder as the working one; no `GIT_…` variables (FR-018 to FR-020).
- [X] T013 [P] [US3] Tests in `macos/NEOTests/ApproverSettingsTests.swift`: saved per project, also after a restart; forgetting
  returns to git's; a damaged value counts as none; git is asked only when nothing is saved (FR-019, FR-022).

### Implementation

- [X] T014 [US3] Create `macos/NEOKit/Sources/AIDevClient/GitIdentity.swift` on `ProcessRunner`. A failure is logged without the
  value or git's text.
- [X] T015 [US3] Create `macos/NEO/Model/ApproverSettings.swift`: `ApproverPreferences`, its `UserDefaults` form with
  `approver.byProject`, and `ApproverSource`, which gives the value and `saved`, `git` or `none`.

**Checkpoint**: the package and the app pass their tests. Nothing is visible yet.

---

## Phase 4: User Story 1 - Approve the next step (P1) 🎯 MVP

**Goal**: approve from the panel, after reading exactly what will be run.

**Independent Test**: each scenario of US1 with fakes, then M40 by the owner.

### Tests

- [X] T016 [US1] Tests in `macos/NEOKit/Tests/AIDevClientTests/AIDevClientTests.swift`: `run` starts one process with exactly the
  command's path and arguments, in the project's folder, with the fake ai-dev, also for a feature called `004-$(touch x)`;
  standard error is kept (FR-010, FR-012); nothing about the approver, the reason or the command is logged.
- [X] T017 [US1] Tests in `macos/NEOTests/StatusRefresherTests.swift`: an approval reported by a result celebrates; the same one
  through live updates does not celebrate again; one of another project is ignored; waiting for a reading ends only after
  one that started later, also if one was running (FR-015, FR-016).
- [X] T018 [US1] In `macos/NEOTests/Fakes.swift`, add fakes for the decision service and the approver source, which can answer
  late. Tests in `macos/NEOTests/DecisionViewModelTests.swift`:
  - nothing runs on opening, typing, cancelling, or closing in any way (FR-004, FR-007);
  - Confirm runs exactly the command shown, once, also when pressed twice (FR-005, FR-010, FR-011);
  - the approver arrives late, and does not replace what the user typed; without one, Confirm is not available;
  - a changed approver is saved only on Confirm (FR-021);
  - choosing another feature or project closes `editing`, and not `running` or `finished`;
  - the result, then the state of a newer reading; approving any step but the last does not celebrate.
- [X] T019 [P] [US1] Tests in `macos/NEOTests/PanelRowsTests.swift` and `macos/NEOTests/PanelViewModelTests.swift`: the Approve row only
  in Now, for a chosen, readable and non-final feature, directly after the status (FR-001, FR-003); opening the panel in
  every way, and Return right after, opens no dialog (FR-002); two dialogs open at once keep the panel hidden until
  both close.
- [X] T020 [P] [US1] Tests in `macos/NEOTests/DialogWindowTests.swift`: Return does not confirm; ⌘Return does, only when Confirm is
  available; Escape cancels; ⌘C, ⌘V, ⌘X, ⌘A and ⌘Z reach the text field; the window cannot be closed while running; it
  can appear in the current space, also in full screen; after it, the panel returns, and the previous app gets the keyboard
  when the panel closes. Effects are closures, so no test activates an app.
- [X] T021 [P] [US1] Tests in `macos/NEOTests/StatusTextTests.swift` and `macos/NEOTests/LocalizationCatalogTests.swift`: the texts of
  contracts/ui-surface.md for approving and for every result, in both languages, with the notice about what ai-dev writes
  and does not verify (FR-008); ai-dev's texts verbatim (FR-012).

### Implementation

- [X] T022 [US1] Add `run(_:project:)` to `macos/NEOKit/Sources/AIDevClient/AIDevClient.swift`.
- [X] T023 [US1] In `macos/NEO/Model/StatusRefresher.swift`, use `ApprovalLog` for both sources and offer the wait for a newer
  reading.
- [X] T024 [US1] Create `macos/NEO/Model/DecisionService.swift`: run, report an approval that reached `approved`, read again.
- [X] T025 [US1] Add the ports to `macos/NEO/ViewModels/Ports.swift` and create `macos/NEO/ViewModels/DecisionViewModel.swift` with the
  phases of data-model.md.
- [X] T026 [US1] Add `decide` and its row to `macos/NEO/ViewModels/PanelRows.swift`, and the count of open dialogs to
  `macos/NEO/ViewModels/PanelViewModel.swift`.
- [X] T027 [US1] Add the texts to `macos/NEO/ViewModels/StatusText.swift` and `macos/NEO/Localizable.xcstrings`.
- [X] T028 [US1] Create `macos/NEO/Views/DialogWindowController.swift` and `macos/NEO/Views/DecisionView.swift` (H1, H2), with labels for
  the screen reader, the result announced and no meaning given only by color (FR-024). Connect them in
  `macos/NEO/App/AppDelegate.swift`.
- [X] T029 [US1] Build NEO as quickstart.md §2 says, outside temporary folders, and prepare the throw-away project, state records
  included.
- [X] T030 ⚠️ OWNER [US1] Check first the keyboard of the window: it gets it from the panel, ⌘Return, Escape and paste work,
  the panel returns when it closes, and the previous app has the keyboard after the panel; repeat it over an app in full
  screen. Then M40. Record both in `specs/008-human-gates/evidence.md`. If the keyboard fails,
  solve it before going on.

**Checkpoint**: NEO approves. Stop and try it.

---

## Phase 5: User Story 2 - Abandon a feature (P1)

**Goal**: abandon with a written reason, knowing that it cannot be undone.

**Independent Test**: each scenario of US2 with fakes, then M42 by the owner.

- [X] T031 [US2] Tests in `macos/NEOTests/DecisionViewModelTests.swift`, `macos/NEOTests/PanelRowsTests.swift` and
  `macos/NEOTests/StatusTextTests.swift`: Confirm waits for the reason, and only spaces are not one; no reason is ever
  proposed; the target is always `abandoned`; the "cannot be undone" notice; no row for a final feature; the result shows
  the state ai-dev says it left, even if NEO showed another; abandoning never celebrates.
- [X] T032 [US2] Add the Abandon row and dialog to `macos/NEO/ViewModels/PanelRows.swift`, `macos/NEO/ViewModels/DecisionViewModel.swift`
  and `macos/NEO/Views/DecisionView.swift`, with their texts in both languages.

**Checkpoint**: both decisions work with fakes.

---

## Phase 6: User Story 4 - Never be told something that is not proven (P1)

**Goal**: NEO says what it knows, and nothing more.

**Independent Test**: every outcome and failure replayed with the fake ai-dev.

- [X] T033 [US4] Tests in `macos/NEOTests/DecisionViewModelTests.swift`: while the dialog is open the state changes, becomes
  unreadable, the feature disappears, the project cannot be read, the state changes back, or NEO does not know which
  ai-dev to use: Confirm and its reason follow (FR-009); opening without live updates asks for a reading.
- [X] T034 [P] [US4] Tests in `macos/NEOKit/Tests/AIDevClientTests/AIDevClientTests.swift`: exit code 2 after a committed decision,
  unreadable output, no answer in time, too much output, an end by a signal and a missing executable, each run once and
  never repeated.
- [X] T035 [US4] Tests in `macos/NEOTests/DecisionViewModelTests.swift`: the four verdicts with their texts, the missing artifacts and
  ai-dev's warnings; "Reading…" until the newer reading; that reading fails; a change after it is
  shown too (FR-012 to FR-015).
- [X] T036 [US4] Complete `macos/NEO/ViewModels/DecisionViewModel.swift`, `macos/NEO/Views/DecisionView.swift` and
  `macos/NEOKit/Sources/AIDevClient/AIDevClient.swift` until T033 to T035 pass.
- [X] T037 ⚠️ OWNER Check M41 to M44 and record them.

**Checkpoint**: the dialog tells the truth in every case.

---

## Phase 7: User Story 3, second part - The approver in the menu (P1)

**Goal**: see and change the approver of the project without deciding anything.

**Independent Test**: M45.

- [X] T038 [US3] Tests in `macos/NEOTests/ApproverViewModelTests.swift`, `macos/NEOTests/MenuViewModelTests.swift` and
  `macos/NEOTests/StatusMenuTests.swift`: the item is after "Feature…", without the value, and not available without a
  project; opening the menu does not run git; Save, Cancel and "Use Git's Value"; an empty value is not saved; no menu
  intent leads to a decision (FR-002, FR-021).
- [X] T039 [US3] Create `macos/NEO/ViewModels/ApproverViewModel.swift` and `macos/NEO/Views/ApproverView.swift` in the window of
  T028, add the item to `macos/NEO/ViewModels/MenuViewModel.swift` with its texts in both languages, and connect them in
  `macos/NEO/App/AppDelegate.swift`.
- [X] T040 ⚠️ OWNER [US3] Check M45 and record it.

**Checkpoint**: every user story is complete.

---

## Phase 8: Polish and Close

- [X] T041 [P] Update `CLAUDE.md` §6 (the new types, the window and the composition).
- [X] T042 [P] Update `README.md`, `README.es.md`, `CHANGELOG.md` and `CHANGELOG.es.md`.
- [X] T043 Run `scripts/ci-gates.sh` on the final tree. Put deliberate faults, one at a time, in a temporary copy of the new
  files and check that a test catches each one. Record both.
- [X] T044 Run `/code-review` and `/security-review` on the branch. Record each finding and its resolution, and repeat T043's
  gates after the fixes.
- [X] T045 ⚠️ OWNER Check M46 on the final build, and repeat M40 if the review changed the dialog or the run. Record them.
- [X] T046 Measure idle use (SC-008) as quickstart.md §4 says and record it.
- [X] T047 Check SC-001 to SC-008 and FR-001 to FR-026 against `specs/008-human-gates/evidence.md`.
- [ ] T048 ⚠️ OWNER With the owner's go-ahead: commit, push `feature/008-human-gates` and open a pull request into `dev`. After the
  merge, comment on ANP-25 and ANP-26 with the evidence and move them to Done, telling the owner. Sprint 7 stays open for
  ANP-24 (spec 009).

---

## Dependencies and Execution Order

- **Phase 1**: T001 before T002. All of it before T009 and T014.
- **Phase 2**: T004–T007 in parallel; then T008, T010 and T011 in parallel with T009.
- **US3, first part**: follows Phase 2. T012 before T014; T013 before T015.
- **US1**: follows US3's first part. T016–T021 before T022–T028; T022 to T026 in order; T027 before T028.
- **US2** and **US4**: follow US1, one after the other, because they edit the same files.
- **US3, second part**: follows T028. It can go before US2 if that helps.
- **Polish**: T041 and T042 after Phase 7; T043 to T048 in order.

## Parallel Opportunities

- T004 to T007; T008, T010 and T011; T013 with T012; T019, T020 and T021; T034 with T033; T041 and T042.

## Implementation Strategy

1. **MVP**: Phases 1 to 4. NEO approves with git's approver. Stop and try it.
2. **Add US2 and US4**, and check them together in one session with the owner.
3. **Add the menu's dialog**, then polish, review, measure and open the pull request.

---

description: "Task list for feature 004: State Engine with the Priority Map"
---

# Tasks: State Engine with the Priority Map (macOS)

**Input**: design documents from `specs/004-state-engine/`:
- [spec.md](spec.md), approved 2026-12-18;
- [plan.md](plan.md), approved 2026-12-18;
- [research.md](research.md), with decisions E1–E10;
- [data-model.md](data-model.md);
- [contracts/ai-dev-next-doctor-consumption.md](contracts/ai-dev-next-doctor-consumption.md);
- [contracts/state-map.md](contracts/state-map.md);
- [quickstart.md](quickstart.md).

The work is governed by `.specify/memory/constitution.md` v1.0.0 and
[ADR-007](../../docs/architecture/adr-007-mvvm-app-architecture.md).

**Jira**: ANP-21.

**Status**: Approved by the owner on 2026-12-18 ("Sí, apruebo"; declared, unauthenticated assertion).

**Tests**: constitution VII and spec FR-014 ask for tests.
- Within each phase, the test tasks come first. Each MUST fail for the expected reason, or fail to
  compile because the type does not exist yet, before the task that makes it pass.
- NEOKit tests run with `swift test --package-path macos/NEOKit`. App tests use Swift Testing in
  `macos/NEOTests/` and run with
  `xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' test`.
- No test starts the real `ai-dev`. Only `scripts/capture-fixtures.sh` does, and it is a developer
  tool.
- Tests that measure time anchor lower bounds on an instant taken before the cause, never on another
  arrival (spec 002 note `liveupdater-orphan-watch.md`). Engine tests pass `now` explicitly and never
  sleep.

**Evidence**: a task is marked `[X]` only with evidence recorded in `evidence.md`: the command run
and its result, or the manual check and what was observed.

**Git**: no commit, push or merge unless the owner asks. **Jira**: any update is told to the owner.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task).
- **[Story]**: US1–US5 from spec.md.

---

## Phase 1: Setup (fixtures and the fake ai-dev)

**Purpose**: the real and synthetic outputs that every later test reads (research E10).

- [X] T001 Extend `scripts/capture-fixtures.sh` to capture `workflow next --format json -- <id>` into
  `fixtures/ai-dev/<version>/workflow-next/<case>/{argv,exit,stdout,stderr}`.
  - Cases: `draft`, `specified`, `planned`, `tasked`, `implemented`, `approved`, `abandoned`;
    `artifacts-inconsistent` (delete `plan.md` of a `planned` feature in the throw-away project);
    `feature-unknown`; `state-invalid`; `usage-whitespace-id` (exit 2).
  - Also `doctor --format json` into `doctor/<case>/`. Cases: `codex-integration-only`, the throw-away
    project with Claude's Spec Kit integration only; `not-a-repository`, a temporary directory that is
    not a git repository.
  - Keep the `--keep-project` mode working.
- [X] T002 Run `scripts/capture-fixtures.sh ~/.local/bin/ai-dev` with ai-dev v0.7.0. Check that only
  `fixtures/ai-dev/v0.7.0/` appears in `git status`, and that each `stdout` matches research E1/E3
  (`codex-integration-only`: exit 1, `not_ready`, only `codex-integration` failing). Record the
  version JSON and the case list in `evidence.md`.
- [X] T003 [P] Add `fixtures/ai-dev/v0.7.0/README.md` and `README.es.md`: version, date, how they were
  captured and the case list, in the style of `fixtures/ai-dev/v0.5.2/README.md`.
- [X] T004 [P] Add synthetic cases under `fixtures/fake-ai-dev/synthetic/`, and list them as synthetic
  in its `README.md` and `README.es.md`:
  - `doctor/all-pass`: the v0.7.0 shape, every check `pass`, `overall: ready`, exit 0;
  - `doctor/both-integrations-fail`: `claude-integration` and `codex-integration` both `fail`;
  - `doctor/inconsistent`: `overall: ready` with a failing check, exit 0;
  - `doctor/unknown-check-fails`: an extra check with id `future-check` failing;
  - `workflow-next/unknown-outcome`: `outcome: "future_outcome"`, exit 0;
  - `workflow-next/extra-key`: `step_recommended` plus a key the contract marks absent
    (`missing_artifacts`).
- [X] T005 [P] Add synthetic watch cases under `fixtures/fake-ai-dev/synthetic/watch/`. Each is a
  copy of an existing case's envelope with real v0.7.0 `next` and `environment` objects:
  - `next-step-changed`: feature `planned`, snapshot in `specified` (next `plan`), then a change to
    `planned` with an approval gate, `artifacts_changed` and `next_step_changed` to `tasks`;
  - `environment-changed`: snapshot with every check passing, then `environment_changed` turning
    `git-tool` to `fail`, then back to `pass`;
  - `approval-abandonment`: a `workflow_state_changed` to `abandoned` with `human_gate.decision`
    `abandonment`;
  - `next-malformed`: a snapshot whose `next` lacks `current_state` with `step_recommended`.
- [X] T006 Extend `fixtures/fake-ai-dev/ai-dev` and both READMEs. It replays
  `$FAKE_AIDEV_NEXT_CASES/<id>/` (the same lookup as `workflow state`, falling back to
  `feature-unknown`) for `workflow next --format json -- <id>`, and `$FAKE_AIDEV_DOCTOR_CASE` for
  `doctor --format json`, with the same argv logging and exit handling as `workflow state`.

**Checkpoint**: `git status` shows only fixtures, the script and the READMEs; the fake's own self-test
(if present) passes.

---

## Phase 2: Foundational (types and decoders every story needs)

- [X] T007 [P] Write `macos/NEOKit/Tests/NEOCoreTests/NextStepReportTests.swift`:
  - every v0.7.0 `workflow-next` fixture decodes to the outcome in data-model.md, with `activity`
    verbatim;
  - rejected: exit/outcome mismatch, a `feature_id` that differs from the requested id, a missing
    required key, a key "the contract table marks absent", `missing_artifacts` empty or not strings, a
    non-canonical `current_state`, and `unknown-outcome`;
  - unknown extra keys outside the table are ignored.
- [X] T008 [P] Write `macos/NEOKit/Tests/NEOCoreTests/EnvironmentReportTests.swift`:
  - every real and synthetic doctor fixture decodes or is rejected as data-model.md says ("`ready`
    holds exactly when no check fails"; exit 0 ⇔ `ready`, 1 ⇔ `not_ready`);
  - `firstCountingFailure` covers `codex-integration-only` → nil, `both-integrations-fail` → the
    first of them, `not-a-repository` → the first failing check in ai-dev's order, and
    `unknown-check-fails` → `future-check`;
  - a watch `environment` object decodes without an exit code.
- [X] T009 Implement `NextStepReport`, `EnvironmentReport` and `ReadResult` in
  `macos/NEOKit/Sources/NEOCore/AIDevReports.swift` and a new
  `macos/NEOKit/Sources/NEOCore/EngineInputs.swift`, until T007 and T008 pass.
- [X] T010 Change `ObservationResult.queried` to carry `FeatureReads` (`state`, `next`, `environment`)
  in `macos/NEOKit/Sources/NEOCore/Observation.swift`. Extend `NEOState` to nine cases, add
  `StateDetail`, `NEOStatus.detail`, `NEOStatus.changesAt`, `UnknownReason.nextStepUnreadable` and
  `.environmentUnreadable` in `NEOStatus.swift`.
  - Update every existing caller and test to the new shape with `next` and `environment` nil. Their
    expected results do not change, and `StateEngine` keeps today's three-state behavior for now.
  - Run G2 and G3 (NEOKit) and the app build: all pass, 0 warnings.

**Checkpoint**: everything builds and every existing test passes unchanged in meaning.

---

## Phase 3: User Story 1 - NEO shows the most urgent thing (P1) 🎯 MVP

**Goal**: the pure engine applies the full priority map (contracts/state-map.md).

**Independent test**: `StateEngineTests` over combinations of fixture inputs (SC-001).

- [X] T011 [US1] Rewrite `macos/NEOKit/Tests/NEOCoreTests/StateEngineTests.swift` as table-driven
  tests:
  - every row of state-map.md §2, and every pairwise conflict resolved by priority;
  - every Desconocida rule of §1, which wins over all eight;
  - determinism: same inputs give the same output;
  - `now` is passed explicitly and nothing sleeps.
- [X] T012 [US1] Implement `StateEngine.status(for: EngineInputs)` in
  `macos/NEOKit/Sources/NEOCore/StateEngine.swift`, following state-map.md exactly, until T011
  passes. Remove the old `status(for: ObservationResult)`, or keep it only as a call with
  `approvedAt: nil, agentRun: .none`.

**Checkpoint**: SC-001 holds in the engine.

---

## Phase 4: User Story 2 - NEO suggests the next step (P1)

**Goal**: Sugerente from `step_recommended` in `draft`–`tasked`, live and polling (FR-005, FR-009,
FR-010).

**Independent test**: with the fake ai-dev and the watch cases, NEO publishes Sugerente with the
activity.

- [X] T013 [P] [US2] Extend `macos/NEOKit/Tests/NEOCoreTests/WatchEventTests.swift`:
  - snapshot `next` and `environment` decode;
  - `next_step_changed` decodes;
  - `next-malformed` is rejected;
  - a snapshot feature without `next`, or a snapshot without `environment`, is rejected, because the
    contract requires both. Every existing real and synthetic snapshot carries them (checked
    2026-12-18), so they must all still decode.
- [X] T014 [P] [US2] Extend `macos/NEOKit/Tests/NEOCoreTests/LiveSessionTests.swift`: the session
  carries `next` from the snapshot and from `next_step_changed` for the observed feature only, and
  ignores another feature's.
- [X] T015 [US2] Implement the watch members and session tracking in `WatchEvent.swift` and
  `LiveSession.swift` (research E5), until T013 and T014 pass.
- [X] T016 [P] [US2] Extend `macos/NEOKit/Tests/AIDevClientTests/AIDevClientTests.swift`:
  - `observe` runs `workflow state`, then `workflow next --format json -- <id>`, then
    `doctor --format json`, checked in the argv log;
  - it skips the other two when the state is not a report;
  - each failure of `next` (exit 2, unreadable, timeout) gives `.failed`.
- [X] T017 [US2] Implement the reads in `macos/NEOKit/Sources/AIDevClient/AIDevClient.swift` with the
  existing runner, timeout and output cap, until T016 passes.
- [X] T018 [P] [US2] Extend `macos/NEOKit/Tests/AIDevClientTests/LiveUpdaterTests.swift`: with
  `next-step-changed`, the observations carry `next`: the first has activity `plan`, the last has
  activity `tasks`.
- [X] T019 [US2] Make `LiveUpdater.swift` yield observations with the session's `FeatureReads`, until
  T018 passes.
- [X] T020 [P] [US2] Extend `macos/NEOTests/StatusRefresherTests.swift`, `NEOViewModelTests.swift`,
  `StatusTextTests.swift` and `AccessibilityTests.swift`:
  - a poll and a live update with `step_recommended` in `planned` publish Sugerente with activity
    `tasks`;
  - the English and Spanish texts and VoiceOver label include the activity as single-line plain text
    (a newline in it is flattened).
- [X] T021 [US2] Build `EngineInputs` in `macos/NEO/Model/StatusRefresher.swift` (with
  `approvedAt: nil` and `agentRun: .none` for now). Add the Sugerente text and label keys to
  `macos/NEO/Localizable.xcstrings` (en + es) and to `macos/NEO/ViewModels/StatusText.swift`, until
  T020 passes.
- [X] T022 [US2] Draw the Sugerente placeholder face (research E9) in
  `macos/NEO/Views/NEOFaceView.swift`. Take a grayscale screenshot of the three old faces and the new
  one and record it in `specs/004-state-engine/evidence/`.

---

## Phase 5: User Story 3 - NEO feels unwell (P2)

**Goal**: Indispuesta from doctor with the integration rule (FR-006); `environment_changed` live.

**Independent test**: doctor fixtures and the `environment-changed` watch case.

- [X] T023 [P] [US3] Extend `WatchEventTests.swift` and `LiveSessionTests.swift` for
  `environment_changed` (the full `environment` replaces the session's) and for a malformed
  `environment` (the line is rejected).
- [X] T024 [US3] Implement `environment_changed` in `WatchEvent.swift` and `LiveSession.swift`, until
  T023 passes.
- [X] T025 [P] [US3] Extend `LiveUpdaterTests.swift` and `StatusRefresherTests.swift`:
  - `environment-changed` → Reposo, then Indispuesta naming `git-tool`'s `name`, then Reposo;
  - a poll with `codex-integration-only` never publishes Indispuesta (SC-004);
  - `both-integrations-fail` does;
  - a doctor exit 2 → Desconocida `.environmentUnreadable`;
  - `StatusTextTests` and `AccessibilityTests`: the Indispuesta text and VoiceOver label, in English
    and Spanish, include the check's `name` as single-line plain text; same for
    `environmentUnreadable` and `nextStepUnreadable`.
- [X] T026 [US3] Wire the environment through `LiveUpdater.swift` and `StatusRefresher.swift`, and add
  the Indispuesta and `environmentUnreadable`/`nextStepUnreadable` texts (en + es) to
  `Localizable.xcstrings` and `StatusText.swift`, until T025 passes.
- [X] T027 [US3] Draw the Indispuesta placeholder face in `NEOFaceView.swift`, and add it to the
  grayscale evidence screenshot.

---

## Phase 6: User Story 4 - NEO celebrates a human approval, and only that (P2)

**Goal**: 10-second Celebración from a recorded approval, with one wake (FR-007, FR-011).

**Independent test**: the real `approval-live` fixture celebrates; `approval-without-gate` and
`approval-abandonment` do not.

- [X] T028 [P] [US4] Extend `WatchEventTests.swift` and `LiveSessionTests.swift`:
  - `human_gate` decoded (null, absent, `approval`, `abandonment`; a non-null object without a string
    `decision` rejects the line);
  - the session reports an approval only for `workflow_state_changed` to `approved` with `approval`,
    for the observed feature;
  - never from a snapshot, `feature_added` or the snapshot after a resync.
- [X] T029 [US4] Implement `human_gate` and approval reporting in `WatchEvent.swift` and
  `LiveSession.swift`, until T028 passes.
- [X] T030 [P] [US4] Extend `LiveUpdaterTests.swift`: `approval-live` (real v0.5.2) yields
  `.recordedApproval(target:)` (originally `featureID:`; changed after the T042 code review) just
  before its observation; `approval-without-gate` and
  `approval-abandonment` yield none.
- [X] T031 [US4] Add `LiveUpdate.recordedApproval` in `LiveUpdater.swift`, until T030 passes.
- [X] T032 [P] [US4] Extend `macos/NEOTests/StatusRefresherTests.swift` with an injected clock
  (`now` closure) and an injected sleeper, so no test waits 10 s:
  - `.recordedApproval` for the current target → Celebración, with `changesAt` = approval + 10 s;
  - exactly one wake is scheduled, and after it fires NEO publishes Reposo;
  - another target's approval is ignored;
  - a target change clears the instant;
  - a higher state (Esperando revisión) during the moment wins, and the moment resumes only if its
    10 s have not passed;
  - a poll finding `approved` never celebrates;
  - a second approval restarts the 10 s;
  - approval at t, then a wake event with the injected clock at t + 15 s → the poll publishes Reposo
    and no further moment wake is scheduled (spec edge case *Sleep*);
  - `StatusTextTests` and `AccessibilityTests`: the Celebración text and VoiceOver label in English
    and Spanish.
- [X] T033 [US4] Implement `approvedAt`, the injected clock and sleeper, and the single moment wake
  in `macos/NEO/Model/StatusRefresher.swift`, until T032 passes. Production uses
  `ContinuousClock.now` and `Task.sleep(until:clock: .continuous)`.
- [X] T034 [US4] Add the Celebración texts (en + es) and the static placeholder face in
  `Localizable.xcstrings`, `StatusText.swift` and `NEOFaceView.swift`. Add the face to the grayscale
  evidence screenshot.

---

## Phase 7: User Story 5 - Agent states in the engine only (P3)

**Goal**: Preocupada, Trabajando and Satisfecha decided by the engine from `AgentRunStatus`
(FR-008). The app passes `.none`.

- [X] T035 [US5] Extend `StateEngineTests.swift`:
  - `.running` → Trabajando below Sugerente and above Indispuesta;
  - `.ended(.failed)` and `.ended(.executionFailed)` → Preocupada above all;
  - `.ended(.succeeded, t)` → Satisfecha until `t + 10 s`, never Celebración, with `changesAt`.
- [X] T036 [US5] Implement `AgentRunStatus` handling in `StateEngine.swift`, until T035 passes. Add
  English and Spanish labels for the three states to `Localizable.xcstrings`, with no face and no
  path in the app that reaches them. Add a `StatusRefresherTests` case asserting the app always
  passes `.none`. Note for ANP-24: Preocupada, Trabajando and Satisfecha MUST get a face
  distinguishable without color before the app can reach them (constitution V).

---

## Phase 8: Polish and cross-cutting

- [X] T037 [P] Update `CLAUDE.md`:
  - §4 "Current release": v0.8.0 is the latest, v0.7.0 is installed on the development Mac, and the
    fixtures are in `v0.5.2/` and `v0.7.0/`;
  - §5 triggers: `suggesting` and `unwell`, as in spec 004 Clarifications (no longer "to define");
  - §12: remove the triggers from the open decisions.
- [X] T038 [P] Run `LocalizationCatalogTests` and confirm every new key has English and Spanish.
- [X] T039 Run `scripts/ci-gates.sh` (G1–G8) and record the result in `evidence.md`.
- [X] T040 Build Release, then run the manual checks M18–M23 of `quickstart.md` with the owner, and
  record each one in `evidence.md`.
- [X] T041 Run `scripts/measure-idle.sh` twice, live and polling, on a feature in `planned`. Record
  CPU and memory in `evidence.md` against SC-005. If polling exceeds the budget, stop and ask the
  owner (plan *Risks*).
- [X] T042 Run `/code-review` on the branch and record the result in `evidence.md`.
- [X] T043 With the owner's go-ahead: commit, push `feature/004-state-engine` and open a pull request
  into `dev`. Propose Jira comments for ANP-21 (and a progress note on ANP-16 and ANP-17), and post
  them only after the owner agrees.

  Owner's go-ahead "Sí, súbelo": commit `7f5641b`, pull request #12 into `dev` (CI run 50459217456
  passed). Comments posted 2026-12-19 after "Sí, publícalos" on ANP-21 (10063), ANP-16 (10064) and
  ANP-17 (10065). After the owner merged #12 into `dev` (`3155ea5`), ANP-21 was moved to Done the
  same day with a comment linking the pull request and `evidence.md` (10066). ANP-16 and ANP-17 stay
  open.

---

## Dependencies and Execution Order

- Phase 1 → Phase 2 → US1 (Phase 3). These are blocking.
- US2, US3, US4 and US5 each depend on US1. They touch the same files (`WatchEvent.swift`,
  `LiveSession.swift`, `StatusRefresher.swift`, `StatusText.swift`, the String Catalog), so they run
  one after another in priority order: US2 → US3 → US4 → US5.
- Phase 8 comes after all stories. T040–T043 come in order.

## Parallel Opportunities

- Phase 1: T003, T004 and T005 together, after T001–T002.
- Phase 2: T007 and T008 together.
- Inside each story, the `[P]` test tasks of different files can be written together before their
  implementation tasks.
- Phase 8: T037 and T038 together.

## Implementation Strategy

1. **MVP**: Phases 1–3, the engine with the full map, tested.
2. **Visible value**: US2 (Sugerente), then US3 (Indispuesta), then US4 (Celebración). Each ends with
   G3 and G7 passing, so the work can stop after any of them in a working state.
3. **Completion**: US5, docs, gates, manual checks, idle measurement and review.

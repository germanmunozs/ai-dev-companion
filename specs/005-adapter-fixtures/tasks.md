---

description: "Task list for feature 005: The Rest of the ai-dev Adapter and Its Shared Fixtures"
---

# Tasks: The Rest of the ai-dev Adapter and Its Shared Fixtures (macOS)

**Input**: design documents from `specs/005-adapter-fixtures/`:
- [spec.md](spec.md), approved 2026-12-20, with the correction "Añadir agent select" of the same day;
- [plan.md](plan.md), approved 2026-12-20;
- [research.md](research.md), with decisions F1–F11;
- [data-model.md](data-model.md);
- [contracts/adapter-consumption.md](contracts/adapter-consumption.md);
- [quickstart.md](quickstart.md).

The work is governed by `.specify/memory/constitution.md` v1.0.0 and
[ADR-007](../../docs/architecture/adr-007-mvvm-app-architecture.md).

**Jira**: ANP-16 and ANP-17 (macOS part).

**Status**: Approved by the owner on 2026-12-20 ("Sí, apruebo"; declared, unauthenticated assertion).

**Tests**: constitution VII asks for tests.
- Within each phase, the test tasks come first. Each MUST fail for the expected reason, or fail to
  compile because the type does not exist yet, before the task that makes it pass.
- NEOKit tests run with `swift test --package-path macos/NEOKit`.
- No test starts the real `ai-dev`. Only `scripts/capture-fixtures.sh` does, and it is a developer
  tool.

**Evidence**: a task is marked `[X]` only with evidence recorded in `evidence.md`: the command run
and its result, or the check and what was observed.

**Hard limits for every task** (plan, research F9; spec FR-008, FR-009):
- No argument builder for these commands in `AIDevClient`.
- No change under `macos/NEO/`, `macos/NEOTests/` or `macos/NEO.xcodeproj`.
- No change to `scripts/ci-gates.sh`.
- No `"approve"`, `"abandon"` or `"agent"` string literal in `macos/NEOKit/Sources` (gate G5).

**Git**: no commit, push or merge unless the owner asks. **Jira**: any update is told to the owner.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task).
- **[Story]**: US1–US3 from spec.md.

---

## Phase 1: Setup (real fixtures)

**Purpose**: the real v0.7.0 outputs every decoder test reads (research F2–F7, F10). The capture is
the first half of US3. It comes first because US1 and US2 test against it.

- [X] T001 Extend `scripts/capture-fixtures.sh` with seven sections, each writing
  `fixtures/ai-dev/<version>/<command>/<case>/{argv,exit,stdout,stderr}` through the existing
  `capture` helper. Each section checks its cases with `check_case`. The ids and roles always go
  after `--`.
  - **`workflow-guide/`** (`workflow guide --format json -- <id>`):
    - `draft`, `specified`, `planned`, `tasked`, `implemented`, `approved` and `abandoned`;
    - `artifacts-inconsistent`, `feature-unknown` and `state-invalid`;
    - `agent-unavailable` (`tasked` after the configuration below);
    - `configuration-invalid` (`tasked` in the copy with the invalid file);
    - `usage-whitespace-id` (`" "`, exit 2).
  - **`setup-show/`** (`setup show --format json`):
    - `not-configured`, before any configuration;
    - `configured-warning`, after `setup apply`;
    - `configured`, in a second copy with only available agents chosen;
    - `configuration-invalid`;
    - `usage-extra-argument` (exit 2).
  - **`agents/`** (`agents --format json`): `listing`, and `usage-extra-argument` (exit 2).
  - **`agent-select/`** (`agent select --format json -- <role>`):
    - `role-selected` (`specification`);
    - `agent-unavailable` (`implementation` after the configuration);
    - `role-unsupported` (`Implementation`);
    - `configuration-invalid` (`planning` in the invalid copy);
    - `usage-whitespace-role` (`" "`, exit 2).
  - **`agent-run/`** (`agent run --format json …`):
    - `unsupported-agent`: `no-such-agent hi`;
    - `unavailable-agent`: `<unavailable id> hi`;
    - `missing-instruction`: `claude-code`, with standard input from `/dev/null`;
    - `usage-no-agent` (exit 2).
  - **`workflow-approve/`** (`workflow approve --format json --approver fixtures@example.invalid
    [--reason "fixture capture"] -- <id> <target>`), each on its own feature so no case changes
    another:
    - `transition-applied`: a dedicated feature `approve-implemented`, built to `implemented` with
      the existing `approve()` helper, then approved to `approved` with `--reason "fixture capture"`
      (spec US2 scenario 1);
    - `transition-applied-no-reason`: another dedicated feature, `draft` → `specified`;
    - `transition-invalid` (`approved` → `specified`);
    - `artifacts-missing` (`planned` → `tasked`, without `tasks.md`);
    - `target-unsupported` (`reviewing`);
    - `feature-unknown`, `state-invalid`;
    - `usage-no-approver` (exit 2);
    - `usage-target-abandoned` (target `abandoned`, exit 2: approve never takes `abandoned`, ai-dev
      006 contract C-13).
  - **`workflow-abandon/`**, with `--reason "fixture capture"` and target `abandoned` unless said
    otherwise:
    - `transition-applied`;
    - `transition-invalid` (`approved`, which is terminal);
    - `usage-wrong-target` (target `planned`, exit 2: abandon only accepts `abandoned`, C-13);
    - `feature-unknown`, `state-invalid`;
    - `usage-no-reason` (exit 2).
  - **Configuration** (research F10):
    - `setup apply --format json` chooses `claude-code` and one unavailable agent, and assigns
      `implementation` to it.
    - Only `configuration-invalid` writes `.ai-dev/agents.json` by hand, with
      `{"schema_version":"ai-dev.agents/v1","agents":["nope"],"roles":{}}`. It does so in a copy of
      the throw-away project made with `cp -R`, never in the repository.
  - **Agent safety** (research F6):
    - The unavailable agent is the first id whose `availability` is `unavailable` in the `agents`
      listing just captured. If there is none, the script stops with a clear message and captures
      nothing for these cases.
    - The script never passes an instruction to an agent the listing reports as `available`.
  - **Order**: these sections run before the watch cases and `approval-live`, which move
    `implemented` to `approved`.
  - Keep `--keep-project` working.
- [X] T002 Add the privacy check and the `~` path to `scripts/capture-fixtures.sh` (research F10;
  SC-004):
  - **Privacy check.** After capturing, the script fails if `$HOME`, `$(id -un)` or the throw-away
    project's path appears in any file under `fixtures/ai-dev/<version>/`. It also fails on any
    e-mail-like text (`[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+`) other than `fixtures@example.invalid`, and
    on any `-----BEGIN` line (keys).
  - **`~` path.** The generated README writes the executable's path with `$HOME` replaced by `~`.
- [X] T003 Update the README generators in `scripts/capture-fixtures.sh` so that
  `fixtures/ai-dev/v0.7.0/README.md` and `README.es.md` list every new case and what it shows (FR-010).
  They are regenerated by T004's run.
- [X] T004 Run `scripts/capture-fixtures.sh "$HOME/.local/bin/ai-dev"` with ai-dev v0.7.0, then check
  the diff:
  - Every new case exists, with the exit code the contract table gives.
  - Every new `agent-run` stdout is `execution_failed`.
  - The only changes to existing cases are the ones the README lists as varying (watch times,
    artifact dates, capture date, `approval-live` timing).
  - Record in `evidence.md` the command, the case count per command, and `git status --short
    fixtures/`.

---

## Phase 2: Foundational (shared test support)

- [X] T005 Extend `macos/NEOKit/Tests/NEOCoreTests/Fixtures.swift`:
  - the v0.7.0 root, if it is not there yet;
  - one helper that lists the case directories of a command folder, real or synthetic;
  - a `mutated(_ case: FixtureCase, _ transform: (inout [String: Any]) -> Void)` helper that
    decodes stdout as a JSON object, applies the change and re-encodes it, for the rule tests of the
    contract file.

  It adds no production code.

---

## Phase 3: User Story 1 - The maintainer reads every read-only report (P1) 🎯 MVP

**Goal**: `workflow guide`, `setup show`, `agents` and `agent select` decode into checked reports or
fail closed (FR-005 to FR-007).

**Independent test**: `swift test --package-path macos/NEOKit --filter "GuideReportTests|SetupReportTests"`
passes for every real case, every synthetic case of these commands, and each mutation.

- [X] T006 [P] [US1] Add the synthetic cases for the read-only commands under
  `fixtures/fake-ai-dev/synthetic/` (FR-002). Each is a full case directory. Note the contract line of
  each case for T016, which writes the README rows (plan, Risks).
  - `workflow-guide/`:
    - `unknown-schema-version` (`ai-dev.workflow-guide/v2`);
    - `unknown-outcome`;
    - `outcome-exit-mismatch` (`step_recommended` with exit 1);
    - `missing-statement`;
    - `extra-member` (an unknown top-level key, decodes normally).
  - `setup-show/`: `unknown-schema-version`, `wrong-command` (`"command":"apply"`), and
    `source-on-invalid` (`source` present with `configuration_invalid`).
  - `agents/`: `unknown-availability`.
  - `agent-select/`:
    - `selection-inconsistent` (valid, exit 1, with `mapped_agent_id`);
    - `selected-with-mapped-id` (unreadable);
    - `missing-source` (unreadable).
- [X] T007 [P] [US1] Write `macos/NEOKit/Tests/NEOCoreTests/GuideReportTests.swift`. It is
  table-driven over every case in `fixtures/ai-dev/v0.7.0/workflow-guide/` and
  `fixtures/fake-ai-dev/synthetic/workflow-guide/`, and names the expected result per case. It
  checks:
  - Each state's report has its outcome, `current_state`, activity, role, agent, availability and
    `source`.
  - `workflow_terminal` has no activity, role, agent, availability or source.
  - `artifacts_inconsistent` has a non-empty `missingArtifacts`.
  - `configuration-invalid` gives availability `configurationInvalid` and no `agent`.
  - `agent-unavailable` gives availability `unavailable` and no `run` template.
  - Templates and `statement` equal the bytes of stdout exactly, including `)instruction(`.
    `optionalFlags` is empty when absent.
  - **Mutations** (contract, *workflow guide* table), each `.unreadable`:
    - `activity`, `agent` or `source` present on a non-`step_recommended` outcome;
    - `agent` present with `configuration_invalid` availability;
    - `missing_artifacts` empty for `artifacts_inconsistent`;
    - `templates` missing;
    - a template without `human_slots`;
    - `current_state` not a known state;
    - a feature-id echo mismatch.
  - Exit 2 gives `.failed(.exit2)`, and empty stdout gives `.unreadable`.
  - The expected-result table is keyed by case name. The test fails if a case directory has no
    entry, or an entry has no directory (SC-001).
- [X] T008 [P] [US1] Write `macos/NEOKit/Tests/NEOCoreTests/SetupReportTests.swift`, table-driven
  over `setup-show/`, `agents/` and `agent-select/`, real and synthetic. It checks:
  - **`setup show`:**
    - `not_configured` has `source` `builtIn` and five roles. `configured` has `project` and five
      roles. `configuration_invalid` has no source and empty roles.
    - `warnings` are verbatim (`chosen_agent_unavailable:<id>`).
    - `reasons` decode as `{code, value}`, with `value` optional (research F3), in ai-dev's order.
    - Mutations, each `.unreadable`: a reason given as a bare string, a missing `chosen`, a role
      outside the five, and `roles` non-empty for `configuration_invalid`.
  - **`agents`:** eight agents in ai-dev's order, labels verbatim. Unknown agent ids are kept as data.
    `unknown-availability` is `.unreadable`.
  - **`agent select`:**
    - Each outcome has the agent id and members of the contract's *agent select* table:
      `role_selected` has `selected_agent_id`; `agent_unavailable` and `selection_inconsistent`
      have `mapped_agent_id`; `configuration_invalid` and `role_unsupported` have neither.
    - `role_unsupported` has no `requestedRole`.
    - A `supplied_role` echo mismatch is `.unreadable`.
  - As in T007, the expected-result table is keyed by case name and fails on a missing entry or
    directory (SC-001).
- [X] T009 [US1] Implement `GuideReport`, `GuideTemplate` and `GuideReport.interpret(exitCode:standardOutput:requestedID:)`
  in `macos/NEOKit/Sources/NEOCore/GuideReport.swift`, following data-model.md and the contract's
  common rules 1–6. Template `kind` stays a `String` (research F2). Unknown members are ignored. Done
  when T007 passes.
- [X] T010 [US1] Implement the following in `macos/NEOKit/Sources/NEOCore/SetupReport.swift`, until
  T008 passes:
  - `SetupReport`, `SetupAgent`, `RoleAssignment`, `SetupReason` and `SetupReport.interpret`;
  - `AgentListing`, `ListedAgent` and `AgentListing.interpret`;
  - `RoleSelection`, `Role` and `RoleSelection.interpret(exitCode:standardOutput:suppliedRole:)`.

  If a JSON helper is needed by both T009 and T010, move it to `AIDevReports.swift` without changing
  its existing behavior (research F11).

**Checkpoint**: US1 complete. The existing suites still pass.

---

## Phase 4: User Story 2 - Action outcomes have one safe meaning (P1)

**Goal**: `agent run`, `workflow approve` and `workflow abandon` decode into checked results. Exit 2
from a gate is `.outcomeUnknown` (FR-005, FR-006).

**Independent test**: `swift test --package-path macos/NEOKit --filter ActionReportsTests` passes.

- [X] T011 [P] [US2] Add the synthetic action cases under `fixtures/fake-ai-dev/synthetic/` (FR-002),
  each with its contract line noted for T016:
  - `agent-run/`:
    - `agent-succeeded` (exit 0, empty `explanation`);
    - `agent-failed` (exit 1);
    - `outcome-exit-mismatch` (`agent_succeeded` with exit 1);
    - `missing-explanation`.
  - `workflow-approve/`:
    - `state-conflict` and `persistence-failed` (both exit 1, with `from_state`, `supplied_target`
      and `target`);
    - `committed-then-exit-2` (stdout holds a valid `transition_applied`, exit 2, and
      the `write workflow gate report: …` line on stderr);
    - `unknown-outcome`;
    - `reason-without-request`;
    - `extra-member`.
- [X] T012 [US2] Write `macos/NEOKit/Tests/NEOCoreTests/ActionReportsTests.swift`, table-driven over
  `agent-run/`, `workflow-approve/` and `workflow-abandon/`, real and synthetic. It checks:
  - **`agent run`:**
    - The three real `execution_failed` explanations equal the stdout bytes.
    - A mismatched `agent_id` echo is `.unreadable`.
    - `agent_succeeded` with an empty explanation is valid. An empty explanation on a failure is
      `.unreadable`.
  - **`approve` and `abandon`:**
    - Each outcome follows the contract's members table: `from_state`, `supplied_target`, `target`,
      `reason` and `missing_artifacts`.
    - `decision` must match the verb: an `approval` report under abandon is `.unreadable`.
    - Echoes: a mismatched approver, feature id or supplied target is `.unreadable`.
    - A `reason` with `transition_applied` must be present exactly when the request had one.
  - `target_unsupported` and `artifacts_missing` under abandon are `.unreadable` (contract,
    approve/abandon).
  - **`committed-then-exit-2` gives `.outcomeUnknown`**. So do the real usage cases.
  - As in T007, the expected-result table is keyed by case name and fails on a missing entry or
    directory (SC-001).
- [X] T013 [US2] Implement `AgentRunResult.interpret`, `GateRequest`, `GateReport`,
  `GateResult` (`.report`, `.outcomeUnknown`, `.failed`) and `GateResult.interpret` in
  `macos/NEOKit/Sources/NEOCore/ActionReports.swift`, until T012 passes.
  - The verb is a Swift enum (`.approve`, `.abandon`) whose cases carry no command text.
  - The decision is matched on the JSON value. No `"approve"`, `"abandon"` or `"agent"` literal
    (gate G5).

**Checkpoint**: US1 and US2 complete.

---

## Phase 5: User Story 3 - Shared fixtures and the fake ai-dev (P2)

**Goal**: the fake ai-dev replays every new case. The fixture docs are complete in English and
Spanish (FR-004, FR-010; SC-006).

**Independent test**: `swift test --package-path macos/NEOKit --filter FakeAIDevReplayTests` passes.

- [X] T014 [US3] Write `macos/NEOKit/Tests/AIDevClientTests/FakeAIDevReplayTests.swift`. Using the
  existing `ProcessRunner` and `TestSupport.swift` helpers, it runs `fixtures/fake-ai-dev/ai-dev`
  with each new case's `argv`, real and synthetic. Each run sets the case-folder variable of its
  form, and the test checks that stdout, stderr and exit match the case byte for byte. It also checks
  the committed real cases:
  - every `argv` with a feature id or role has it after `--`;
  - every `agent-run` argv names an agent that `agents/listing` reports as unavailable, or one that
    is not in the listing, or has no instruction;
  - no argv contains a home directory. The capture script's privacy check covers the user name (T002).
- [X] T015 [US3] Extend `fixtures/fake-ai-dev/ai-dev`, until T014 passes, with the seven forms:
  - each replayed only when the arguments are exactly those in the case's `argv` file (FR-004);
    otherwise the usage line, exit 2;
  - each with its own variable, which names the case directory, as `FAKE_AIDEV_DOCTOR_CASE` does. A
    lookup by feature id or role could not reach cases such as `agent-unavailable`, which asks for
    `tasked`:
    - `FAKE_AIDEV_GUIDE_CASE`, `FAKE_AIDEV_SETUP_CASE`, `FAKE_AIDEV_AGENTS_CASE`,
      `FAKE_AIDEV_SELECT_CASE`;
    - `FAKE_AIDEV_RUN_CASE`, `FAKE_AIDEV_APPROVE_CASE`, `FAKE_AIDEV_ABANDON_CASE`.
  - The fake still writes nothing but its standard streams and the optional argv log.
  - Update its usage line.
- [X] T016 [P] [US3] Update `fixtures/fake-ai-dev/README.md` and `README.es.md` (the new forms and
  variables), and `fixtures/fake-ai-dev/synthetic/README.md` and `README.es.md` (every new synthetic
  case, its contract line and expected result). Both languages change together (FR-010).

**Checkpoint**: all three stories complete.

---

## Phase 6: Polish and cross-cutting

- [X] T017 [P] Update `CLAUDE.md` §4:
  - add `agent select` to the read-only commands;
  - add one line on the gate's exit 2 meaning "outcome unknown";
  - add the setup `{code, value}` reason shape, pointing to research F3.
- [X] T018 Run `scripts/ci-gates.sh` (G1–G8, script unchanged) and record the result in `evidence.md`.
  Confirm with `git diff --stat dev -- macos/NEO macos/NEOTests macos/NEO.xcodeproj scripts/ci-gates.sh`
  that nothing changed there (FR-009, SC-005).
- [X] T019 Run quickstart C1 (capture reproduction and the `grep` for personal data), then C2 (the
  same argv log as `v0.2.0` with the fake ai-dev over 60 s). Record both in `evidence.md`.
- [X] T020 Mark the spec's success criteria SC-001 to SC-006 against the evidence in `evidence.md`.
  Tell the owner about the ai-dev documentation gap (research F3), so they can decide whether to
  open an ai-dev issue.
- [X] T021 Run `/code-review` on the branch and record the result in `evidence.md`. Fix the findings
  or answer each one.
- [ ] T022 With the owner's go-ahead:
  - commit and push `feature/005-adapter-fixtures`;
  - open a pull request into `dev`;
  - after the merge, comment on ANP-16 and ANP-17 with the evidence, telling the owner. The Python
    halves stay open, so neither ticket moves to Done.

---

## Dependencies and Execution Order

- **Phase 1**: T001 → T002 → T003 → T004. T003 edits the same file as T001 and T002, and T004's run
  regenerates its READMEs.
- **Phase 2**: T005 depends on nothing. It blocks T007, T008 and T012.
- **US1 (Phase 3)**:
  - T006, T007 and T008 run in parallel after T004 and T005.
  - T009 follows T007, and T010 follows T008.
- **US2 (Phase 4)**:
  - T011 runs in parallel with US1.
  - T012 follows T004, T005 and T011. T013 follows T012.
  - US2 does not depend on US1, except for a shared JSON helper (T010 note). If T013 starts first,
    it creates the helper and T010 reuses it.
- **US3 (Phase 5)**: T014 follows T004, T006 and T011. T015 follows T014. T016 runs in parallel with
  T015.
- **Polish**: T017 runs in parallel with any phase. T018–T022 follow all stories, in order.

## Parallel Opportunities

- After T004 and T005: T006, T007, T008 and T011 touch different files.
- T009 (`GuideReport.swift`), T010 (`SetupReport.swift`) and T013 (`ActionReports.swift`) are
  separate files. They can run in parallel once their tests exist, if no shared helper is needed.
- T016 and T017 are documentation only.

## Implementation Strategy

1. **MVP**: Phases 1–3 (real fixtures and the read-only decoders), the substance of ANP-16 for the
   panel (ANP-22). Stop and validate with `swift test`.
2. **Add US2**, the action decoders for ANP-24/25. Validate again.
3. **Add US3**, the fake ai-dev and its docs. Then the polish phase, the gates, C1/C2, review and
   the pull request.

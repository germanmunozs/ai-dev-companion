# Feature Specification: The Rest of the ai-dev Adapter and Its Shared Fixtures (macOS)

**Feature Branch**: `feature/005-adapter-fixtures`

**Feature ID**: `005`

**Jira**: the macOS part of ANP-16 (ai-dev JSON adapter without a shell) and ANP-17 (shared JSON
fixtures to test Swift and Python), both in epic ANP-3 (integration with ai-dev) and Sprint 3
("Integración completa"). The Python and Linux halves of both tickets stay open for Sprint 10.

**Created**: 2026-12-20

**Status**: Approved for planning on 2026-12-20 ("Sí, apruebo")

**Input**: After v0.2.0 was released and Sprint 2 was closed, the owner chose to start spec 005 with
what remains of ANP-16 and ANP-17 on macOS ("Sí, empieza la 005", 2026-12-20). This is a declared,
unauthenticated assertion.

## Clarifications

### Session 2026-12-20

- **What specs 001–004 already cover** (ANP-16 comment 10064, ANP-17 comment 10065): `ai-dev version`,
  `workflow state`, `workflow next`, `doctor` and `watch`, with real fixtures from ai-dev v0.5.2 and
  v0.7.0, synthetic cases and a fake ai-dev. Every call already runs by absolute path with an exact
  argument list and no shell.
- **Contract facts that shaped this specification** (read in `~/Developer/ai-dev` at tag `v0.7.0`,
  the version installed on the development Mac; no field is guessed):
  - `ai-dev workflow guide --format json <id>` (`specs/007-workflow-orchestration/contracts/workflow-guide.md`):
    - `schema_version` is `ai-dev.workflow-guide/v1`.
    - The outcomes and exit codes are those of `workflow next`: `step_recommended` and
      `workflow_terminal` (0); `artifacts_inconsistent`, `feature_unknown` and `state_invalid` (1).
    - The report adds `agent` and `agent_availability` (only for `step_recommended`), `templates`
      (always present, possibly empty) and `statement` (always present).
    - Each template has `kind`, `label`, `command` and `human_slots`, and sometimes `optional_flags`.
    - The command exists since v0.4.0. v0.8.0 adds a `--shell posix|powershell` option and leaves the
      JSON unchanged.
  - `ai-dev setup show --format json` (`specs/011-agent-setup/contracts/setup-cli.md`):
    - `schema_version` is `ai-dev.setup/v1` and `command` is `show`.
    - Outcomes: `not_configured` and `configured` (0), `configuration_invalid` (1).
    - The report has `source` (`built_in` or `project`, absent for `configuration_invalid`), `agents`
      (`id`, `label`, `availability`, `chosen`), `roles` (`role`, `agent`), `warnings` and `reasons`
      (both always arrays).
    - A warning looks like `chosen_agent_unavailable:<id>`. Reasons come from
      `contracts/config-file.md`, for example `malformed_json` or `unknown_agent <v>`.
  - `ai-dev agents --format json` (`specs/002-coding-agent-execution/contracts/agents-list.md`, with the
    catalog of `specs/013-agent-catalog/contracts/catalog.md`):
    - It has **no `schema_version`**: it is one object `{"agents": [...]}`, where each agent has `id`,
      `display_label` and `availability` (`available` or `unavailable`).
    - The exit code is 0 for every recognized request and 2 for a usage failure.
    - The catalog grows between versions. v0.7.0 lists eight agents, from `claude-code` to
      `qwen-code`, while the 002 contract still names only the first two. The list is therefore data,
      not a fixed set.
  - `ai-dev agent run --format json <agent> [instruction]` (`specs/002-coding-agent-execution/contracts/agent-run.md`):
    - It has **no `schema_version`**. The final object is `agent_id`, `outcome` and `explanation`.
    - The outcome is `agent_succeeded` (exit 0), `agent_failed` or `execution_failed` (exit 1); a
      usage failure exits 2.
    - The agent's own output goes to standard error, never to standard output.
  - `ai-dev workflow approve` and `ai-dev workflow abandon --format json` (`specs/006-human-gates/contracts/workflow-gate.md`):
    - They have **no `schema_version`**.
    - `feature_id`, `outcome`, `decision` and `approver` are always present. `from_state`,
      `supplied_target`, `target`, `reason` and `missing_artifacts` depend on the outcome.
    - The outcome is `transition_applied` (exit 0). The other seven exit 1: `target_unsupported`,
      `feature_unknown`, `state_invalid`, `transition_invalid`, `artifacts_missing`, `state_conflict`
      and `persistence_failed`.
    - **After `transition_applied`, exit 2 means the decision was committed** even though the report
      failed. The contract says to observe it again with `workflow state`.
- **`agent_unavailable`.** ANP-17 lists it as an error case. Claude first reported, wrongly, that no
  ai-dev command has that outcome, and the owner decided **"Las 4 formas"** (2026-12-20): the
  fixtures cover each way ai-dev reports an agent that is not there:
  - `agents`: `availability: "unavailable"`;
  - `workflow guide`: `agent_availability: "unavailable"`;
  - `setup show`: the warning `chosen_agent_unavailable:<id>`;
  - `agent run`: `execution_failed` with an "agent unavailable" explanation.
- **Correction (2026-12-20, during planning).** `agent_unavailable` **is** an outcome: the one of
  `ai-dev agent select [--format json] <role>` (`specs/003-agent-role-selection/contracts/agent-select.md`,
  amended by `specs/011-agent-setup/contracts/selection-and-guide.md`) when the agent assigned to
  the role is not installed. Claude had not read that contract.
  - The command is read-only and has no `schema_version`. Its JSON is `supplied_role`,
    `requested_role`, `selected_agent_id`, `outcome` and `source`.
  - Its outcomes are `role_selected` (exit 0), and `role_unsupported`, `agent_unavailable` and
    `selection_inconsistent` (exit 1). Real ai-dev never produces the last one in a normal build. A
    usage failure exits 2.
  - The owner decided **"Añadir agent select"** (2026-12-20). The spec also covers `agent select`,
    with real fixtures and a synthetic `selection_inconsistent`, and keeps the four forms above. The
    correction is recorded on ANP-17 by editing comment 10068.
- **Scope.** The owner chose **"Lectura + acciones"** (2026-12-20):
  - The spec covers the read-only `workflow guide`, `setup show`, `agents` and (since the correction
    above) `agent select`.
  - It also covers the state-changing `workflow approve`, `workflow abandon` and `agent run`, whose
    consumers come later (ANP-24, ANP-25).
  - Outcomes that need a real coding agent to run (`agent_succeeded`, `agent_failed`) are synthetic
    fixtures. `execution_failed` is captured for real, because ai-dev reports it before it starts any
    process.
  - All the declared, unauthenticated assertions above are the owner's words.
- **Argument lists (planning, 2026-12-20).** For this spec, the argument lists of FR-008 are the
  `argv` files of the fixture cases. NEO's sources gain no builder, so gate G5 stays unchanged
  (research F9). The builders come with ANP-22 and ANP-24/25.

## User Scenarios & Testing *(mandatory)*

The "users" of this feature are NEO's maintainer and the future features that build on it: the panel
(ANP-22) and the actions (ANP-24, ANP-25). No person using NEO sees a change.

### User Story 1 - The maintainer reads every ai-dev report NEO will need (Priority: P1)

The maintainer of NEO, or a later spec, takes the output of `workflow guide`, `setup show`, `agents`,
`agent select`, `workflow approve`, `workflow abandon` or `agent run` and gets back a checked report.
If the output breaks the contract in any way, the result is "unreadable", never a guess.

**Why this priority**: it is the substance of ANP-16. The panel and the actions cannot be specified
safely until each answer from ai-dev has one checked meaning.

**Independent Test**: for each command, feed every fixture (real and synthetic) to its decoder and
compare the result with the expected report or failure. No ai-dev process is started.

**Acceptance Scenarios**:

1. **Given** the real `workflow guide` output for a `specified` feature, **When** it is decoded,
   **Then** the result is `step_recommended` with state `specified`, activity `plan`, its role, agent,
   agent availability, templates and statement, all kept exactly as ai-dev wrote them.
2. **Given** a real report whose exit code does not match its outcome (for example, a synthetic
   `step_recommended` with exit 1), **When** it is decoded, **Then** the result is unreadable.
3. **Given** a report with a `schema_version` other than the one in the contract, **When** it is
   decoded, **Then** the result is unreadable.
4. **Given** the real `setup show` output of a project with an invalid `.ai-dev/agents.json`, **When**
   it is decoded, **Then** the result is `configuration_invalid` with its reasons in ai-dev's order,
   no source and no roles.
5. **Given** the real `agents` output of v0.7.0, **When** it is decoded, **Then** every agent of the
   catalog is kept in ai-dev's order, including those unknown to the 002 contract.

---

### User Story 2 - The outcomes of actions have one safe meaning (Priority: P1)

The future actions (ANP-24, ANP-25) need to know what happened after `agent run`, `workflow approve` or
`workflow abandon`. The adapter turns each report into one outcome. It never claims success when the
contract does not prove it.

**Why this priority**: these are the commands that change state, so human authority (CLAUDE.md §3
rules 3 and 4) depends on reading their results correctly.

**Independent Test**: decode every approve, abandon and agent run fixture, and check the outcome and
its fields. That includes the synthetic exit 2 after a committed approval.

**Acceptance Scenarios**:

1. **Given** the real `workflow approve` output that applied `implemented` → `approved`, **When** it
   is decoded, **Then** the result is `transition_applied` with the decision `approval`, the approver,
   the origin and the target, all verbatim.
2. **Given** an approve call that exited 2 with no report, **When** it is interpreted, **Then** the
   result says the outcome is not known and that the state must be read again. It is never "applied"
   and never "not applied".
3. **Given** the real `agent run` output for an agent that is not installed, **When** it is decoded,
   **Then** the result is `execution_failed` with ai-dev's explanation verbatim.
4. **Given** synthetic `agent_succeeded` and `agent_failed` objects, **When** they are decoded,
   **Then** they give those outcomes. The engine's *Satisfied* and *Worried* inputs stay out of this
   spec's scope (ANP-24).

---

### User Story 3 - One shared set of fixtures for Swift now and Python later (Priority: P2)

Real ai-dev outputs for every command and error case named in ANP-17 live in the shared `fixtures/`
tree, in the format that specs 001–004 use. They come with a capture script anyone can run again,
and the fake ai-dev serves them, so a later Python adapter (Sprint 10) can use the same files.

**Why this priority**: it is the substance of ANP-17, and the Swift tests of US1 and US2 depend on it.

**Independent Test**: run the capture script against ai-dev v0.7.0 into a temporary directory and
compare it with the committed fixtures, after the documented normalization. Then run the fake
ai-dev with each new case and check that it replays the files byte for byte.

**Acceptance Scenarios**:

1. **Given** ai-dev v0.7.0, **When** the capture script runs, **Then** it produces every case listed in
   FR-001 in a throw-away project and deletes the project afterwards.
2. **Given** the committed fixtures, **When** they are searched, **Then** they contain no personal
   path, user name, e-mail address other than the reserved fixture approver, or secret.
3. **Given** the fake ai-dev with a new case, **When** it is invoked with that case's argument list,
   **Then** it prints the same standard output and standard error and exits with the same code.

### Edge Cases

- **Exit 2 or no report** from any command: the result is a failure, so NEO shows Unknown (CLAUDE.md
  §3 rule 5). For approve and abandon, the result is the explicit "outcome unknown, read the state
  again".
- **Missing or wrong-typed required fields** for an outcome, an unknown outcome, or an outcome that
  does not match the exit code: unreadable.
- **Unknown extra members**: ignored, as in spec 004 for `workflow next` and `doctor`.
- **Feature id echo**: `workflow guide` reports the feature id; a report for another id than the one
  requested is unreadable, as in specs 001 and 004.
- **Untrusted text** (labels, commands, explanations, reasons, warnings, approver, reason): kept
  verbatim and never executed, interpreted as markup or built into a URL (CLAUDE.md §3 rule 6). A
  guide template is a string to show, never a command NEO runs.
- **Agent catalog changes** between ai-dev versions: unknown agent ids are kept as data.
- **Optional fields** such as `reason` and `optional_flags`: their absence is valid. Their presence
  where the contract forbids it is unreadable.
- **Text format**: the adapter always asks for `--format json`. Text output is never parsed.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001 (fixtures, real)**: The shared fixtures MUST include real outputs of ai-dev v0.7.0, in the
  per-case format of specs 001–004 (`argv`, `exit`, `stdout`, `stderr`), for:
  - `workflow guide`: one feature in each workflow state, `artifacts_inconsistent`,
    `feature_unknown`, `state_invalid`, an agent shown as unavailable, and a usage failure (exit 2);
  - `setup show`: `not_configured`, `configured`, `configured` with the warning
    `chosen_agent_unavailable`, `configuration_invalid`, and a usage failure;
  - `agents`: the listing, and a usage failure;
  - `agent select`: `role_selected`, `role_unsupported`, `agent_unavailable` (a role assigned to an
    agent that is not installed), and a usage failure;
  - `workflow approve` and `workflow abandon`: `transition_applied` for both decisions,
    `transition_invalid`, `artifacts_missing`, `target_unsupported`, `feature_unknown`,
    `state_invalid`, and a usage failure;
  - `agent run`: `execution_failed` for an unsupported agent, an unavailable agent and a missing
    instruction, and a usage failure. None of these starts an agent.
- **FR-002 (fixtures, synthetic)**: Cases that real ai-dev cannot produce on demand MUST be
  synthetic, labeled as such and kept apart from real captures, as in spec 004:
  - `agent_succeeded` and `agent_failed`;
  - `selection_inconsistent`;
  - `state_conflict` and `persistence_failed`;
  - exit 2 after a committed approval;
  - an unknown `schema_version`, an unknown outcome, an outcome that does not match its exit code,
    a missing required field, and an extra unknown member.
- **FR-003 (capture)**: The capture script MUST produce every real case of FR-001 from an installed
  ai-dev given by absolute path:
  - in a throw-away project, using only ai-dev's own commands and the reserved fixture approver;
  - starting no coding agent;
  - deleting the project on exit;
  - normalizing machine-specific paths so that no personal path is committed.
- **FR-004 (fake ai-dev)**: The fake ai-dev MUST replay every new case, real and synthetic, selected
  by its exact argument list, as it does for the existing cases.
- **FR-005 (decoders)**: For each of `workflow guide`, `setup show`, `agents`, `agent select`,
  `workflow approve`, `workflow abandon` and `agent run`, the adapter MUST turn the exit code and standard output into
  either a typed report or a failure. It MUST check:
  - that the outcome is one the contract defines and matches the exit code;
  - that the fields required for that outcome are present with the right types;
  - that fields the contract excludes for that outcome are absent;
  - the exact `schema_version` where the contract defines one (`workflow guide`, `setup show`).
- **FR-006 (fail closed)**: Exit 2, an empty or undecodable output, or any violation of FR-005 MUST be a
  failure, never a report or a default. Exit 2 from `workflow approve` or `workflow abandon` MUST be
  the distinct result "outcome unknown; the state must be read again", never "applied" or "not
  applied".
- **FR-007 (verbatim)**: Every text value from ai-dev MUST be kept exactly as received, as plain
  text. This includes ids, labels, commands, explanations, reasons, warnings, approver, reason and
  statement. The adapter MUST NOT translate, trim, reword or execute it.
- **FR-008 (arguments)**: The adapter's argument lists for these commands MUST follow the contracts.
  Every value from a project or from the user MUST be its own argument, after `--` where the command
  accepts it. NEO MUST NOT gain any way to run `workflow approve`, `workflow abandon` or `agent run`
  in this spec: the argument lists exist only for tests and for ANP-24/25.
- **FR-009 (no behavior change)**: NEO's states, texts, menu, timings and processes MUST stay exactly as
  in v0.2.0. No new ai-dev process is started by the app, and no ViewModel or view changes.
- **FR-010 (docs)**: The fixture READMEs MUST list every new case, real or synthetic, in English and
  Spanish. They MUST also record the ai-dev version, the date and how to capture the cases again.

### Key Entities

- **Guide report**: outcome, feature id, state, activity, role, agent, agent availability, missing
  artifacts, templates (kind, label, command, human slots, optional flags) and statement.
- **Setup report**: outcome, source, agents (id, label, availability, chosen), roles (role, agent),
  warnings and reasons.
- **Agent listing**: agents in ai-dev's order (id, display label, availability).
- **Role selection**: supplied role, requested role, agent id, outcome and source.
- **Gate result**: outcome, feature id, decision, approver, origin state, supplied target, target,
  reason and missing artifacts. Also the distinct "outcome unknown" result.
- **Agent run result**: agent id as supplied, outcome and explanation.
- **Fixture case**: argument list, exit code, standard output and standard error. Each case is
  either real (with its ai-dev version) or synthetic.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100 % of the fixture cases in FR-001 and FR-002 have a test that decodes them and checks
  the expected report or failure.
- **SC-002**: Every synthetic contract violation in FR-002 decodes as a failure. None decodes as a
  report.
- **SC-003**: Running the capture script again against ai-dev v0.7.0 reproduces the committed real
  fixtures, apart from the normalization documented in the README.
- **SC-004**: A search of the committed fixtures finds no personal path, user name, real e-mail
  address or secret.
- **SC-005**: NEO v0.2.0 and the build of this feature show the same states, texts and menu, and start
  the same ai-dev processes. All existing tests pass unchanged, as do gates G1–G8.
- **SC-006**: The fake ai-dev replays 100 % of the new cases byte for byte.

## Assumptions

- ai-dev v0.7.0 is the source of real fixtures, as in spec 004. The three read-only commands
  exist since v0.4.0. A v0.8.0 capture is not part of this spec.
- `workflow transition` (a read-only check) and the text formats stay out of scope. NEO does not use
  them yet.
- No new third-party dependency is needed.
- The engine's agent inputs (spec 004 FR-008) and any app trigger for them stay for ANP-24. This spec
  does not connect the decoded results to the engine.
- The Python and Linux halves of ANP-16 and ANP-17 stay open. Those tickets move to Done only when
  both halves are done.
- Out of scope: the panel (ANP-22), notifications (ANP-23), actions (ANP-24, ANP-25, ANP-26),
  several projects (ANP-20, ANP-27), and Linux.

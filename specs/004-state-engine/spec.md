# Feature Specification: State Engine with the Priority Map (macOS)

**Feature Branch**: `feature/004-state-engine`

**Feature ID**: `004`

**Jira**: ANP-21 (state engine with the priority map, RF-05), in epic ANP-4 (read-only MVP). Only macOS
is in scope.

**Created**: 2026-12-18

**Status**: Approved for planning on 2026-12-18

**Input**: After specs 001 to 003 were merged, the owner chose ANP-21 as the next specification ("Sí,
empieza", 2026-12-18, answering whether to start with the ANP-16/ANP-17 review and then the ANP-21
spec). This is a declared, unauthenticated assertion.

## Clarifications

### Session 2026-12-18

- **Contract facts that shaped this specification** (read in `~/Developer/ai-dev`; no field is guessed):
  - `ai-dev workflow next --format json <id>` (`specs/005-sdd-workflow/contracts/workflow-next.md`,
    `next-step-rules.md`) has five outcomes. `step_recommended` (exit 0) applies to every non-terminal
    state with its artifacts present: `draft` → `specify`, `specified` → `plan`, `planned` → `tasks`,
    `tasked` → `implement`, `implemented` → `review`. The other four are `workflow_terminal` (exit 0, for
    `approved` and `abandoned`), `artifacts_inconsistent`, `feature_unknown` and `state_invalid` (exit 1).
    A usage or output failure exits 2.
  - `ai-dev doctor --format json` (`specs/001-environment-doctor/contracts/cli-contract.md`, amended by
    ai-dev feature 013) reports `overall` (`ready` or `not_ready`, `ready` only when every check
    passes) and `checks`. Each check has a stable `id`, plus `name`, `area`, `status` (`pass` or `fail`),
    `explanation` and `remediation`. There are eight check ids: `git-tool`, `speckit-tool`,
    `coding-agent-tool`, `git-repository`, `speckit-initialized`, `constitution`, `claude-integration`
    and `codex-integration`.
  - `ai-dev watch` (`ai-dev.watch/v1`, `specs/015-watch/contracts/watch.md`):
    - The `snapshot` carries each feature's `next` (the exact `workflow next` object) and the project's
      `environment` (the exact `doctor` object).
    - `next_step_changed` and `environment_changed` report later changes.
    - `workflow_state_changed` carries `human_gate`, which is non-null only for a recorded human
      decision. `watch` never emits `transition_applied` (ANP-21 comment 10001).
  - `ai-dev agent run` (`specs/002-coding-agent-execution/contracts/agent-run.md`) ends with exactly one
    of `agent_succeeded`, `agent_failed` or `execution_failed`.
- **Sugerente.** The owner chose "Next step is the user's" on 2026-12-18: NEO suggests when
  `workflow next` reports `step_recommended` in `draft`, `specified`, `planned` or `tasked`. In
  `implemented`, Esperando revisión applies, which has a higher priority. Options rejected:
  - "Only on a change": suggest for a while after `next_step_changed`;
  - "Not yet": no trigger in this spec.

  This is a declared, unauthenticated assertion.
- **Indispuesta.** The owner chose "doctor fails" on 2026-12-18: NEO is unwell when `ai-dev doctor`
  reports a failure, or when a watch `environment_changed` turns a check to fail. Options rejected:
  missing artifacts (`artifacts_inconsistent`), and an unavailable agent per `setup show`. This is a
  declared, unauthenticated assertion.
- **Which doctor failures count.** In this repository `doctor` reports `not_ready` only because
  `codex-integration` fails, and the project does not use Codex. The owner chose "Ignore unused
  agents" on 2026-12-18:
  - any failing check counts;
  - except that `claude-integration` and `codex-integration` are excused while the other one passes,
    since one working agent integration is enough.

  Options rejected: "Only Environment area", and "Any failing check" (exactly `overall`). This is a
  declared, unauthenticated assertion.
- **Preocupada, Trabajando, Satisfecha.** The owner chose "Engine only" on 2026-12-18: the engine
  accepts agent-run inputs and is tested with them, so the priority map is complete. The app has no
  trigger for these states until ANP-24 adds `agent run`. Option rejected: leaving them out of this
  spec. This is a declared, unauthenticated assertion.
- **How long the moments last.** The owner chose "10 seconds" on 2026-12-18. After that time NEO
  returns to whatever else applies:
  - Celebración follows a recorded human approval;
  - Satisfecha follows `agent_succeeded`.

  Options rejected: 1 minute, and "Until next change". This is a declared, unauthenticated assertion.
- **Fixtures.** The ai-dev installed on this Mac is now v0.7.0, while the existing fixtures and
  CLAUDE.md §4 name v0.5.2. The owner chose "v0.7.0 in its own folder" on 2026-12-18:
  - the new `workflow next` and `doctor` fixtures are captured from v0.7.0 into
    `fixtures/ai-dev/v0.7.0/`;
  - the v0.5.2 fixtures stay;
  - CLAUDE.md's "current release" line is updated.

  Option rejected: reinstalling v0.5.2 to capture them. This is a declared, unauthenticated assertion.
- **Approval.** The owner approved this specification as written on 2026-12-18 ("Sí, apruebo"),
  answering whether to approve spec 004 and go on to `/speckit-plan`. This is a declared,
  unauthenticated assertion.
- **Analysis remediation.** After the first `/speckit-analyze` pass, the owner approved on 2026-12-18
  all seven proposed edits ("Sí, aplícalas"): accessibility tests for Indispuesta and Celebración
  (C1), a test of a moment that ended during sleep (C2), a live next-step latency step in M18 (C3),
  FR-010 reading `workflow next` and `doctor` only after a state report (I1), how ANP-25 sets
  `approvedAt` (U1), a note that the agent states need faces before ANP-24 makes them reachable (K1),
  and T038's wording (W1). This is a declared, unauthenticated assertion.
- **Plan approval.** The owner approved `plan.md` and its design documents on 2026-12-18 ("Sí,
  apruebo"), answering whether to approve the plan and go on to `/speckit-tasks`. This is a declared,
  unauthenticated assertion.

### Session 2026-12-19

- **A `git checkout` that restores an approval.** In manual check M22, restoring with `git checkout`
  a record that already held the approval made `ai-dev watch` emit `workflow_state_changed` to
  `approved` with a `human_gate` whose `decision` is `approval` (an earlier one, by its
  `decided_at`), because the restored entries chain from `implemented` to `approved` (015 contract,
  F015-FR-008). NEO celebrated. This contradicted this spec, `quickstart.md` M22 and `CLAUDE.md`
  §3.4, which assumed a checkout carries no `human_gate`. Options offered: A accept the contract,
  B celebrate only when `decided_at` is recent, C ask for a change in ai-dev. The owner chose
  "Acepta el contrato (A)" on 2026-12-19: a record with an approval entry is a recorded approval
  whatever restored it; only the wording changes, not the code. This is a declared, unauthenticated
  assertion.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - NEO shows the most urgent thing (Priority: P1)

A developer glances at NEO and always sees the most urgent of what applies to the chosen feature. A
pending review beats a suggestion; a broken environment never hides a pending review.

**Why this priority**: it is the point of ANP-21 and of NEO itself: one look tells what needs attention
first.

**Independent Test**: feed the engine combinations of inputs from fixtures, for example `implemented`
with a failing doctor check, and check the state and reason it returns.

**Acceptance Scenarios**:

1. **Given** a feature in `implemented` and a failing doctor check, **When** NEO decides its state,
   **Then** it shows Esperando revisión, because that state has the higher priority.
2. **Given** several states apply at once, **When** NEO decides, **Then** it shows the one highest in
   this order: Preocupada, Esperando revisión, Sugerente, Trabajando, Indispuesta, Satisfecha,
   Celebración, Reposo.
3. **Given** the same inputs, **When** the engine runs twice, **Then** it returns the same state and
   reason both times.

---

### User Story 2 - NEO suggests the next step (Priority: P1)

When the next SDD step is the developer's to take (specify, plan, tasks or implement), NEO says so.

**Why this priority**: it is the first state beyond the prototype's three that the app can show
today, and it turns NEO from a status light into a guide.

**Independent Test**: with a feature in `draft`, `specified`, `planned` and `tasked`, NEO shows
Sugerente with the recommended activity. With `approved` or `abandoned` it shows Reposo.

**Acceptance Scenarios**:

1. **Given** a feature in `planned` whose `workflow next` reports `step_recommended` with activity
   `tasks`, **When** NEO updates, **Then** it shows Sugerente, and its text names the activity `tasks`
   as ai-dev reported it.
2. **Given** a feature in `implemented`, **When** NEO updates, **Then** it shows Esperando revisión,
   not Sugerente.
3. **Given** a feature in `approved` or `abandoned` (`workflow_terminal`), **When** NEO updates,
   **Then** it shows Reposo.
4. **Given** `workflow next` reports `artifacts_inconsistent`, **When** NEO updates, **Then** it does
   not suggest. It shows whatever else applies, Reposo if nothing does.
5. **Given** live updates are running, **When** a `next_step_changed` arrives, **Then** NEO's state
   follows it without waiting for a poll.

---

### User Story 3 - NEO feels unwell when the environment is broken (Priority: P2)

When ai-dev's doctor finds a real problem, NEO looks unwell and names the failing check, so the
developer knows the tooling needs fixing.

**Why this priority**: a broken toolchain blocks every step, but it ranks below reviews and
suggestions in the map.

**Independent Test**: with doctor fixtures where checks pass or fail, check when NEO is Indispuesta and
which check its text names.

**Acceptance Scenarios**:

1. **Given** `git-tool` fails and nothing of higher priority applies, **When** NEO updates, **Then** it
   shows Indispuesta, and its text names that check as ai-dev reports it.
2. **Given** only `codex-integration` fails while `claude-integration` passes, **When** NEO updates,
   **Then** it does not show Indispuesta.
3. **Given** both `claude-integration` and `codex-integration` fail, **When** NEO updates, **Then** it
   shows Indispuesta.
4. **Given** live updates are running and an `environment_changed` turns a check from pass to fail,
   **When** it arrives, **Then** NEO's state follows it, and returns when the check passes again.

---

### User Story 4 - NEO celebrates a human approval, and only that (Priority: P2)

When a person records an approval for the chosen feature, NEO celebrates for 10 seconds. A change to
`approved` without a recorded approval does not celebrate.

**Why this priority**: it rewards the human gate and must never be confused with an agent finishing
(CLAUDE.md rule 3.4).

**Independent Test**: replay the real `approval-live` watch fixture (with `human_gate` decision
`approval`) and the synthetic `approval-without-gate` one. The first celebrates for 10 seconds, the
second does not.

**Acceptance Scenarios**:

1. **Given** live updates are running, **When** a `workflow_state_changed` to `approved` arrives with
   a `human_gate` whose `decision` is `approval`, **Then** NEO shows Celebración for 10 seconds, then
   whatever else applies.
2. **Given** a change to `approved` with `human_gate` null (for example a manual edit of the record),
   **When** it arrives, **Then** NEO does not celebrate. A `git checkout` that restores a record with
   its approval entry arrives with a `human_gate` and celebrates (see *Clarifications*, 2026-12-19).
3. **Given** a `human_gate` whose `decision` is `abandonment`, **When** it arrives, **Then** NEO does
   not celebrate.
4. **Given** NEO polls every 30 seconds because live updates are unavailable, **When** the feature is
   found in `approved`, **Then** NEO does not celebrate, because a poll cannot see a recorded approval.
5. **Given** NEO starts, or the chosen feature changes, while the feature is already `approved`,
   **When** the first snapshot arrives, **Then** NEO does not celebrate.

---

### User Story 5 - The engine knows the agent states before the app can trigger them (Priority: P3)

The engine already decides Preocupada, Trabajando and Satisfecha from agent-run inputs, so ANP-24 only
has to feed them.

**Why this priority**: the owner chose to complete the priority map now ("Engine only"), but no user
sees these states until ANP-24.

**Independent Test**: unit tests of the engine with agent-run inputs. No app test, because the app
gives no such input yet.

**Acceptance Scenarios**:

1. **Given** an agent run is in progress, **When** the engine decides, **Then** it returns Trabajando,
   unless something of higher priority applies.
2. **Given** the latest agent run ended with `agent_failed` or `execution_failed`, **When** the engine
   decides, **Then** it returns Preocupada, above everything else.
3. **Given** the latest agent run ended with `agent_succeeded` less than 10 seconds ago, **When** the
   engine decides, **Then** it returns Satisfecha, unless something of higher priority applies; never
   Celebración.

---

### Edge Cases

- **Reads that fail.** `workflow next` or `doctor` may exit 2, time out or print output NEO cannot
  decode. NEO then shows Desconocida with a reason naming that read. It never guesses the missing
  input (CLAUDE.md rule 3.5). An exit 1 with a valid report is a domain result, not a failure.
- **Agent failure and Desconocida.** An agent failure and an unreadable state never compete:
  Desconocida wins whenever the workflow state, the next step or the environment cannot be read.
- **The agent integration check that does not apply.** When only one of `claude-integration` and
  `codex-integration` fails, NEO ignores it. Every other check counts, even in a project that does not
  need it.
- **Unknown members and checks.** NEO ignores unknown members, outcomes and event types (the contracts
  allow additions). A check id NEO does not know still counts when it fails, so a new failure is never
  hidden.
- **A new event during a moment.**
  - A higher-priority state arriving during Celebración or Satisfecha takes over at once.
  - The moment's 10 seconds keep running underneath: when the higher state ends, NEO goes back to the
    moment only if its 10 seconds have not passed.
- **Repeated approvals.** A second recorded approval starts a new 10-second Celebración.
- **Sleep.** A moment that would have ended while the Mac slept has ended on wake.
- **Reduce Motion.** With Reduce Motion on, Celebración and every new face are shown without
  animation (ANP-32).
- **Project text is untrusted.** The recommended activity, check names and explanations come from
  ai-dev. They are shown as plain text, verbatim (CLAUDE.md rules 3.6 and 3.10).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The state engine MUST return exactly one of NEO's nine states, with a reason, from its
  inputs. It is a pure function: the same inputs give the same output, and it does no I/O. Its inputs
  include the current time, so the 10-second moments are decided without a clock inside it.
- **FR-002**: Unless Desconocida applies, the engine MUST pick the highest applicable state in this
  order: Preocupada, Esperando revisión, Sugerente, Trabajando, Indispuesta, Satisfecha, Celebración,
  Reposo. Reposo applies when nothing else does.
- **FR-003**: The engine MUST return Desconocida, with a reason, when any input NEO needs cannot be
  read: the workflow state (as in specs 001 and 002), the next step or the environment. A read fails on
  exit 2, an undecodable report, an unrecognized `schema_version` or a timeout.
- **FR-004**: Esperando revisión MUST keep spec 001's rule: the chosen feature is in `implemented`.
- **FR-005**: Sugerente MUST apply when `workflow next` reports `step_recommended` and the state is
  `draft`, `specified`, `planned` or `tasked`. Its reason names the recommended activity verbatim.
  `workflow_terminal`, `artifacts_inconsistent`, and `step_recommended` in `implemented` never make
  NEO suggest.
- **FR-006**: Indispuesta MUST apply when at least one doctor check has `status` `fail`, ignoring a
  failing `claude-integration` or `codex-integration` while the other one passes. Its reason names the
  first failing check that counts, by the `name` ai-dev reports, in ai-dev's order.
- **FR-007**: Celebración MUST apply for 10 seconds after NEO receives a `workflow_state_changed` for
  the chosen feature with `to` `approved` and a non-null `human_gate` whose `decision` is `approval`.
  The engine also accepts a `transition_applied` to `approved` from an `ai-dev workflow approve`
  launched from NEO as a celebration input, for ANP-25. Nothing else makes NEO celebrate. In
  particular, a snapshot, a poll, `human_gate` null, an `abandonment` decision and `agent_succeeded`
  never do.
- **FR-008**: The engine MUST accept agent-run inputs and decide from them:
  - an agent run in progress is Trabajando;
  - a latest run that ended with `agent_failed` or `execution_failed` is Preocupada;
  - a latest run that ended with `agent_succeeded` less than 10 seconds ago is Satisfecha.

  In this feature the app MUST NOT give these inputs (ANP-24 will).
- **FR-009**: With live updates, NEO MUST take the next step and the environment from the watch
  `snapshot` (each feature's `next`, the project's `environment`), then from `next_step_changed` and
  `environment_changed`.
- **FR-010**: Without live updates, each 30-second poll MUST read, through ai-dev only, the workflow
  state and, when that read returns a report, `workflow next` and `doctor` for the chosen feature and
  project. All three run with an absolute
  path and an exact argument list, with the feature id as a separate argument.
- **FR-011**: When a moment ends (10 seconds after it started), NEO MUST update its state without
  waiting for a new event or poll. It MUST NOT wake more often than once per moment to do so.
- **FR-012**: Each state the app can now show MUST have a distinct placeholder face, readable without
  color, plus a text label and a VoiceOver label, in English and Spanish:
  - new: Sugerente, Indispuesta and Celebración;
  - kept: Esperando revisión, Reposo and Desconocida.

  Celebración may animate only when Reduce Motion is off.
- **FR-013**: The status text and the menu MUST show the reason of the state:
  - the recommended activity for Sugerente;
  - the failing check's name for Indispuesta;
  - the Desconocida reasons, which keep spec 001's and 002's texts.

  ai-dev's text is shown verbatim, as plain text.
- **FR-014**: The engine MUST be tested against shared fixtures:
  - real v0.7.0 outputs of `workflow next` for each outcome NEO can provoke, and of `doctor` (passing,
    failing, and with only one agent integration failing);
  - the existing v0.5.2 workflow-state and watch fixtures;
  - synthetic watch cases for `next_step_changed` and `environment_changed`.
- **FR-015**: NEO MUST NOT read, watch or write any ai-dev file to learn these inputs (CLAUDE.md
  rule 3.1), and MUST NOT run any state-changing ai-dev command.

### Key Entities

- **Engine inputs**: everything known about the chosen feature at one instant:
  - the workflow-state result;
  - the next-step result (outcome and activity, or a read failure);
  - the environment result (the checks, or a read failure);
  - the last recorded approval and when it arrived;
  - the agent-run status (none, running, or finished with an outcome and when);
  - the current time.
- **NEO status**: the state chosen, its reason, the feature id and, when known, the workflow state.
  Extends spec 001's status with the new reasons.
- **Moment**: a celebration or a satisfaction, with the instant it started. It is active for
  10 seconds.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For every combination of the fixture inputs, the state shown matches the priority map,
  with zero mismatches in the automated tests.
- **SC-002**: A recorded human approval shows Celebración within 2 seconds of the watch event, for
  10 ± 1 seconds. A change to `approved` without one never shows it (0 of the test cases).
- **SC-003**: With live updates, a change of next step or environment shows on NEO within 2 seconds of
  the event (the same budget as spec 002's FR-006).
- **SC-004**: In this repository, where only `codex-integration` fails, NEO never shows Indispuesta.
- **SC-005**: Idle use stays within ANP-10's budget (CPU below 1 %, memory below 150 MB), re-measured
  with live updates and with polling.
- **SC-006**: Every state the app can show passes the accessibility check: distinct without color, a
  text label and a VoiceOver label, in English and Spanish.

## Assumptions

- **Scope.**
  - Only the chosen feature of the single registered project is covered, as in specs 001 and 002.
  - Out of scope:
    - the bubble and panel (ANP-22);
    - notifications (ANP-23);
    - every action: `agent run`, approve, abandon (ANP-24 to ANP-26);
    - several projects (ANP-20, ANP-27);
    - the final art and animations (ANP-11, ANP-12);
    - Linux and Python.
- **Faces.** Faces for Preocupada, Trabajando and Satisfecha come with ANP-24, when the app can reach
  those states. Until the design exists, every new face is a vector placeholder behind the existing
  renderer protocol.
- **Polling.** `doctor` runs at most once per 30-second poll, and only while live updates are
  unavailable. With live updates, ai-dev's own `--environment-interval` (60 seconds by default)
  revalidates the environment.
- **Minimum version.** The minimum ai-dev version stays v0.4.0. `workflow next` and `doctor` exist in
  every version NEO accepts. This is checked when the fixtures are captured, and the plan will confirm
  it.
- **ANP-16 and ANP-17.** This spec adds the `workflow next` and `doctor` adapter pieces and fixtures
  they need. The remaining parts of those tickets stay open:
  - `workflow guide` and `setup show` fixtures;
  - `configuration_invalid` and `agent_unavailable` cases;
  - the Python side.

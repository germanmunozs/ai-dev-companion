# Research: State Engine with the Priority Map

All facts below were read on 2026-12-18 in `~/Developer/ai-dev` (contracts and `CHANGELOG.md`) or
observed with the installed ai-dev v0.7.0. No field is guessed.

## E1. `workflow next` contract

- **Decision**: decode `ai-dev workflow next --format json -- <id>` as `NextStepReport`.
  - Required keys, per outcome (`specs/005-sdd-workflow/contracts/workflow-next.md`):

    | Outcome | Exit | Keys |
    |---|---|---|
    | `step_recommended` | 0 | `feature_id`, `current_state`, `activity`, `role` |
    | `workflow_terminal` | 0 | `feature_id`, `current_state` |
    | `artifacts_inconsistent` | 1 | `feature_id`, `current_state`, `missing_artifacts` (non-empty) |
    | `feature_unknown` | 1 | `feature_id` |
    | `state_invalid` | 1 | `feature_id` |

  - A key the table marks absent must be absent.
  - A usage or output failure exits 2.
  - Observed with v0.7.0:
    `{"feature_id":"004-state-engine","outcome":"step_recommended","current_state":"draft","activity":"specify","role":"specification"}`,
    exit 0.
- **Rationale**: the same validation as spec 001's `WorkflowStateReport`: exit code and outcome must
  agree, `feature_id` must equal the requested id, `current_state` must be a canonical state, and
  unknown keys are ignored. `activity` is kept verbatim for display.
- **Alternatives considered**: deriving the next activity from the workflow state inside NEO. Rejected:
  ai-dev owns the rules (constitution II), and NEO would drift when ai-dev changes them.

## E2. Versions

- **Decision**: no change to the minimum version (v0.4.0). The new fixtures come from v0.7.0.
- **Rationale**:
  - `workflow next` (005) and `doctor` (001) shipped in v0.1.0.
  - `doctor`'s eight check ids, with `coding-agent-tool` replacing the two agent tool checks, date
    from v0.2.0.
  - `watch` (v0.4.0) puts the exact `workflow next` and `doctor` objects in its snapshot.
  - v0.5.x to v0.8.0 change nothing NEO reads. v0.8.0 adds `workflow guide --shell` and Windows
    support; v0.7.0 adds `ai-dev update`.
  - The installed ai-dev is v0.7.0 (owner's decision "v0.7.0 in its own folder").
- **Alternatives considered**: capturing from v0.8.0. Rejected: the owner chose the installed version,
  and the contracts are the same.

## E3. `doctor` contract

- **Decision**: decode `ai-dev doctor --format json` as `EnvironmentReport`:
  - `overall` is `ready` or `not_ready`;
  - `checks` is a non-empty array whose items have `id`, `name` and `status` (`pass` or `fail`);
  - `explanation`, `remediation` and `area` are read but not required for the decision;
  - exit 0 ⇔ `ready`, exit 1 ⇔ `not_ready`, exit 2 is a usage error;
  - a report where `overall` disagrees with the checks (`ready` with a failing check, or `not_ready`
    with none) is unreadable.

  The watch `environment` object is the same shape, without an exit code; its `overall` is checked
  the same way.
- **Rationale**: `specs/001-environment-doctor/contracts/cli-contract.md` and its schema, as amended
  by feature 013. With v0.7.0 in this repository: `not_ready`, exit 1, and only `codex-integration`
  fails.
- **Alternatives considered**: using `overall` alone. Rejected by the owner ("Ignore unused agents").

## E4. Which failures count

- **Decision**: a check counts when its `status` is `fail`. The exception: `claude-integration` or
  `codex-integration` is excused while the other of the two passes. An unknown id that fails counts.
  The reason is the first counting check in ai-dev's order, by `name`.
- **Rationale**: owner's decision of 2026-12-18; a new failure is never hidden.

## E5. Watch members

- **Decision**: `WatchEvent` additionally reads these members:
  - from `snapshot`, each feature's `next` and the `environment`;
  - from `next_step_changed`, its `feature` and `next`;
  - from `environment_changed`, its `environment` (the full object; the per-check list is not needed);
  - from `workflow_state_changed`, its `to` and `human_gate.decision`.

  A malformed new member makes the line rejected, as today. That ends the session, and NEO restarts it
  (spec 002 rules).
- **Rationale**: `specs/015-watch/contracts/watch.md`, event table and shared objects.
- **Alternatives considered**: tolerating a malformed `next` or `environment`. Rejected: fail closed
  (constitution II).

## E6. Reads that disagree

- **Decision**: in a poll, the next step is used only if its `current_state` equals the state just
  read. Otherwise NEO does not suggest in this poll. A `feature_unknown` or `state_invalid` from
  `workflow next` while the state read was a report counts as a disagreement too.
- **Rationale**: the two commands run one after the other, so a change between them is possible. The
  next poll or event resolves it. Showing Desconocida for a race would be noise.

## E7. Moments without a clock in the engine

- **Decision**: `EngineInputs.now` and the instants (`approvedAt`, the agent run's `endedAt`) are
  `ContinuousClock.Instant`. A moment is active while `now < start + 10 s`. The engine returns
  `changesAt` = the earliest end of an active moment, or nil. `StatusRefresher` sleeps until
  `changesAt` once, then re-runs the engine. A new publish cancels and reschedules that single wake.
- **Rationale**: `ContinuousClock` keeps counting while the Mac sleeps, so a moment that would have
  ended during sleep has ended on wake (spec edge case). One wake per moment (FR-011).
- **Alternatives considered**:
  - `Date`: rejected, because a change of the wall clock would move the moment;
  - a repeating timer: rejected for its idle cost.

## E8. Where the approval instant is taken

- **Decision**: `LiveSession` reports a recorded approval: a `workflow_state_changed` for the observed
  feature with `to: "approved"` and `human_gate.decision == "approval"`. `LiveUpdater` yields
  `.recordedApproval(target:)` before the matching observation. `StatusRefresher` records
  `ContinuousClock.now` if the target, project and feature, is the current one (code review,
  2026-12-19: the feature id alone let a stale approval of another project through). Never from a snapshot, a poll,
  `feature_added` or a resync.
- **Rationale**: FR-007; the Model owns time (ADR-007).

## E9. Faces

- **Decision**: three new static placeholder drawings in `PlaceholderFace`:
  - Sugerente: a raised eyebrow and a small arrow;
  - Indispuesta: drooping eyes and a wavy mouth;
  - Celebración: closed happy eyes and a wide smile with sparks.

  Each differs in shape, not only color. No animation in this feature. The existing breathing and blink
  rules apply unchanged.
- **Rationale**: the final art is ANP-11/12. A static face meets Reduce Motion and the idle budget.
- **Alternatives considered**: animating Celebración now. Rejected (YAGNI). The spec allows it but
  does not require it.

## E10. Fixtures

- **Decision**:
  - Extend `scripts/capture-fixtures.sh` with `workflow next` (every state of its throw-away project,
    plus `artifacts_inconsistent` by deleting a required file there, `feature_unknown`,
    `state_invalid`, and a usage error with a whitespace id) and `doctor` (the throw-away project,
    whose Spec Kit integrations it sets up, and this repository's case).
  - Store them in `fixtures/ai-dev/v0.7.0/{workflow-next,doctor}/<case>/{argv,exit,stdout,stderr}`, as
    the v0.5.2 ones.
  - Add a synthetic case only where a real one cannot be produced reliably, and name it so in
    `fixtures/fake-ai-dev/synthetic/README` (en + es): `doctor/all-pass` (it needs every tool
    installed) and `doctor/both-integrations-fail`.
- **Rationale**: constitution VII (real outputs, shared fixtures); spec FR-014.

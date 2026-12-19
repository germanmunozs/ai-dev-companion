# Contract: How NEO Reads `workflow next`, `doctor` and the New Watch Members

This extends spec 001's `ai-dev-consumption.md` and spec 002's `ai-dev-watch-consumption.md`. Those
rules still apply.

## Commands (polling mode only)

Run in this order by `AIDevClient.observe`, each with the absolute executable path, the project folder
as the current directory, no shell, and the usual timeout and output cap:

| # | argv after the executable | Runs when |
|---|---|---|
| 1 | `workflow state --format json -- <id>` | always (spec 001) |
| 2 | `workflow next --format json -- <id>` | step 1 returned a report |
| 3 | `doctor --format json` | step 1 returned a report |

No other command is added. All three are read-only (CLAUDE.md §4), so gate G5's state-changing
grep needs no change.

## Accepting a `workflow next` report

- **Exit codes.**
  - Exit 2 → `.failed(.exit2)`.
  - Exit 0 or 1 → decode one JSON object.
  - Any other exit → `.failed(.unreadable)`.
- **Validity.** The report must hold all of these, or it is `.failed(.unreadable)`:
  - `feature_id` equals the requested id;
  - the outcome and exit code agree (research E1 table);
  - the required keys are present and the absent ones are absent;
  - `current_state`, when present, is a canonical state token;
  - `missing_artifacts`, when present, is a non-empty array of strings.
- **Unknown keys** are ignored.
- **Unknown outcome** (a new outcome ai-dev may add): `.failed(.unreadable)`, which fails closed to
  Desconocida.
- **Disagreement with step 1** (research E6): the report is kept, but the engine suggests only when
  `current_state` equals the state of step 1.

## Accepting a `doctor` report

- **Exit codes.**
  - Exit 2 → `.failed(.exit2)`.
  - Exit 0 must come with `overall: "ready"`, and exit 1 with `overall: "not_ready"`; otherwise the
    report is `.failed(.unreadable)`.
- **Checks.** `checks` must be a non-empty array. Each item has string `id`, `name` and `status`,
  with `status` either `pass` or `fail`.
- **Consistency.** `ready` holds exactly when no check fails.
- **Unknown members** are ignored. An unknown check id is kept, and it counts if it fails.

## Watch members (`ai-dev.watch/v1`)

| Event | Members NEO now reads | Meaning for the observed feature |
|---|---|---|
| `snapshot` | `features[].next`, `environment` | Initial next step and environment |
| `next_step_changed` | `feature`, `next` | New next step, if `feature` is the observed one |
| `environment_changed` | `environment` | New environment (the per-check list is ignored) |
| `workflow_state_changed` | `to`, `human_gate.decision` | `to == "approved"` with `decision == "approval"` is a recorded approval |

- `next` and `environment` are validated with the rules above, without an exit code. For `next`, the
  implied exit code comes from its outcome. For `environment`, `overall` is checked against the checks.
- A present but malformed member rejects the line, so the session restarts (spec 002).
- `human_gate` may be null or absent; both mean no recorded decision. A non-null `human_gate` without a
  string `decision` rejects the line.
- A recorded approval is reported only from `workflow_state_changed`. A `snapshot`, `feature_added`
  and the snapshot after `resync_required` never report one.

## Never

- NEO never runs `workflow approve`, `workflow abandon` or `agent run` in this feature.
- NEO never reads `workflow-state.json`, `.ai-dev/*` or any project file to learn these inputs.

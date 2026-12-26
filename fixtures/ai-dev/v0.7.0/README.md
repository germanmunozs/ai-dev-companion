# Real ai-dev fixtures: v0.7.0

Captured from a real ai-dev by `scripts/capture-fixtures.sh` (research R16,
[contracts/fixtures-and-fake.md](../../../specs/001-notch-prototype/contracts/fixtures-and-fake.md)).
Never edit these files by hand; capture them again instead.

| Item | Value |
|---|---|
| ai-dev version | v0.7.0 |
| ai-dev commit | c4e6b47951f765e4ec334934ad49338e08dab956 |
| Platform | darwin/arm64 |
| Capture date (UTC) | 2026-12-22 |
| Command | `scripts/capture-fixtures.sh ~/.local/bin/ai-dev` |

Each case directory holds `argv` (arguments after the executable, one per line), `stdout` and
`stderr` (byte for byte) and `exit` (exit code, decimal, newline). The commands ran in a throw-away
project with one feature per workflow state, advanced with `workflow approve` and `workflow abandon`
by the fixture approver `fixtures@example.invalid`; `state-invalid` has a malformed record written by the script.
The project was deleted after the capture.

## `watch/` (specs 002 and 006)

Each `watch/<case>/stdout` holds NDJSON (`ai-dev.watch/v1`), one event per line, as ai-dev printed it.
`time`, `project` and artifact dates are real values; tests never compare them.

| Case | Arguments after `ai-dev` | Content |
|---|---|---|
| `help` | `watch --help` | exit 0; help text on standard output |
| `snapshot-implemented` | `watch --format json --once --feature implemented` | one `snapshot`, exit 0 |
| `snapshot-feature-unknown` | `watch --format json --once --feature feature-unknown` | `snapshot` with `feature_unknown`, exit 0 |
| `snapshot-option-like-id` | `watch --format json --once --feature --help` | `snapshot` with `--help` as `feature_unknown`, exit 0 |
| `snapshot-state-invalid` | `watch --format json --once --feature state-invalid` | `snapshot` with `state_invalid`, exit 0 |
| `usage-dotdot` | `watch --format json --once --feature ..` | no event; usage on standard error; exit 2 |
| `whitespace-id` | `watch --format json --once --feature " "` | `watch_stopped` `internal_error`, exit 2 (spec 002 research W12) |
| `approval-live` | `watch --format json --feature implemented` | live run while the script approved `implemented` → `approved`, then SIGTERM: `snapshot`, `workflow_state_changed` with `human_gate`, other events depending on timing, `watch_stopped` `signal`; exit 0 |
| `project-snapshot` | `watch --format json --once` | one `snapshot` with every feature of the project, exit 0 |
| `project-empty` | `watch --format json --once` | the same in an empty folder: no features, exit 0 |
| `project-approval-live` | `watch --format json` | live run on the whole project while the script approved `waiting-review`, then SIGTERM; like `approval-live` |

`--once --feature` is used only to capture. NEO passes `--once` for the whole project (spec 006).

## `workflow-next/` (spec 004)

Each case runs `workflow next --format json -- <case>` in the throw-away project.

| Case | Content |
|---|---|
| `draft`, `specified`, `planned`, `tasked`, `implemented` | `step_recommended`, exit 0 |
| `approved`, `abandoned` | `workflow_terminal`, exit 0 |
| `artifacts-inconsistent` | a `planned` feature whose `plan.md` the script deleted: `artifacts_inconsistent`, exit 1 |
| `feature-unknown` | `feature_unknown`, exit 1 |
| `state-invalid` | `state_invalid`, exit 1 |
| `usage-whitespace-id` | id `" "`: no output, usage on standard error, exit 2 |

## `doctor/` (spec 004)

| Case | Content |
|---|---|
| `not-a-repository` | `doctor --format json` in the throw-away project, which is not a Git repository: `not_ready`, exit 1 |
| `codex-integration-only` | `doctor --format json` in this repository, which has Claude's Spec Kit integration only: `not_ready` with only `codex-integration` failing, exit 1 |

The coding-agent check, `agents` and `setup-show` report the agents found on the `PATH` of the shell that
ran the script, so they change when that `PATH` or the installed agents change.

## spec 005: `workflow-guide/`, `setup-show/`, `agents/`, `agent-select/`, `agent-run/`, `workflow-approve/`, `workflow-abandon/`

These cases come from spec 005 (research F2–F7 and F10).
- Cases that need a configuration or change a project ran in copies of the throw-away project, made
  before any change.
- The configurations were written with ai-dev's own `setup apply`, except `configuration-invalid`,
  whose `.ai-dev/agents.json` the script wrote by hand in its copy.
- `factory-droid` is the first agent that `agents` reported as unavailable on the capturing Mac.
- No case started a coding agent. Every `agent-run` case failed before launch, and no instruction was
  passed to an available agent.

### `workflow-guide/` (`workflow guide --format json -- <id>`)

| Case | Content |
|---|---|
| `draft`, `specified`, `planned`, `tasked`, `implemented` | `step_recommended` with the built-in roles, `source` `built_in`, exit 0 |
| `approved`, `abandoned` | `workflow_terminal`, exit 0 |
| `artifacts-inconsistent` | `artifacts_inconsistent` with `missing_artifacts`, exit 1 |
| `feature-unknown` | `feature_unknown`, exit 1 |
| `state-invalid` | `state_invalid`, exit 1 |
| `agent-unavailable` | `tasked` with `implementation` assigned to `factory-droid`: `agent_availability` `unavailable`, no `run` template, exit 0 |
| `configuration-invalid` | `tasked` with an invalid configuration: `agent_availability` `configuration_invalid`, no `agent`, exit 0 |
| `usage-whitespace-id` | id `" "`: no output, usage on standard error, exit 2 |

### `setup-show/` (`setup show --format json`)

| Case | Content |
|---|---|
| `not-configured` | `not_configured`, `source` `built_in`, exit 0 |
| `configured-warning` | `configured` with `claude-code` and `factory-droid` chosen: warning `chosen_agent_unavailable:factory-droid`, exit 0 |
| `configured` | `configured` with `claude-code` and `codex-cli` chosen, no warning, exit 0 |
| `configuration-invalid` | `configuration_invalid` with `{code, value}` reasons, no `source`, empty `roles`, exit 1 |
| `usage-extra-argument` | `setup show --format json extra`: no output, exit 2 |

### `agents/`

| Case | Content |
|---|---|
| `listing` | `agents --format json`: the catalog with each agent's availability on the capturing Mac, exit 0 |
| `usage-extra-argument` | `agents --format json extra`: no output, exit 2 |

### `agent-select/` (`agent select --format json -- <role>`)

| Case | Content |
|---|---|
| `role-selected` | `specification`: `role_selected`, exit 0 |
| `agent-unavailable` | `implementation` assigned to `factory-droid`: `agent_unavailable` with `mapped_agent_id`, exit 1 |
| `role-unsupported` | `Implementation`: `role_unsupported`, exit 1 |
| `configuration-invalid` | `planning` with an invalid configuration: `configuration_invalid`, exit 1 |
| `usage-whitespace-role` | role `" "`: no output, exit 2 |

### `agent-run/` (`agent run --format json …`)

| Case | Arguments after `--format json` | Content |
|---|---|---|
| `unsupported-agent` | `no-such-agent hi` | `execution_failed`, "unsupported agent", exit 1 |
| `unavailable-agent` | `factory-droid hi` | `execution_failed`, "agent unavailable", exit 1 |
| `missing-instruction` | `claude-code`, standard input empty | `execution_failed`, "instruction required", exit 1 |
| `usage-no-agent` | none | no output, exit 2 |

### `workflow-approve/` and `workflow-abandon/`

Each runs `workflow approve` or `workflow abandon` as `workflow <verb> --format json --approver fixtures@example.invalid [--reason "fixture capture"] -- <id> <target>`.

| Case | Arguments after the options | Content |
|---|---|---|
| `workflow-approve/transition-applied` | `approve-implemented approved`, with a reason | `transition_applied`, decision `approval`, exit 0 |
| `workflow-approve/transition-applied-no-reason` | `approve-draft specified` | `transition_applied` without `reason`, exit 0 |
| `workflow-approve/transition-invalid` | `approved specified` | `transition_invalid`, exit 1 |
| `workflow-approve/artifacts-missing` | `planned tasked`, without `tasks.md` | `artifacts_missing`, exit 1 |
| `workflow-approve/target-unsupported` | `draft reviewing` | `target_unsupported`, exit 1 |
| `workflow-approve/feature-unknown`, `state-invalid` | `<case> specified` | that outcome, exit 1 |
| `workflow-approve/usage-no-approver` | no `--approver` | no output, exit 2 |
| `workflow-approve/usage-target-abandoned` | `draft abandoned` | no output, exit 2 (ai-dev 006 C-13) |
| `workflow-abandon/transition-applied` | `abandon-draft abandoned`, with a reason | `transition_applied`, decision `abandonment`, exit 0 |
| `workflow-abandon/transition-invalid` | `approved abandoned` | `transition_invalid`, exit 1 |
| `workflow-abandon/feature-unknown`, `state-invalid` | `<case> abandoned` | that outcome, exit 1 |
| `workflow-abandon/usage-wrong-target` | `draft planned` | no output, exit 2 (C-13) |
| `workflow-abandon/usage-no-reason` | no `--reason` | no output, exit 2 |

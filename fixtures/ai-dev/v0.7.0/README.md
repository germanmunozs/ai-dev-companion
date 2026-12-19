# Real ai-dev fixtures: v0.7.0

Captured from a real ai-dev by `scripts/capture-fixtures.sh` (research R16,
[contracts/fixtures-and-fake.md](../../../specs/001-notch-prototype/contracts/fixtures-and-fake.md)).
Never edit these files by hand; capture them again instead.

| Item | Value |
|---|---|
| ai-dev version | v0.7.0 |
| ai-dev commit | c4e6b47951f765e4ec334934ad49338e08dab956 |
| Platform | darwin/arm64 |
| Capture date (UTC) | 2026-12-18 |
| Command | `scripts/capture-fixtures.sh ~/.local/bin/ai-dev` |

Each case directory holds `argv` (arguments after the executable, one per line), `stdout` and
`stderr` (byte for byte) and `exit` (exit code, decimal, newline). The commands ran in a throw-away
project with one feature per workflow state, advanced with `workflow approve` and `workflow abandon`
by the fixture approver `fixtures@example.invalid`; `state-invalid` has a malformed record written by the script.
The project was deleted after the capture.

## `watch/` (spec 002)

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

`--once` is used only to capture; NEO never passes it.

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

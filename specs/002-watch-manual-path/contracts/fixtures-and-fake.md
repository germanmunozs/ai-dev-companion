# Contract: watch fixtures and the fake's watch mode (feature 002)

Extends spec 001's [fixtures-and-fake.md](../../001-notch-prototype/contracts/fixtures-and-fake.md). Same
case layout: a directory with `argv` (one element per line), `stdout`, `stderr` and `exit`. For watch
cases `stdout` is NDJSON, one event per line, exactly as ai-dev printed it.

## Real cases: `fixtures/ai-dev/v0.5.2/watch/<case>/`

Captured by `scripts/capture-fixtures.sh` in its throw-away project (approver `fixtures@example.invalid`).

| Case | argv after `ai-dev` | Expected content |
|---|---|---|
| `help` | `watch --help` | exit 0, help text on standard output (NEO reads only the exit code) |
| `snapshot-implemented` | `watch --format json --once --feature implemented` | one `snapshot`, exit 0 |
| `snapshot-feature-unknown` | `watch --format json --once --feature feature-unknown` | `snapshot` with `feature_unknown`, exit 0 |
| `snapshot-option-like-id` | `watch --format json --once --feature --help` | `snapshot` with `--help` as `feature_unknown`, exit 0 |
| `snapshot-state-invalid` | `watch --format json --once --feature state-invalid` | `snapshot` with `state_invalid`, exit 0 |
| `usage-dotdot` | `watch --format json --once --feature ..` | no event, usage on standard error, exit 2 |
| `whitespace-id` | `watch --format json --once --feature ' '` | `watch_stopped` `internal_error`, exit 2 (research W12) |
| `approval-live` | `watch --format json --feature implemented` while the script approves `implemented` → `approved`, then SIGTERM | `snapshot`, `workflow_state_changed` with `human_gate`, `next_step_changed`, … , `watch_stopped` `signal`; exit 0 |

`--once` is used only to capture; NEO itself never passes it. `time`, `project` and artifact dates are
real values and are never compared by tests. The capture fails unless every case matches its expected
content (first event type, last event type, exit code).

## Synthetic cases: `fixtures/fake-ai-dev/synthetic/watch/<case>/`

Hand-written from the real `approval-live` lines (same members), each with a README entry (English and
Spanish) saying what it tests.

| Case | What it contains |
|---|---|
| `seq-gap` | snapshot (1), state change (2), state change (4), snapshot (5) |
| `repeat-seq` | snapshot (1), state change (2), state change (2), snapshot (3) |
| `resync` | snapshot (1), `resync_required` (2), state change (3, ignored), snapshot (4) |
| `no-snapshot-first` | `heartbeat` (1) |
| `other-schema` | snapshot (1) with `schema_version` `ai-dev.watch/v2` |
| `not-json` | snapshot (1), then a line of plain text |
| `unknown-event-and-members` | snapshot (1) with extra members, an event of an unknown type (2), state change (3) with extra members |
| `feature-removed` | snapshot (1), `feature_removed` (2) |
| `other-feature` | snapshot (1), state change of another feature (2), `feature_added` of another (3) |
| `watch-unavailable` | `watch_stopped` (1) `watch_unavailable` with `detail` and `remedy`; exit 1 |
| `project-gone` | snapshot (1), `watch_stopped` (2) `project_gone`; exit 1 |
| `internal-error` | snapshot (1), `watch_stopped` (2) `internal_error`; exit 2 |
| `approval-without-gate` | snapshot (1) `implemented`, state change (2) to `approved` with `human_gate: null` |
| `usage` | no `stdout`; a usage line on `stderr`; exit 2. It is replayed for ids ai-dev rejects |

Cases whose last line is not `watch_stopped` exit 0 unless the table says otherwise.

## The fake (`fixtures/fake-ai-dev/ai-dev`), new forms

| argv | Behavior |
|---|---|
| `watch --help` | replays `FAKE_AIDEV_WATCH_HELP_CASE` (a case directory) |
| `watch --format json --feature <id>` (exactly 5 elements) | replays `$FAKE_AIDEV_WATCH_CASES/<id>/stdout` line by line, waiting `FAKE_AIDEV_LINE_DELAY` seconds (default 0) before each line; then, if `FAKE_AIDEV_WATCH_HOLD` is set, keeps running until a signal and on SIGTERM prints one `watch_stopped` `signal` line with the next `seq` and exits 0; otherwise prints the case's `stderr` and exits with its `exit`. Ids `""`, `.`, `..` and ids with `/` replay `$FAKE_AIDEV_WATCH_CASES/usage`. Case directories under `FAKE_AIDEV_WATCH_CASES` are named by feature id; tests stage the named scenario under the id they observe. An id with no case directory gets the usage line, exit 2. An unterminated last line is replayed unterminated. |

`fixtures/fake-ai-dev/ignore-term` (POSIX `sh`, executable) is a separate helper, not an ai-dev form: it
ignores SIGTERM, prints one line and sleeps until killed. Only `StreamingProcessTests` uses it, to check
the SIGKILL grace (the test waits for its line before stopping it); it lives outside `macos/` so gate G5 stays clean.

Every earlier form and rule stays: argv logging to `FAKE_AIDEV_ARGV_LOG`, `FAKE_AIDEV_DELAY`, nothing
written in the working directory, POSIX `sh`.

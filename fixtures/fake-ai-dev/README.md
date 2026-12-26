# Fake ai-dev

`ai-dev` here is a POSIX `sh` script that replays fixture cases, so NEO's integration tests never run
the real ai-dev (research R17). The contracts are spec 001's
[contracts/fixtures-and-fake.md](../../specs/001-notch-prototype/contracts/fixtures-and-fake.md) and, for
the watch forms, spec 002's
[contracts/fixtures-and-fake.md](../../specs/002-watch-manual-path/contracts/fixtures-and-fake.md); the
`workflow next` and `doctor` forms come from spec 004
([research E10](../../specs/004-state-engine/research.md)); and the exact-argument forms come from spec 005
([contracts/adapter-consumption.md](../../specs/005-adapter-fixtures/contracts/adapter-consumption.md)). Changing it means changing that file and every test suite that uses the fake.

| Invocation | Behavior |
|---|---|
| `version --format json` | replays `$FAKE_AIDEV_VERSION_CASE` |
| `workflow state --format json -- <id>` | replays `$FAKE_AIDEV_CASES/<id>/`, or `$FAKE_AIDEV_CASES/feature-unknown/` when there is no such directory; an id that is empty, `.`, `..` or contains `/` never names a case |
| `workflow next --format json -- <id>` | the same lookup in `$FAKE_AIDEV_NEXT_CASES` (spec 004) |
| `doctor --format json` | replays `$FAKE_AIDEV_DOCTOR_CASE` (spec 004) |
| `workflow guide …`, `setup show …`, `agents --format …`, `agent select …`, `agent run …`, `workflow approve …`, `workflow abandon …` | replays the case named by the command's variable (below) when the arguments are exactly those in the case's `argv`; otherwise the usage line, exit 2 (spec 005). `agent run`, `approve` and `abandon` only replay files: nothing is run or decided |
| `watch --help` | replays `$FAKE_AIDEV_WATCH_HELP_CASE` |
| `watch --format json` (exactly these 3 arguments) | replays `$FAKE_AIDEV_PROJECT_WATCH_CASE` like the `--feature` form below (spec 006) |
| `watch --format json --once` (exactly these 4 arguments) | replays `$FAKE_AIDEV_PROJECT_ONCE_CASE` (spec 006) |
| `watch --format json --feature <id>` (exactly these 5 arguments) | replays `$FAKE_AIDEV_WATCH_CASES/<id>/stdout` line by line, `FAKE_AIDEV_LINE_DELAY` seconds before each line (an unterminated last line stays unterminated). Then, with `FAKE_AIDEV_WATCH_HOLD` set, it keeps running until a signal; on SIGTERM it prints one `watch_stopped` `signal` line with the next `seq` and exits 0. Without it, it writes the case's `stderr` and exits with its `exit`. An id that is empty, `.`, `..` or contains `/` replays `$FAKE_AIDEV_WATCH_CASES/usage/`; an id with no case directory gets the usage line, exit 2 |
| anything else | a usage line on standard error, exit 2 |

| Variable | Required | Meaning |
|---|---|---|
| `FAKE_AIDEV_CASES` | yes | directory of `workflow state` cases, usually `fixtures/ai-dev/v0.5.2/workflow-state` |
| `FAKE_AIDEV_NEXT_CASES` | for `workflow next` | directory of `workflow next` cases, usually `fixtures/ai-dev/v0.7.0/workflow-next` |
| `FAKE_AIDEV_DOCTOR_CASE` | for `doctor` | case directory replayed for `doctor`, such as `fixtures/ai-dev/v0.7.0/doctor/codex-integration-only` or [synthetic/doctor/all-pass](synthetic/doctor/all-pass/) |
| `FAKE_AIDEV_GUIDE_CASE` | for `workflow guide` | case directory replayed for it, from `fixtures/ai-dev/v0.7.0/workflow-guide/` or `synthetic/workflow-guide/` |
| `FAKE_AIDEV_SETUP_CASE` | for `setup show` | case directory replayed for it, from `fixtures/ai-dev/v0.7.0/setup-show/` or `synthetic/setup-show/` |
| `FAKE_AIDEV_AGENTS_CASE` | for `agents --format` | case directory replayed for it, from `fixtures/ai-dev/v0.7.0/agents/` or `synthetic/agents/` |
| `FAKE_AIDEV_SELECT_CASE` | for `agent select` | case directory replayed for it, from `fixtures/ai-dev/v0.7.0/agent-select/` or `synthetic/agent-select/` |
| `FAKE_AIDEV_RUN_CASE` | for `agent run` | case directory replayed for it, from `fixtures/ai-dev/v0.7.0/agent-run/` or `synthetic/agent-run/` |
| `FAKE_AIDEV_APPROVE_CASE` | for `workflow approve` | case directory replayed for it, from `fixtures/ai-dev/v0.7.0/workflow-approve/` or `synthetic/workflow-approve/` |
| `FAKE_AIDEV_ABANDON_CASE` | for `workflow abandon` | case directory replayed for it, from `fixtures/ai-dev/v0.7.0/workflow-abandon/`, which has no synthetic cases |
| `FAKE_AIDEV_VERSION_CASE` | yes | case directory replayed for `version` |
| `FAKE_AIDEV_DELAY` | no | seconds to sleep before answering |
| `FAKE_AIDEV_ARGV_LOG` | no | file to which each run appends its arguments, one per line, then an empty line |
| `FAKE_AIDEV_WATCH_HELP_CASE` | for `watch --help` | case directory replayed for `watch --help`, usually `fixtures/ai-dev/v0.5.2/watch/help` |
| `FAKE_AIDEV_WATCH_CASES` | for `watch --format json --feature` | directory of watch cases named by feature id; tests copy a scenario from [synthetic/watch/](synthetic/watch/) or `fixtures/ai-dev/v0.5.2/watch/` under the id they observe |
| `FAKE_AIDEV_PROJECT_WATCH_CASE` | for `watch --format json` | case directory replayed for it: a `project-*` case of `fixtures/ai-dev/v0.7.0/watch/` or [synthetic/watch/](synthetic/watch/) |
| `FAKE_AIDEV_PROJECT_ONCE_CASE` | for `watch --format json --once` | the same, for one read |
| `FAKE_AIDEV_ONCE_DELAY` | no | seconds to sleep before answering `watch --format json --once` only (default 0) |
| `FAKE_AIDEV_GUIDE_DELAY` | no | seconds to sleep before answering `workflow guide` only (default 0) |
| `FAKE_AIDEV_LINE_DELAY` | no | seconds to sleep before each watch line (default 0) |
| `FAKE_AIDEV_WATCH_HOLD` | no | when set, keep running after the last watch line until a signal |

"Replays" means: write the case's `stdout` and `stderr` unchanged, then exit with the code in `exit`.
The fake writes nothing else, and never inside the working directory.

Hand-written cases that a real ai-dev cannot produce on demand live in [synthetic/](synthetic/), and the
watch ones in [synthetic/watch/](synthetic/watch/).

`ignore-term` is a separate test helper, not an ai-dev form. It ignores SIGTERM, prints one line, then
sleeps until killed. `StreamingProcessTests` uses it to check the SIGKILL grace; a test must wait for its
line before stopping it, because SIGTERM before the trap is set ends it. It lives here, outside `macos/`,
so gate G5 stays clean.

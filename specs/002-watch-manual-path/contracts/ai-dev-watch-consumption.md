# Contract: how NEO consumes `ai-dev watch` and probes ai-dev (feature 002)

Extends spec 001's [ai-dev-consumption.md](../../001-notch-prototype/contracts/ai-dev-consumption.md),
whose rules (absolute executable, exact argv, no shell, standard input `/dev/null`, project folder as the
working directory, minimum v0.4.0, exit-code meaning) still apply. Source of the event format:
`~/Developer/ai-dev/specs/015-watch/contracts/watch.md` (`ai-dev.watch/v1`).

## Commands NEO runs

| Purpose | argv after the executable | Runner | Limits |
|---|---|---|---|
| Version (spec 001) | `version --format json` | `ProcessRunner` | 10 s, 1 MiB |
| State (spec 001) | `workflow state --format json -- <feature-id>` | `ProcessRunner` | 10 s, 1 MiB |
| Watch support probe | `watch --help` | `ProcessRunner` | 10 s, 1 MiB; only the exit code is read |
| Live updates | `watch --format json --feature <feature-id>` | `StreamingProcess` | no timeout; 1 MiB per line; 45 s without an event is a stall |

`<feature-id>` is always one argv element of its own, unchanged. ai-dev reads the element after
`--feature` as its value even when it starts with `-` (research, probe). No other ai-dev command exists
in NEO's code; none changes state (G5).

## Probe result

| `watch --help` | Meaning |
|---|---|
| exit 0 | this ai-dev can watch |
| anything else (exit ≠ 0, launch failure, timeout) | it cannot: mode `unsupported`, polling only |

Cached with the version per executable path, size and modification date.

## Line acceptance

A line is accepted only when all hold; otherwise the process is stopped and treated as failed:

1. it ends with `\n` and is at most 1 MiB without it (an unterminated last line at exit is discarded);
2. it parses as a JSON object;
3. `schema_version` is the string `ai-dev.watch/v1`;
4. `seq` is an integer ≥ 1, `type` a string, `data` an object;
5. for the types NEO uses, `data` has the members below with the types below.

Unknown members anywhere are ignored. An unknown `type` is accepted and ignored (its `seq` still counts).

| `type` | Members NEO reads from `data` | Use |
|---|---|---|
| `snapshot` | `features[]` → `feature` (string), `state` (object) | state of the observed feature |
| `workflow_state_changed` | `feature`, `state` | new state when `feature` is the observed id |
| `feature_added` | `feature`, `state` | same |
| `feature_removed` | `feature` | observed id → `feature_unknown` |
| `resync_required` | — | discard; wait for the next `snapshot` |
| `watch_stopped` | `reason` (string), `detail?`, `remedy?` (strings) | end of session, see below |
| `heartbeat`, `artifacts_changed`, `next_step_changed`, `agents_config_changed`, `environment_changed`, others | — | nothing (resets the stall timer) |

`state` is validated with spec 001's `workflow state` rules: `feature_id` equals the observed id exactly;
`outcome` is `state_reported` (with a canonical `state`), `feature_unknown` or `state_invalid`. An invalid
`state` object is an unreadable line. `human_gate`, `from`, `to`, `time` and `project` are not read
(spec Q1; `project` may be a resolved path).

## Sequence rules

- First accepted event: `snapshot` with `seq` 1, or `watch_stopped` with `seq` 1. Anything else first is a
  failure.
- Then `seq` = previous + 1. A `snapshot` with a greater `seq` after a gap is applied as it comes. Any other
  gap, or a repeat, ends the session like an unreadable line: NEO stops the process, reads the state at once
  and restarts after the backoff (code review G9, owner's decision of 2026-12-07; ai-dev does not know NEO
  missed an event, so it may never send another snapshot).
- `resync_required` puts the session in *awaiting snapshot*: the last state stays on screen, events other
  than `snapshot` and `watch_stopped` are ignored, and the next `snapshot` (any greater `seq`) restores it.

## End of a session

| How it ends | Mode | Restart |
|---|---|---|
| `watch_stopped` `signal` after NEO stopped it | — | none (NEO's own stop) |
| `watch_stopped` `signal` NEO did not cause, `internal_error`, an unknown reason, exit without `watch_stopped`, a rejected or over-long line, a stall | `restarting` | after the backoff |
| `watch_stopped` `watch_unavailable` | `unavailable(detail, remedy)` | after the backoff |
| `watch_stopped` `project_gone` | `notRetried(projectGone)` | only after the target or the ai-dev in use changes, a wake, or a poll that returns a valid report |
| exit 2 with no event before it | `notRetried(rejected)` | only after the target or the ai-dev in use changes, or a wake; a poll never lifts it, because `workflow state` can accept an id `watch` rejects (`..`) |

Backoff: 1 s, doubling per consecutive failure, at most 300 s; a session that ran 60 s without failing
resets it. When a session ends, NEO reads `workflow state` once at once; while not live, it polls every
30 s.

## Stopping

NEO stops a process with SIGTERM, then SIGKILL after 2 s. It stops it when the project, the feature or the
ai-dev in use changes and when NEO quits; events read after a stop are discarded. NEO never leaves a
process it started (watch, state read, version read, probe) running after it quits.

# Synthetic watch cases (hand-written)

**These cases are written by hand, not captured from ai-dev.** They cover event sequences a real
`ai-dev watch` cannot produce on demand. Every event copies the members of the real
[`approval-live`](../../../ai-dev/v0.5.2/watch/approval-live/) capture (the snapshot's `setup`,
`environment`, `artifacts` and `next` included). Only the values each case needs were changed; `time` and
`project` are fixed placeholders. Each directory has `argv`, `stdout` (NDJSON), `stderr` and `exit`, as in
[contracts/fixtures-and-fake.md](../../../../specs/002-watch-manual-path/contracts/fixtures-and-fake.md).
Every case observes the feature id `implemented`, except `usage`, `next-step-changed` (`planned`) and
`environment-changed` (`approved`). The spec 004 cases copy the real v0.7.0 captures in
[`fixtures/ai-dev/v0.7.0/`](../../../ai-dev/v0.7.0/) instead, with every check passing (the synthetic
`doctor/all-pass` report) unless the case is about the environment.

The fake replays a case found under `FAKE_AIDEV_WATCH_CASES/<feature id>/`. Tests copy the scenario they
need under the id they observe (`stageWatchCase`).

| Case | Content | Tests |
|---|---|---|
| `seq-gap/` | snapshot (1) `tasked`, change (2) to `implemented`, change (4) to `approved`, snapshot (5) `approved` | a `seq` gap ends the session: NEO restarts and reads the state at once |
| `repeat-seq/` | snapshot (1), change (2), change (2) again, snapshot (3) | a repeated `seq` ends the session, like a gap |
| `resync/` | snapshot (1), `resync_required` (2), change (3), snapshot (4) | the change at 3 is ignored; the snapshot at 4 restores the state |
| `no-snapshot-first/` | `heartbeat` (1) | a first event other than `snapshot` is a protocol failure |
| `other-schema/` | snapshot (1) with `schema_version` `ai-dev.watch/v2` | another schema version is rejected |
| `not-json/` | snapshot (1), then a line of plain text | an unreadable line is rejected |
| `unknown-event-and-members/` | snapshot (1) with extra members, an event of type `future_event` (2), change (3) with extra members | unknown members and types are ignored |
| `feature-removed/` | snapshot (1), `feature_removed` (2) | a removed feature reads as `feature_unknown` |
| `other-feature/` | snapshot (1), change of `planned` (2), `feature_added` of `new-feature` (3) | events for other features change nothing |
| `watch-unavailable/` | `watch_stopped` (1) `watch_unavailable` with the contract's example `detail` and `remedy`; exit 1 | unavailable mode with ai-dev's text verbatim |
| `project-gone/` | snapshot (1), `watch_stopped` (2) `project_gone`; exit 1 | no restart for the same target |
| `internal-error/` | snapshot (1), `watch_stopped` (2) `internal_error`; exit 2 | restart with backoff |
| `approval-without-gate/` | snapshot (1) `implemented`, change (2) to `approved` with `human_gate: null` | an approved state without a recorded gate shows Idle like any other |
| `next-step-changed/` | feature `planned`: snapshot (1) `specified` with next `plan`, change (2) to `planned` with an approval `human_gate`, `artifacts_changed` (3), `next_step_changed` (4) to `tasks`; every check passing | the next step follows the watch (spec 004) |
| `environment-changed/` | feature `approved`, every check passing (1); `environment_changed` (2) with `git-tool` failing; `environment_changed` (3) with it passing again | the environment follows the watch (spec 004) |
| `approval-abandonment/` | feature `implemented`: snapshot (1), change (2) to `abandoned` with `human_gate.decision` `abandonment`, `next_step_changed` (3) | a recorded abandonment never celebrates (spec 004) |
| `next-malformed/` | snapshot (1) whose `next` is `step_recommended` without `current_state` | a malformed `next` rejects the line (spec 004) |
| `usage/` | no `stdout`; the real `usage-dotdot` usage line on `stderr`; exit 2 | replayed for ids ai-dev rejects (`""`, `.`, `..`, ids with `/`) |

Cases whose last line is not `watch_stopped` exit 0.

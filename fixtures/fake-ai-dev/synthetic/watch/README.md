# Synthetic watch cases (hand-written)

**These cases are written by hand, not captured from ai-dev.** They cover event sequences a real
`ai-dev watch` cannot produce on demand. Every event copies the members of the real
[`approval-live`](../../../ai-dev/v0.5.2/watch/approval-live/) capture (the snapshot's `setup`,
`environment`, `artifacts` and `next` included). Only the values each case needs were changed; `time` and
`project` are fixed placeholders. Each directory has `argv`, `stdout` (NDJSON), `stderr` and `exit`, as in
[contracts/fixtures-and-fake.md](../../../../specs/002-watch-manual-path/contracts/fixtures-and-fake.md).
Each case is about the feature `implemented`, except `usage`, `next-step-changed` (`planned`) and
`environment-changed` (`approved`). The spec 004 cases copy the real v0.7.0 captures in
[`fixtures/ai-dev/v0.7.0/`](../../../ai-dev/v0.7.0/) instead, with every check passing (the synthetic
`doctor/all-pass` report) unless the case is about the environment.

NEO watches whole projects since spec 006: the fake replays the case directory named by
`FAKE_AIDEV_PROJECT_WATCH_CASE`. The tests of the process layer alone still copy a scenario under
`FAKE_AIDEV_WATCH_CASES/<feature id>/` (`stageWatchCase`).

| Case | Content | Tests |
|---|---|---|
| `seq-gap/` | snapshot (1) `tasked`, change (2) to `implemented`, change (4) to `approved`, snapshot (5) `approved` | a `seq` gap ends the session: NEO restarts and reads the state at once |
| `repeat-seq/` | snapshot (1), change (2), change (2) again, snapshot (3) | a repeated `seq` ends the session, like a gap |
| `resync/` | snapshot (1), `resync_required` (2), change (3), snapshot (4) | the change at 3 is ignored; the snapshot at 4 restores the state |
| `no-snapshot-first/` | `heartbeat` (1) | a first event other than `snapshot` is a protocol failure |
| `other-schema/` | snapshot (1) with `schema_version` `ai-dev.watch/v2` | another schema version is rejected |
| `not-json/` | snapshot (1), then a line of plain text | an unreadable line is rejected |
| `unknown-event-and-members/` | snapshot (1) with extra members, an event of type `future_event` (2), change (3) with extra members | unknown members and types are ignored |
| `feature-removed/` | snapshot (1), `feature_removed` (2) | the project no longer has the feature |
| `other-feature/` | snapshot (1), change of `planned` (2), `feature_added` of `new-feature` (3) | a change of a feature the project does not have is a protocol failure (spec 006) |
| `watch-unavailable/` | `watch_stopped` (1) `watch_unavailable` with the contract's example `detail` and `remedy`; exit 1 | unavailable mode with ai-dev's text verbatim |
| `project-gone/` | snapshot (1), `watch_stopped` (2) `project_gone`; exit 1 | no restart for the same project |
| `internal-error/` | snapshot (1), `watch_stopped` (2) `internal_error`; exit 2 | restart with backoff |
| `approval-without-gate/` | snapshot (1) `implemented`, change (2) to `approved` with `human_gate: null` | an approved state without a recorded gate shows Idle like any other |
| `next-step-changed/` | feature `planned`: snapshot (1) `specified` with next `plan`, change (2) to `planned` with an approval `human_gate`, `artifacts_changed` (3), `next_step_changed` (4) to `tasks`; every check passing | the next step follows the watch (spec 004) |
| `environment-changed/` | feature `approved`, every check passing (1); `environment_changed` (2) with `git-tool` failing; `environment_changed` (3) with it passing again | the environment follows the watch (spec 004) |
| `approval-abandonment/` | feature `implemented`: snapshot (1), change (2) to `abandoned` with `human_gate.decision` `abandonment`, `next_step_changed` (3) | a recorded abandonment never celebrates (spec 004) |
| `next-malformed/` | snapshot (1) whose `next` is `step_recommended` without `current_state` | a malformed `next` rejects the line (spec 004) |
| `usage/` | no `stdout`; the real `usage-dotdot` usage line on `stderr`; exit 2 | replayed for ids ai-dev rejects (`""`, `.`, `..`, ids with `/`) |

## The whole project (spec 006)

Built from the real v0.7.0 `project-snapshot`, with fixed dates and every check passing unless noted. The fake
replays them for `watch --format json` and `watch --format json --once`.

| Case | Content | Tests |
|---|---|---|
| `project-several/` | 11 features: every state, two `implemented`, one `state_invalid`; the ids `étape` (decomposed é) and `fin`, which Swift orders the other way round | order, priority and naming |
| `project-events/` | snapshot (1), then one of each event: agents (2), environment (3), added (4), state (5), artifacts (6), next step (7), removed (8), heartbeat (9), resync (10), snapshot (11), stopped (12) | the session follows each event |
| `project-unknown-feature-event/` | snapshot (1), `next_step_changed` (2) of a feature that is not in it | a protocol failure |
| `project-malformed-setup/` | `setup` without `roles` | the line is rejected |
| `project-malformed-feature/` | an artifact without `status` in one of three features | the line is rejected |
| `project-repeated-id/` | the same feature twice | the line is rejected |
| `project-hostile-text/` | markup, a link, a line break, a bell, a direction override and format codes in an id, an activity, an agent label, a warning and a failing check; one very long id | shown as plain text |
| `project-once-stopped/` | `watch_stopped` (1) with `detail`; exit 1 | the project cannot be read |

Cases whose last line is not `watch_stopped` exit 0.

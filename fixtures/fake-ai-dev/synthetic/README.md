# Synthetic cases (hand-written)

**These cases are written by hand, not captured from ai-dev.** They cover answers a real ai-dev cannot
produce on demand. Each directory has the same four files as a real case (`argv`, `stdout`, `stderr`,
`exit`; see [contracts/fixtures-and-fake.md](../../../specs/001-notch-prototype/contracts/fixtures-and-fake.md)).

| Case | Content |
|---|---|
| `version-too-old/` | the real `version` output of `fixtures/ai-dev/v0.5.2/version/` with `"version":"v0.3.0"` |
| `version-devel/` | the same with `"version":"(devel)"` |
| `not-json/` | plain text on standard output, exit 0 |
| `state-exit-mismatch/` | a `state_reported` report for feature id `state-exit-mismatch`, with exit 1 |

## `doctor/` and `workflow-next/` (spec 004)

Built from the real v0.7.0 captures in [`fixtures/ai-dev/v0.7.0/`](../../ai-dev/v0.7.0/); only the
values each case needs were changed.

| Case | Content |
|---|---|
| `doctor/all-pass/` | the real `doctor/codex-integration-only` report with every check `pass` and empty texts, `overall: ready`, exit 0 (a real one needs every tool and both integrations installed) |
| `doctor/both-integrations-fail/` | the real `codex-integration-only` report with `claude-integration` also failing (its text from the real `not-a-repository`), exit 1 |
| `doctor/inconsistent/` | the real `codex-integration-only` report with `overall: ready` although a check fails, exit 0 |
| `doctor/unknown-check-fails/` | `all-pass` plus a failing check with id `future-check`, `overall: not_ready`, exit 1 |
| `workflow-next/unknown-outcome/` | `{"feature_id":"unknown-outcome","outcome":"future_outcome"}`, exit 0 |
| `workflow-next/extra-key/` | the real `planned` report for id `extra-key`, plus `missing_artifacts`, a key the contract marks absent for `step_recommended`; exit 0 |

## Spec 005: the rest of the adapter

`workflow-guide/`, `setup-show/` and `agents/` are real v0.7.0 captures with one change each. `agent-select/`,
`agent-run/` and `workflow-approve/` are written from ai-dev's contracts. *Rule* names the line of NEO's
[contracts/adapter-consumption.md](../../../specs/005-adapter-fixtures/contracts/adapter-consumption.md) that the case checks, and *Result* what NEO's decoder gives.

| Case | Content | Rule | Result |
|---|---|---|---|
| `workflow-guide/unknown-schema-version/` | the real `planned` report with `ai-dev.workflow-guide/v2`, exit 0 | common rule 4 | unreadable |
| `workflow-guide/unknown-outcome/` | the same with `"outcome":"future_outcome"`, exit 0 | common rule 2 | unreadable |
| `workflow-guide/outcome-exit-mismatch/` | the same `step_recommended` report with exit 1 | common rule 2 | unreadable |
| `workflow-guide/missing-statement/` | the same without `statement`, exit 0 | guide: `statement` always required | unreadable |
| `workflow-guide/extra-member/` | the same plus an unknown member `future`, exit 0 | unknown members are ignored | report |
| `workflow-guide/hostile-text/` | the same for id `hostile-text`, with markup, control characters and line breaks in the activity, a label, a command and the statement, exit 0 (spec 006) | texts are kept verbatim | report |
| `setup-show/unknown-schema-version/` | the real `not-configured` report with `ai-dev.setup/v2`, exit 0 | common rule 4 | unreadable |
| `setup-show/wrong-command/` | the same with `"command":"apply"`, exit 0 | setup: `command` is `show` | unreadable |
| `setup-show/source-on-invalid/` | the real `configuration-invalid` report plus `source`, exit 1 | setup table | unreadable |
| `agents/unknown-availability/` | the real listing with `"availability":"unknown"` for the first agent, exit 0 | agents: `availability` | unreadable |
| `agent-select/selection-inconsistent/` | `selection_inconsistent` with `mapped_agent_id`, exit 1; a normal ai-dev build never gives it | agent select table | report |
| `agent-select/selected-with-mapped-id/` | `role_selected` with both agent ids, exit 0 | agent select table | unreadable |
| `agent-select/missing-source/` | `role_selected` without `source`, exit 0 | agent select: `source` always required | unreadable |
| `agent-run/agent-succeeded/` | `agent_succeeded` with an empty `explanation`, exit 0; no agent ran | agent run table | report |
| `agent-run/agent-failed/` | `agent_failed`, exit 1; no agent ran | agent run table | report |
| `agent-run/outcome-exit-mismatch/` | `agent_succeeded` with exit 1 | common rule 2 | unreadable |
| `agent-run/missing-explanation/` | `agent_failed` without `explanation`, exit 1 | agent run table | unreadable |
| `workflow-approve/state-conflict/` | `state_conflict`, exit 1 | approve/abandon table | report |
| `workflow-approve/persistence-failed/` | `persistence_failed`, exit 1, with ai-dev's warning on standard error | approve/abandon table | report |
| `workflow-approve/committed-then-exit-2/` | a complete `transition_applied` report, then a report failure: exit 2 | common rule 1 | outcome unknown: read the state again |
| `workflow-approve/unknown-outcome/` | `"outcome":"future_outcome"`, exit 1 | common rule 2 | unreadable |
| `workflow-approve/reason-without-request/` | `transition_applied` with a `reason` nobody gave, exit 0 | approve/abandon table | unreadable |
| `workflow-approve/extra-member/` | `transition_applied` plus an unknown member `future`, exit 0 | unknown members are ignored | report |

These approvals are test data by the reserved approver `fixtures@example.invalid`; nobody approved anything.

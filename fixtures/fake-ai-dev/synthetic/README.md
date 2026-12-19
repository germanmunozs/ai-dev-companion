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

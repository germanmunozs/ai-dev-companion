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

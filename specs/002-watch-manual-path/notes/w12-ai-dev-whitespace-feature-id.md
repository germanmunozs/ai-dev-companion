# W12: `ai-dev watch --feature ' '` reports `internal_error` instead of a usage error

A possible ai-dev bug found while implementing NEO's spec 002 (research.md W12). The owner decided on
2026-12-07 not to report it yet and to keep this note to work on later ("no lo reportes, pero generame un
archivo .md para trabajarlo despues").

## Summary

When the feature id passed to `watch --feature` is structurally invalid (for example a single space),
`ai-dev watch` starts, emits one `watch_stopped` event with reason `internal_error`, and exits 2. The
`watch` contract says a structurally invalid `--feature` is a usage error, which in ai-dev means exit 2,
no event and a usage message. `ai-dev workflow state` already treats the same id as a usage error.

## Versions

- ai-dev v0.5.2 (found 2026-12-06, during the probe for NEO's spec 002).
- ai-dev v0.6.0, commit `67e92c3bda90f02affc2556bab05f12a1ae9cca0` (still present on 2026-12-07).

## Reproduction

In any ai-dev project folder:

```bash
ai-dev watch --format json --once --feature ' '; echo "exit $?"
```

```bash
ai-dev workflow state --format json -- ' '; echo "exit $?"
```

## Observed (v0.6.0)

`watch`: standard output has one line, standard error is empty, exit code 2:

```json
{"schema_version":"ai-dev.watch/v1","seq":1,"type":"watch_stopped","time":"2026-12-07T17:43:05.811Z","project":"<project path>","data":{"reason":"internal_error","detail":"workflow state report cannot be rendered for feature \" \": invalid workflow state report: {FeatureID:  State: Terminal:false Outcome:feature_unknown}"}}
```

`workflow state`: standard output is empty, exit code 2, and standard error is:

```text
Usage: ai-dev workflow state [--format text|json] <feature-id>
```

## Expected

From `specs/015-watch/contracts/watch.md` in the ai-dev repository, row `--feature` of the options table:
the identifier is validated with 004's rule (`workflow.FeatureDir`), and a structurally invalid one is a
usage error. So `watch --feature ' '` should behave like `workflow state -- ' '`:

- exit code 2;
- no event on standard output (in particular, no `snapshot` and no `watch_stopped`);
- the usage message on standard error.

## Likely cause (to confirm in ai-dev)

The `detail` suggests `--feature` is not validated before the watcher starts: the id reaches the
state-report renderer, which rejects a report whose `FeatureID` is blank, and the failure surfaces as
`internal_error`. Validating every `--feature` value with `workflow.FeatureDir` while parsing arguments,
before any event is written, would match the contract.

## Suggested checks for the fix

- `watch --feature ' '`, `--feature ''`, and an id with a path separator such as `--feature a/b`, each with
  and without `--once` and in both `--format text` and `--format json`: exit 2, empty standard output, the
  usage message on standard error.
- A valid but unknown id (`--feature no-such-feature`) keeps today's behavior: a `snapshot` whose state for
  that id is `feature_unknown`.
- `watch_stopped` with `internal_error` stays reserved for real internal failures.

## Impact on NEO

None that needs a change in NEO. NEO treats `internal_error` as a failure of the live process and restarts
it with exponential backoff (1 s up to 300 s). Meanwhile its 30-second `workflow state` read shows the
right *Unknown* reason for the id. With the fix, NEO would see exit 2 with no event, mark live updates as
"stopped for this feature", and not retry them. That is the intended path for ids ai-dev rejects (spec 002
FR-010). Seen on hardware in M12 (`specs/002-watch-manual-path/evidence.md`).

## References

- NEO: `specs/002-watch-manual-path/research.md` (probe table and W12), `evidence.md` (M12, *Deviations*).
- ai-dev: `specs/015-watch/contracts/watch.md` (options table, `--feature`); spec 001 fixture
  `fixtures/ai-dev/v0.5.2/workflow-state/usage-whitespace-id/` in this repository for the `workflow state`
  side.

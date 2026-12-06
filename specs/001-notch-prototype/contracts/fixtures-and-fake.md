# Contract: shared ai-dev fixtures and the fake ai-dev

Shared by the Swift tests now and the Python tests later (ANP-17). Changing this layout is a contract
change: update this file and both test suites together.

## Real fixtures: `fixtures/ai-dev/<version>/`

Captured from a real ai-dev by `scripts/capture-fixtures.sh` (research R16). Never edited by hand.

```text
fixtures/ai-dev/v0.5.2/
├── README.md, README.es.md   provenance (English, Spanish): ai-dev version, commit, platform, capture date, command used
├── version/                  one case directory
└── workflow-state/
    ├── draft/  specified/  planned/  tasked/  implemented/  approved/  abandoned/
    ├── feature-unknown/
    ├── state-invalid/
    ├── usage-whitespace-id/  a whitespace-only feature id: usage failure, exit 2
    └── option-like-id/       the id `--help` after `--`: read as an id, `feature_unknown`, exit 1
```

Each case directory holds exactly:

| File | Content |
|---|---|
| `argv` | the arguments after the executable, one per line, as captured |
| `stdout` | standard output, byte for byte |
| `stderr` | standard error, byte for byte |
| `exit` | the exit code as decimal text and a newline |

For `workflow-state/<case>/`, the case name is also the feature id used during capture, so the fake can
find a case from the feature id alone.

## Synthetic fixtures: `fixtures/fake-ai-dev/synthetic/`

Cases a real ai-dev cannot produce on demand, written by hand and labeled as such in a `README.md` and its Spanish copy `README.es.md`:
`version-too-old/` (a valid `ai-dev.version/v1` report with `v0.3.0`), `version-devel/` (`(devel)`),
`not-json/` (plain text on standard output, exit 0), `state-exit-mismatch/` (`state_reported` with exit 1).
Same four files per case.

## Fake executable: `fixtures/fake-ai-dev/ai-dev`

A POSIX `sh` script, executable, with no dependency beyond the base system.

| Invocation | Behavior |
|---|---|
| `version --format json` | replays the case directory `$FAKE_AIDEV_VERSION_CASE` |
| `workflow state --format json -- <id>` | replays `$FAKE_AIDEV_CASES/<id>/` if it exists, otherwise `$FAKE_AIDEV_CASES/feature-unknown/`. An `<id>` that is empty, `.`, `..` or contains `/` has no case directory (no path traversal). The `feature-unknown` replay keeps its captured `feature_id`, so a client that checks the id (NEO does) sees a mismatch for any other requested id. |
| anything else | prints a usage line on standard error, exit 2 |

| Variable | Required | Meaning |
|---|---|---|
| `FAKE_AIDEV_CASES` | yes | directory holding the `workflow state` cases (usually `fixtures/ai-dev/v0.5.2/workflow-state`) |
| `FAKE_AIDEV_VERSION_CASE` | yes | case directory replayed for `version` |
| `FAKE_AIDEV_DELAY` | no | seconds to sleep before answering (timeout tests) |
| `FAKE_AIDEV_ARGV_LOG` | no | file to which each run appends its arguments, one per line, followed by an empty line |

"Replays" means: write `stdout` to standard output and `stderr` to standard error unchanged, then exit
with the code in `exit`. The fake writes nothing else, and never inside the working directory.

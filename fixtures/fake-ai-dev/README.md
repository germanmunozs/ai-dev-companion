# Fake ai-dev

`ai-dev` here is a POSIX `sh` script that replays fixture cases, so NEO's integration tests never run
the real ai-dev (research R17). The contract is
[contracts/fixtures-and-fake.md](../../specs/001-notch-prototype/contracts/fixtures-and-fake.md);
changing it means changing that file and every test suite that uses the fake.

| Invocation | Behavior |
|---|---|
| `version --format json` | replays `$FAKE_AIDEV_VERSION_CASE` |
| `workflow state --format json -- <id>` | replays `$FAKE_AIDEV_CASES/<id>/`, or `$FAKE_AIDEV_CASES/feature-unknown/` when there is no such directory; an id that is empty, `.`, `..` or contains `/` never names a case |
| anything else | a usage line on standard error, exit 2 |

| Variable | Required | Meaning |
|---|---|---|
| `FAKE_AIDEV_CASES` | yes | directory of `workflow state` cases, usually `fixtures/ai-dev/v0.5.2/workflow-state` |
| `FAKE_AIDEV_VERSION_CASE` | yes | case directory replayed for `version` |
| `FAKE_AIDEV_DELAY` | no | seconds to sleep before answering |
| `FAKE_AIDEV_ARGV_LOG` | no | file to which each run appends its arguments, one per line, then an empty line |

"Replays" means: write the case's `stdout` and `stderr` unchanged, then exit with the code in `exit`.
The fake writes nothing else, and never inside the working directory.

Hand-written cases that a real ai-dev cannot produce on demand live in [synthetic/](synthetic/).

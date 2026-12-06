# Contract: how NEO consumes ai-dev (feature 001)

NEO's side of the integration with the ai-dev CLI. ai-dev's own contracts are authoritative for every
field, outcome and exit code quoted here:
`~/Developer/ai-dev/docs/commands.md` (uniform exit codes),
`~/Developer/ai-dev/specs/004-workflow-state/contracts/workflow-state.md` and
`~/Developer/ai-dev/internal/report/version.go` (`ai-dev.version/v1`).

## Commands NEO runs

Only these two, both read-only (FR-017). NEO runs no other ai-dev command in this feature.

| Purpose | Executable | argv (exact) | Working directory | Timeout |
|---|---|---|---|---|
| Version check | absolute path from the locator | `version`, `--format`, `json` | the chosen project folder | 10 s |
| Feature state | same | `workflow`, `state`, `--format`, `json`, `--`, `<feature-id>` | the chosen project folder | 10 s |

- Started with `Foundation.Process`: never a shell, never a command line built from strings. The feature
  id is the last element, unchanged (no trimming, quoting or escaping), right after `--`, so an id that
  starts with `-` is never read as an option (FR-011; amended 2026-12-06).
- Standard input is `/dev/null`; the environment is NEO's own, unchanged.
- Standard output and standard error are each capped at 1 MiB; exceeding a cap ends the run as
  `outputTooLarge`.
- After the timeout: SIGTERM, then SIGKILL after 1 s; the run ends as `timedOut` (FR-016).
- A child ended by a signal NEO did not send counts as exit code `128 + signal number`, which falls
  under "any other combination" below. After the child exits, NEO stops reading its output within 1 s,
  even if a grandchild keeps a pipe open.
- At most one ai-dev process runs at a time (FR-015).

## Locating the executable

First regular, executable file named `ai-dev` (a symbolic link to one counts) found in: each directory
of NEO's own process `PATH` in order, skipping empty and relative entries, then `~/.local/bin`,
`/opt/homebrew/bin`, `/usr/local/bin` (FR-012). Directories that only the user's shell adds are not
searched (that would need a shell). Search again on the next refresh after "not found" or a launch
failure.

## Accepting a version

Accepted only if all hold, otherwise `aiDevVersionUnreadable` (also when the version run fails to start
or times out; a failure to start also triggers a new search):

- exit code `0`;
- standard output is one JSON object with `schema_version` = `ai-dev.version/v1`;
- `version` parses as `vMAJOR.MINOR.PATCH[-pre][+build]`.

Then `version` ≥ `v0.4.0` by Semantic Versioning precedence, otherwise `aiDevTooOld(found)`. The
result is cached per executable path, size and modification date.

## Interpreting `workflow state`

| Exit code | `outcome` | Other checks | NEO status |
|---|---|---|---|
| 0 | `state_reported` | `feature_id` = requested; `state` = `implemented` | *Waiting for review* |
| 0 | `state_reported` | `feature_id` = requested; `state` ∈ {`draft`, `specified`, `planned`, `tasked`, `approved`, `abandoned`} | *Idle* (state shown verbatim) |
| 1 | `feature_unknown` | `feature_id` = requested | *Unknown* · `featureUnknown(id)` |
| 1 | `state_invalid` | `feature_id` = requested | *Unknown* · `stateInvalid(id)` |
| 2 | — | — | *Unknown* · `aiDevFailed(2)` |
| any other combination, or undecodable / non-object output | | | *Unknown* · `unreadableOutput` |
| process did not start | | | *Unknown* · `aiDevFailed(-1)`, then locate again |
| no answer in 10 s | | | *Unknown* · `timedOut` |

Unknown JSON members are ignored. `terminal` is not used in this feature.

## What NEO never does

- Read, list, watch or write `specs/*/workflow-state.json`, `.ai-dev/*` or any other file inside the
  project. The only project-related file-system call is checking that the chosen folder exists and is a
  directory.
- Run `agent run`, `workflow approve`, `workflow abandon`, `setup apply`, `init`, `new`, `advise` or any
  other command not listed above.
- Translate or rewrite values returned by ai-dev; feature ids and state names are shown verbatim after
  plain-text sanitization ([ui-surface.md](ui-surface.md)).

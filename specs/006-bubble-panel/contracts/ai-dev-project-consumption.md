# Contract: The ai-dev Commands NEO Runs

NEO runs exactly these argument lists, by absolute path, in the project's folder, without a shell. The
environment is NEO's own, with `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin` added to the end of
`PATH` when missing (FR-026).

| Use | Arguments | When |
|---|---|---|
| Version | `version --format json` | as in spec 001 |
| Live probe | `watch --help` | as in spec 002 |
| Live updates | `watch --format json` | one process while a project is chosen |
| One read | `watch --format json --once` | at launch, after a wake, after a change of project, feature or ai-dev, on "Refresh Now", and every 30 s without live updates |
| Guide | `workflow guide --format json -- <id>` | only while the Now tab is shown, "Refresh Now" included (research P5) |

The app no longer runs `workflow state`, `workflow next` or `doctor`. Their decoders stay: `watch` embeds the
same objects.

## Accepting a `snapshot`

- Spec 002's line rules apply. A missing or malformed `features`, `setup` or `environment`, or a member of a
  feature that breaks its own contract, rejects the whole line.
- `setup` follows spec 005's rules for `setup show`, except the exit code, which `watch` does not give.
- `artifacts`: an array of objects with string `name` and `status`. Other members are ignored.
- Unknown members and event types are ignored.

## Accepting a `--once` read

| Exit | Output | Result |
|---|---|---|
| 0 | exactly one line, a `snapshot` with `seq` 1 | the project |
| 1 | exactly one line, `watch_stopped` | `projectUnreadable`, with `detail` verbatim |
| 2 | anything | `aiDevFailed(2)` |
| any | anything else | `unreadableOutput` |
| — | no answer in 10 s | `timedOut` |

A `projectFailed` or `projectUnreadable` read after a change of feature, while live, restarts `watch`: nothing else
would read again until the next event. Any other failed read follows spec 002.

## The guide

Spec 005's `adapter-consumption.md` applies. A failed guide is shown in the Now tab and never changes NEO's
face.

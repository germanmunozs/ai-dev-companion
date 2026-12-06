# Real ai-dev fixtures: v0.5.2

Captured from a real ai-dev by `scripts/capture-fixtures.sh` (research R16,
[contracts/fixtures-and-fake.md](../../../specs/001-notch-prototype/contracts/fixtures-and-fake.md)).
Never edit these files by hand; capture them again instead.

| Item | Value |
|---|---|
| ai-dev version | v0.5.2 |
| ai-dev commit | 6b0c92a684d10340c239f116e38481f29546393f |
| Platform | darwin/arm64 |
| Capture date (UTC) | 2026-12-06 |
| Command | `scripts/capture-fixtures.sh /Users/german/.local/bin/ai-dev` |

Each case directory holds `argv` (arguments after the executable, one per line), `stdout` and
`stderr` (byte for byte) and `exit` (exit code, decimal, newline). The commands ran in a throw-away
project with one feature per workflow state, advanced with `workflow approve` and `workflow abandon`
by the fixture approver `fixtures@example.invalid`; `state-invalid` has a malformed record written by the script.
The project was deleted after the capture.

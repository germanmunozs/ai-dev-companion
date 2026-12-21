# Quickstart: Validating Spec 005

This feature has no visible behavior, so there are no hardware checks. Validation is automated, plus a
capture check against the real ai-dev. Commands run from the repository root.

## Automated

```bash
swift test --package-path macos/NEOKit
```

```bash
scripts/ci-gates.sh
```

Expected:
- the new decoder suites pass for every case in [contracts/adapter-consumption.md](contracts/adapter-consumption.md),
  real and synthetic (SC-001, SC-002);
- the fake ai-dev replay tests pass (SC-006);
- every existing test passes unchanged, and G1–G8 pass (SC-005).

## C1 — Capture reproduces the fixtures (SC-003, SC-004)

Requires ai-dev v0.7.0 at `~/.local/bin/ai-dev`. Use a shell whose `PATH` finds the same agents as
the committed `agents/listing`, `~/.opencode/bin` included; otherwise their availability differs.
The script captures into
`fixtures/ai-dev/<version>/` and deletes its throw-away project.

```bash
scripts/capture-fixtures.sh "$HOME/.local/bin/ai-dev"
```

```bash
git status --short fixtures/ai-dev/v0.7.0
```

```bash
git diff --stat fixtures/ai-dev/v0.7.0
```

Expected:
- The capture ends with no error, and its privacy check passes (research F10).
- The only differences are the ones the README lists as varying: watch times, artifact dates, the
  capture date and the `approval-live` timing.
- No new case differs.

Then search the fixtures for personal data:

```bash
grep -rnE "$HOME|$(id -un)" fixtures/ || echo "clean"
```

Expected: `clean`.

## C2 — No change in the app (SC-005)

- The app is built from this branch and from `v0.2.0`.
- Both are run with the fake ai-dev, with `FAKE_AIDEV_ARGV_LOG` set, observing the same feature for
  60 s.
- Expected: the two argv logs list the same commands. This is also covered by the unchanged
  `AIDevClientTests` argv assertions.
- Recorded in `evidence.md`.

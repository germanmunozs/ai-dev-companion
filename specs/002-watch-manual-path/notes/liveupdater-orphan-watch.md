# `LiveUpdater` could leave an untracked `ai-dev watch` child running

A race in NEO's spec 002 code (`LiveUpdater` with `StreamingProcess`), fixed on branch
`bugfix/002-liveupdater-orphan-watch`.

## Decision

On 2026-12-18 the owner decided the fix needs no new spec, only a bugfix branch and this note:
"Basta una rama bugfix con nota en la spec 002" (declared, unauthenticated assertion, relayed by the
session that diagnosed the failure).

## Trigger

CI run 50296866333, on PR #10 (a docs-only change; this code was last changed in spec 002), failed
`LiveUpdaterTests` "overlapping target changes and retries leave exactly one live process (G9 finding 1)"
at `LiveUpdaterTests.swift:642`: two `ai-dev watch` children were running instead of one. Locally the test
passed 15 of 15 times; it shows up on the slower CI runner.

## Cause

`LiveUpdater.start(...)` stored the new `StreamingProcess` in `self.process` at once, but the child was
launched later, inside the `reader` Task (`await process.start(...)`). If another `setTarget`, `retryNow`,
`aiDevChanged` or `stop` ran `stopProcess()` before that Task reached `start`:

1. `StreamingProcess.stop()` did nothing, because no child was running yet (`guard let process,
   process.isRunning`).
2. `stopProcess()` set `reader = nil` without cancelling it.
3. The reader Task then called `start` and launched a child that nothing held. The generation check dropped
   its events, so it was never restarted or stopped and ran until NEO quit. On quit, the
   `ChildProcessRegistry` still terminated it.

G9 finding 1 (`evidence.md`) fixed the same kind of race one step earlier, in `restart()`. This one sits
between `start` and the reader Task.

## Fix

- `StreamingProcess.stop()` sets `stopRequested`, even when no child has started. `start()` returns nil
  once it is set, so a stopped `StreamingProcess` never launches a child. `LiveUpdater`, its only user,
  creates a new instance for every run, so no caller restarts a stopped instance.
- `LiveUpdater.stopProcess()` cancels `reader` before dropping it.
- A start refused this way reaches `ended(.failure(...))` with an old generation, which ignores it.

## Tests

New, in `macos/NEOKit/Tests/AIDevClientTests/StreamingProcessTests.swift`:

- "stop() before start() makes start return nil and spawn no child (G9 finding 1 race)": reproduces the
  race without depending on timing. It failed before the fix: `start` returned a stream, a pid and a
  registered child.
- "a process that was stopped never starts again": after a child ran and was stopped, a second `start` is
  refused and the child's pid is unchanged.

Kept: the G9 test in `LiveUpdaterTests`.

## Verification (2026-12-18, local)

- `swift format lint --strict --recursive macos/`: clean.
- `swift test --package-path macos/NEOKit`: 5 full runs in a row passed (89 + 83 tests).
- `LiveUpdaterTests` 10 times with 8 CPU-bound `yes` processes running alongside, to imitate a slower
  runner: 0 failures.
- `scripts/ci-gates.sh`: `=== All gates passed ===`.

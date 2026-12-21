# NEO could show the previous target's state after a target change

A race in the app's `StatusRefresher` (spec 002, research W6), fixed on branch
`bugfix/002-late-observation`.

## Decision

On 2026-12-21 the owner approved reproducing it ("Sí, reprodúcelo") and then this fix ("Sí, aplícala"): a
bugfix branch and this note, without a new spec (declared, unauthenticated assertions).

## Trigger

Found by reading the code while fixing the flaky test `LiveUpdaterTests/newTarget` (PR #17). That test
failed in CI because an update published before a target change was received after it. The app receives the
same stream. It has not been seen in the running app.

## Cause

`updateTarget` changes the target at once, but results of the previous one can still arrive:

1. **Live:** an observation the old watch process published before `setTarget` reached the updater was
   evaluated without checking whose it was. It also counted as a live observation, so the new target's
   first poll was discarded as older.
2. **Poll:** a poll of the previous target that was running when the target changed was published when it
   ended.

NEO then showed the previous target's state until the next result of the new one. Recorded approvals were
not affected: they already carried their target (spec 004).

## Fix

- `LiveUpdate.observation` carries the target its watch process was started for. The feature id alone is not
  enough: two projects can have the same one.
- `StatusRefresher` ignores a live observation or a poll whose target is not the current one. An ignored
  observation does not count, so it discards no poll. `updateTarget` already requests the new target's poll.

## Tests

- `StatusRefresherTests/lateLiveObservation` and `latePoll`: another feature, and the same feature id in
  another project. The other-feature cases failed before the fix.
- `StatusRefresherTests/readsTargetAtStart` expected the poll of the previous project to be published; it
  now expects only the current one's.
- `LiveUpdaterTests/newTarget` also checks the target of the observations.

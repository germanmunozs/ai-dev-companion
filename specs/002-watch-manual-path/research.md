# Research: Live Updates with `ai-dev watch` and a Manual ai-dev Path (macOS)

Phase 0 decisions for [plan.md](plan.md). Spec 001's decisions (`specs/001-notch-prototype/research.md`,
R1–R20) still hold unless a decision here replaces one. Numbering continues the spec's own series:
W1–W14.

## Probe of the real ai-dev v0.5.2 (2026-12-06)

Run by Claude Code on the development Mac with `~/.local/bin/ai-dev` (v0.5.2) in a throw-away project
built by `scripts/capture-fixtures.sh --keep-project` in the session scratchpad. Nothing ran in a real
project. Results that shape the decisions below:

| Command (in the throw-away project) | Result |
|---|---|
| `ai-dev watch --help` | exit 0; the help text goes to standard output (corrected on 2026-12-07 by the T005 capture; the probe note said standard error) |
| `watch --format json --once --feature implemented` | one `snapshot` line (about 4 KB with `setup` and `environment`), exit 0 |
| `watch --format json --once --feature --help` | `snapshot` with `--help` as `feature_unknown`: Go's `flag` takes the next argument as the value, even when it starts with `-` |
| `watch --format json --once --feature no-such` | `snapshot` with `no-such` as `feature_unknown` |
| `watch --format json --once --feature ..` | usage line on standard error, no event, exit 2 |
| `watch --format json --once --feature ' '` | **one `watch_stopped` with `internal_error`** ("workflow state report cannot be rendered…"), exit 2 — the contract describes a structurally invalid id as a usage error with no event; see W12 |
| live run, `--feature=implemented`, then `workflow approve … implemented approved`, then SIGTERM | `snapshot` (seq 1) → `workflow_state_changed` implemented→approved with a non-null `human_gate` (`decision: approval`) (seq 2) → `next_step_changed` (seq 3) → `heartbeat` (seq 4) → `watch_stopped` `signal` (seq 5) |
| `project` member | the path as ai-dev resolves it (`/private/tmp/…` for a `/tmp/…`-style folder), not the string NEO passed |

## W1 — One live process per target, feature-limited

- **Decision**: `ai-dev watch --format json --feature <id>` with `<id>` as its own argv element, run in the
  project folder through a new streaming runner (W3). Default `--debounce`, `--heartbeat` and
  `--environment-interval`. One process at a time; a new target stops the old process first.
- **Rationale**: `--feature` limits feature events to the one NEO shows (spec FR-001), so a busy project
  does not wake NEO. The probe shows `--feature` reads a value starting with `-` as the id, so the id stays
  a separate argv element as CLAUDE.md rule 2 requires, with no `--feature=<id>` concatenation.
- **Alternatives**: watching all features and filtering in NEO (more events, more wake-ups for nothing);
  `--feature=<id>` (works, but builds an argument from project text).

## W2 — Decoding events in NEOCore

- **Decision**: a pure decoder in `NEOCore` (`WatchEvent.decode(line:)`) accepts one line as a JSON object
  with `schema_version == "ai-dev.watch/v1"`, an integer `seq ≥ 1`, a string `type` and an object `data`.
  Typed payloads only for what NEO uses: `snapshot` (the observed feature's `state` object),
  `workflow_state_changed` (`feature`, `state`), `feature_added` (`feature`, `state`), `feature_removed`
  (`feature`), `resync_required`, `watch_stopped` (`reason`, `detail?`, `remedy?`), `heartbeat`. Any other
  `type` decodes as `.other` and is ignored. `time` and `project` are not checked (the probe shows `project`
  is ai-dev's resolved path, which may differ from the stored one by a symlink).
- The `state` object is validated with spec 001's `WorkflowStateReport` rules, with the exit code implied
  by the outcome (`state_reported` ↔ 0, `feature_unknown`/`state_invalid` ↔ 1) and the requested id, so
  the face mapping is spec 001's FR-014 exactly (spec FR-003). `human_gate`, `from`, `to`, `artifacts` and
  `next` are not decoded: no behavior of this feature uses them (spec Q1).
- **Rationale**: constitution VII (pure, fixture-tested core), CLAUDE.md rule 5 (ignore unknown members and
  types), "never guess a field": only contract members are read.
- **Alternatives**: decoding every member into full models (YAGNI; ANP-21/22 add them when used).

## W3 — A streaming process runner

- **Decision**: a new actor `StreamingProcess` in `AIDevClient`, next to `ProcessRunner`: same launch rules
  (absolute executable URL, exact argv, working directory, standard input `/dev/null`, environment passed
  through), standard output read incrementally and split on `\n`, delivered as
  `AsyncStream<StreamEvent>` (`.line(Data)`, `.lineTooLong`, `.exited(Int32)`). Lines over 1 MiB (spec 001's
  cap) end the stream as `.lineTooLong` and stop the process; partial lines are never delivered, and an unterminated last line at exit is discarded. Standard
  error is kept, capped at 4 KiB, for the log only. `stop()` sends SIGTERM, then SIGKILL after 2 s.
- **Rationale**: `ProcessRunner` collects output until exit with a 10 s timeout, which cannot serve a
  process that runs for hours. Sharing the launch code keeps one place for the no-shell rule (G5).
- **Alternatives**: extending `ProcessRunner` with a streaming mode (mixes two lifetimes in one actor and
  touches tested code of spec 001).

## W4 — The live session state machine (pure)

- **Decision**: `LiveSession` in `NEOCore`, a value type fed with decoded events and returning what to do:
  - before any snapshot: only `snapshot` with `seq == 1` is accepted; `watch_stopped` with `seq == 1` is
    accepted (contract: the only event when watching cannot start); anything else is a protocol failure;
  - after: each event must have `seq == last + 1`. A `snapshot` with a greater `seq` after a gap is applied
    at once; any other gap, or a repeat, ends the session as a protocol failure, so the supervisor restarts
    and the app reads the state at once (code review G9, owner's decision of 2026-12-07: ai-dev does not
    know NEO missed an event and may never send another snapshot). `resync_required` sets *awaiting
    snapshot* and keeps the last state (spec FR-004); the next `snapshot` is accepted at any `seq` greater
    than the last;
  - `snapshot` → the observed feature's state (absent from the list → treated as `feature_unknown`, which
    the contract never sends with `--feature`, but fails closed);
  - `workflow_state_changed` / `feature_added` for the observed id → its state;
  - `feature_removed` for the observed id → `feature_unknown`;
  - events for another id, `heartbeat`, `.other` → nothing;
  - `watch_stopped` → the session ends with its reason.
- **Rationale**: the seq/resync logic is the part most likely to be wrong; a pure machine is tested against
  real and synthetic event sequences without processes.

## W5 — Supervisor: backoff, stall, retry rules

- **Decision**: an actor `LiveUpdater` in `AIDevClient` owns at most one `StreamingProcess` and one
  `LiveSession`, and publishes `AsyncStream<LiveUpdate>` (`.observation`, `.mode`, `.inUse`). Rules from spec FR-008–FR-011:
  - failure (exit, rejected line, line too long, `internal_error`, 45 s with no event) → mode `restarting`,
    restart after the backoff delay: 1 s, doubled per consecutive failure, capped at 300 s; a process that
    ran 60 s without failing resets it to 1 s;
  - `watch_unavailable` → mode `unavailable(detail, remedy)`, retried with the same backoff;
  - `project_gone`, or exit 2 with no event (usage error) → mode `notRetried`, no restart until the target,
    the ai-dev in use or a wake changes it; after `project_gone` only, also a poll that returns a valid
    report (`retryNow()`, W6);
  - `prepareLive` returning `unsupported` → mode `unsupported`, `notReady` → mode `off`; neither starts a
    process;
  - every process gets a generation number; events of an older generation are dropped (FR-011).
- The 45 s stall timer is three default heartbeats (spec Assumptions). Delays are injected so tests run in
  milliseconds.
- `Backoff` is a pure value type in `NEOCore` (next delay, reset rule), tested on its own.

## W6 — Live and polling together in the app

- **Decision**: `StatusRefresher` (app target) keeps spec 001's single-flight `observe` and its 30 s
  timer, and also consumes `LiveUpdater`'s stream:
  - while the mode is `live`, the timer's ticks are skipped (FR-007); "Refresh Now", target change and
    wake still read once;
  - a live observation is published at once (FR-006);
  - a poll that started before the most recent live observation was published is discarded when it ends,
    so a slow poll never overwrites a newer live state;
  - a change of mode from `live` to any other mode runs one `observe` at once (single-flight), then the 30 s
    timer resumes, so the face never rests on an unconfirmed live state (spec FR-008, constitution II);
  - a poll that returns a valid report (`.queried(_, .report(_))`) while the mode is `off` or
    `notRetried(.projectGone)` calls `retryNow()` once (spec FR-010: the folder exists again, and so on); a
    poll that returns `.queried(_, .failed)`, `.unreadableOutput`, `.timedOut` or `.launchFailed`, or a
    Target, Locate or Version failure, does not. Nor does any poll while the mode is
    `notRetried(.rejected)`: ai-dev v0.5.2 answers `workflow state -- ..` with a valid `feature_unknown`
    while `watch --feature ..` is a usage error, so the read cannot tell that the id became acceptable
    (owner's decision of 2026-12-07, M12). An id ai-dev rejects is never restarted every 30 s;
  - a poll that returns `.aiDevNotFound`, `.manualAIDevUnusable`, `.versionUnreadable` or `.versionTooOld`
    while the mode is `live`, `starting` or `restarting` calls `aiDevChanged()` once: the restart meets the
    same failure in `prepareLive`, stops the stale process (it may run a deleted or replaced file), publishes
    the ai-dev in use and the mode `off`. Never in `off`, so it cannot loop (owner's decision of 2026-12-07,
    M13; spec FR-011);
  - target change: `LiveUpdater.setTarget(_:)` stops the old process and starts the new one; wake calls
    `retryNow()` and a poll.
- The refresher reaches the updater through a one-protocol seam (`LiveUpdating`) so `NEOTests` can drive it
  without processes.
- **Rationale**: the smallest change to tested code; one place decides what is shown.
- **Alternatives**: a single event loop merging both sources (rewrites spec 001's refresher).

## W7 — Knowing whether ai-dev can watch

- **Decision**: `AIDevClient.prepareLive(target:)` runs spec 001's Target → Locate → Version steps, then
  `ai-dev watch --help` through `ProcessRunner` (10 s timeout), cached with the version per path, size and
  modification date (spec FR-012). Exit 0 → supported; anything else → mode `unsupported`, and NEO polls.
  It returns either a ready plan (executable, project, feature id) or the failure observation, which the
  refresher already shows.
- **Rationale**: the contract's documented probe (CLAUDE.md §4); cheap, once per executable.

## W8 — Manual ai-dev path

- **Decision**: a new preference `aidev.manualPath` (string, absolute path) in NEO's domain. When set,
  `AIDevLocator` returns exactly that file if it is a regular executable, and otherwise a new failure,
  `ObservationResult.manualAIDevUnusable(path:)` → *Unknown*, reason `manualAIDevUnusable(path:)`; it never
  searches elsewhere (spec Q2, FR-014). A relative path is unusable too: the picker stores absolute paths, and a
  relative one would depend on NEO's working directory. Version too old or unreadable keeps spec 001's reasons; the menu's
  ai-dev line names the path and "set by hand" (FR-015); when the manual file cannot run, the line says so
  (`AIDevInUse.usable == false`). Clearing the preference restores the automatic
  search. Changing it stops the live process and forgets the cached version and probe.
- The file is chosen with `NSOpenPanel` (files only, one, no directories, `resolvesAliases`), opened from
  NEO's menu under spec 001's dialog focus rule (spec 001 FR-006). Text from the path is shown with
  `PlainText` like any other path.
- **Alternatives**: a text field for the path (typos, no file validation); keeping the automatic search as
  a fallback (rejected by the owner, Q2).

## W9 — Install page

- **Decision**: a constant `URL(string: "https://github.com/germanmunozs/ai-dev#installation-and-requirements")`
  in the app target, opened with `NSWorkspace.shared.open(_:)` from the menu item "Install or Update
  ai-dev…", shown only when the reason is `aiDevNotFound`, `aiDevTooOld`, `aiDevVersionUnreadable` or
  `manualAIDevUnusable`, or the mode is `unsupported` (spec Q3, FR-016). No other URL exists in the code;
  no network API is used by NEO.
- **Rationale**: the browser does the traffic on the user's click; constitution IV and CLAUDE.md rule 9
  hold (owner's answer Q3).

## W10 — No orphan process after quitting

- **Decision**: a lock-protected registry, `ChildProcessRegistry` (`OSAllocatedUnfairLock`, macOS 13+), of the
  process identifiers of every child NEO starts: live processes and `ProcessRunner` children (state reads,
  the version read, the watch probe). `applicationWillTerminate` calls its synchronous `terminateAll()` (SIGTERM; ai-dev
  writes `watch_stopped` and exits within 2 s; a short read ends at once). `ProcessRunner` registers each
  child after launch and unregisters it on exit, with no other change to its behavior. As a second line of defense ai-dev exits by itself when its
  standard output closes, at its next heartbeat at the latest (contract: exit 2 when standard output is
  unwritable), so even a crash of NEO leaves no watcher for more than about 15 s.
- `ProcessRunner`, `StreamingProcess` and `LiveUpdater` take the registry as an init parameter, defaulting to
  `ChildProcessRegistry.shared`; tests pass their own instance so parallel tests never end each other's
  processes.
- **Rationale**: spec FR-011 (every child, as amended 2026-12-06), SC-005; actor methods cannot be awaited reliably in `willTerminate`.

## W11 — Update mode in the menu

- **Decision**: `UpdateMode` in `NEOCore`: `live`, `starting`, `restarting(attempt:)`,
  `unavailable(detail:remedy:)`, `unsupported`, `notRetried(projectGone | rejected)`, `off` (nothing chosen,
  or ai-dev not usable). The app maps it to one localized menu line; `detail` and `remedy` are inserted
  verbatim through `PlainText` (CLAUDE.md rule 10). An `AIDevInUse` value (path, version string, source
  automatic/manual) gives the ai-dev line (FR-015).

## W12 — The whitespace-id finding in ai-dev

- **Finding**: with a feature id of one space, ai-dev v0.5.2 `watch` emits `watch_stopped` with
  `internal_error` and exits 2, where its contract describes a structurally invalid `--feature` as a usage
  error with no event. `workflow state -- ' '` gives a usage error (spec 001 fixture
  `usage-whitespace-id`).
- **Decision for NEO**: no special case. `internal_error` is a failure with backoff (W5); the 30 s poll keeps
  showing spec 001's *Unknown* reason for the id meanwhile, so the face is right. Reported to the owner as a
  possible ai-dev bug; not NEO's to fix (CLAUDE.md §2: if a behavior contradicts the contract, tell the
  user).

## W13 — Fixtures and fake

- **Decision**:
  - `scripts/capture-fixtures.sh` gains a watch section writing `fixtures/ai-dev/v0.5.2/watch/<case>/`
    (`argv`, `stdout` as NDJSON, `stderr`, `exit`): `help` (`watch --help`), `snapshot-implemented`,
    `snapshot-feature-unknown`, `snapshot-option-like-id` (`--feature --help`), `usage-dotdot`,
    `whitespace-id`, and `approval-live` (a live run through `workflow approve` to `approved`, ended with
    SIGTERM, as in the probe). Timestamps and paths in them are real and not compared by tests.
  - Synthetic NDJSON cases in `fixtures/fake-ai-dev/synthetic/watch/`: `seq-gap`, `resync`, `repeat-seq`,
    `other-schema`, `not-json`, `no-snapshot-first`, `unknown-event-and-members`, `watch-unavailable`,
    `project-gone`, `internal-error`, `feature-removed`, `other-feature`.
  - The fake gains `watch --help` (replays `FAKE_AIDEV_WATCH_HELP_CASE`) and
    `watch --format json --feature <id>` (replays `$FAKE_AIDEV_WATCH_CASES/<id>/stdout` line by line with
    an optional `FAKE_AIDEV_LINE_DELAY`, then, if `FAKE_AIDEV_WATCH_HOLD` is set, waits until a signal,
    printing `watch_stopped` `signal` on SIGTERM like ai-dev). Still POSIX `sh`, still writes nothing in the
    working directory.
- Contract details: [contracts/fixtures-and-fake.md](contracts/fixtures-and-fake.md).

## W14 — Latency measurement

- **Decision**: SC-001's 2 s is checked automatically from the fake (line printed → status published, in
  `AIDevClientTests`/`NEOTests`) and by hand on hardware with the real ai-dev (quickstart M10), where the
  time from `workflow approve` returning to NEO's face changing is read from NEO's log timestamps.

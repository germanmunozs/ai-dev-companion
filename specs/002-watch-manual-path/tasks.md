---

description: "Task list for feature 002: Live Updates with ai-dev watch and a Manual ai-dev Path (macOS)"
---

# Tasks: Live Updates with `ai-dev watch` and a Manual ai-dev Path (macOS)

**Input**: Design documents from `specs/002-watch-manual-path/`:
- [spec.md](spec.md) (approved 2026-12-06)
- [plan.md](plan.md) (approved 2026-12-06)
- [research.md](research.md) (W1–W14)
- [data-model.md](data-model.md)
- [contracts/](contracts/)
- [quickstart.md](quickstart.md) (M10–M17)

The work is governed by `.specify/memory/constitution.md` v1.0.0.

**Jira**: ANP-18, ANP-15 (rest), epic ANP-3.

**Status**: Approved by the owner on 2026-12-06 ("Sí, apruebo"; declared, unauthenticated assertion).
Updated the same day with the twelve `/speckit-analyze` remediations the owner approved ("Sí, aplícalas"):
the sequence tests moved into T011 (former T029 removed, later tasks renumbered), the `ignore-term` helper,
the read at once when leaving live, the retry after a successful poll, the `ChildProcessRegistry`, and
minor fixes. Updated again the same day with the six remediations of the second `/speckit-analyze` pass,
which the owner approved ("Sí, aplícalas"):
- retry only after a valid report;
- `stageWatchCase`;
- `approval-live` without its final stop;
- T011 without fixed intermediate events;
- an injectable registry;
- the `usage` row.

**Tests**: Tests were requested by constitution VII, plan G3 and G7, and the owner's instruction.
- Within each story, test tasks come first. Each MUST fail for the expected reason before the
  implementation task that makes it pass.
- All tests use Swift Testing (`import Testing`):
  - package tests live in `macos/NEOKit/Tests/` and run with `swift test`;
  - app-target tests live in `macos/NEOTests/` and run with `xcodebuild … test`.
- Tests read `fixtures/` and never run the real `ai-dev`. Process tests run
  `fixtures/fake-ai-dev/ai-dev`.
- Timings (stall, backoff, kill grace, poll interval) are injected so tests run in milliseconds. A
  latency assertion compares against the fake's printed line, with a generous upper bound (research W14).

**Evidence**: A task is marked `[X]` only with evidence, recorded in [evidence.md](evidence.md): the
command run and its result, or a manual check. A deviation from the design is written back into the
governing document in the same task.

**Owner gates**: Tasks marked **⚠️ OWNER** need the owner's explicit answer in chat before anything is
run. Record the answer, with the owner's words and the date, in `evidence.md`.

**Git and Jira**:
- No git command that writes (commit, push, merge, rebase, branch deletion) runs unless the owner asks.
- Every Jira comment or transition is told to the owner when it happens.
- The branch `feature/002-watch-manual-path` already exists locally, created from `dev` at `d100523`.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: User story the task belongs to (US1–US4, from spec.md)
- Paths are relative to the repository root

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: The evidence log, the new static gates and the directories exist.

- [X] T001 Create `specs/002-watch-manual-path/evidence.md` with the same sections as spec 001's evidence.md:
  - *Environment*: date, Mac model, macOS version, Xcode and Swift versions, ai-dev version.
  - *Owner approvals*: date, question, owner's words.
  - *Quality gates*: one row per G1–G10 of plan.md, with command, date, result and a short output excerpt.
  - *Manual checks*: one row per M10–M17 of quickstart.md, with steps run, expected, observed, pass/fail, and a screenshot path under `specs/002-watch-manual-path/evidence/`.
  - *Task log*.
  - *Deviations*: what changed and which document was updated.

  Record the approvals of the spec and the plan (both 2026-12-06, "Sí, apruebo").
- [X] T002 [P] Add the two static checks of plan.md *Quality Gates* to the G5/G6 gate in `scripts/ci-gates.sh`, using the existing `no_match` helper:
  - `no_match -rnE 'URLSession|NWConnection|NSURLConnection|CFStream|URLRequest' macos/NEO macos/NEOKit/Sources`
  - `no_match -rnE 'FSEvent|DispatchSource\.makeFileSystemObjectSource|kqueue|NSFilePresenter' macos/NEO macos/NEOKit/Sources`

  Update the gate's comment header. Run `scripts/ci-gates.sh` and record that every gate passes on the unchanged code.
- [X] T003 [P] Create the directories:
  - `fixtures/ai-dev/v0.5.2/watch/`
  - `fixtures/fake-ai-dev/synthetic/watch/`
  - `specs/002-watch-manual-path/evidence/`

**Checkpoint**: `scripts/ci-gates.sh` passes with the new checks.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The real and synthetic watch fixtures, the fake's watch mode, the test helpers and the
shared NEOCore value types. Every story's tests depend on them.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [X] T004 Extend `scripts/capture-fixtures.sh` with a watch section (research W13, [contracts/fixtures-and-fake.md](contracts/fixtures-and-fake.md) *Real cases*).
  - Write the eight cases to `fixtures/ai-dev/v0.5.2/watch/<case>/` as `argv`, `stdout` (NDJSON), `stderr` and `exit`: `help`, `snapshot-implemented`, `snapshot-feature-unknown`, `snapshot-option-like-id`, `snapshot-state-invalid`, `usage-dotdot`, `whitespace-id` and `approval-live`.
  - Every ai-dev call is an argv-only invocation inside the throw-away project, and each id is one argument.
  - For `approval-live`:
    1. Start `ai-dev watch --format json --feature implemented` in the background, with its output going to the case's `stdout`.
    2. Wait (bounded, at most 20 s) until the first line is a `snapshot`.
    3. Run `ai-dev workflow approve --approver fixtures@example.invalid implemented approved` in the throw-away project.
    4. Wait (bounded) until a `workflow_state_changed` line appears. The events between the state change and the stop vary with timing; tests do not fix them.
    5. Send SIGTERM and wait for the exit.
  - Fail loudly unless each case matches its expected first event type, last event type and exit code from the contract table.
  - Regenerate `fixtures/ai-dev/v0.5.2/README.md` and `README.es.md` so they list the watch cases.
- [X] T005 Run `scripts/capture-fixtures.sh ~/.local/bin/ai-dev`.
  - It runs only in its throw-away project in a temporary directory, never in a real project.
  - Record in `evidence.md`: the command, the ai-dev version, `git status --short fixtures/`, and any change to spec 001's cases (timestamps only expected).
  - Confirm that `whitespace-id` still shows the W12 behavior (`watch_stopped` `internal_error`, exit 2).
- [X] T006 Hand-write the synthetic watch cases in `fixtures/fake-ai-dev/synthetic/watch/<case>/`, copying the members of the real `approval-live` lines (each case has `stdout`, `stderr` and `exit`):
  - the 13 cases of the contract table, each with exactly the content the table states: `seq-gap`, `repeat-seq`, `resync`, `no-snapshot-first`, `other-schema`, `not-json`, `unknown-event-and-members`, `feature-removed`, `other-feature`, `watch-unavailable`, `project-gone`, `internal-error` and `approval-without-gate`;
  - plus `usage` (empty `stdout`, a usage line on `stderr`, `exit` 2), which the fake replays for rejected ids.

  Each case except `usage` observes the feature id `implemented`. Write `fixtures/fake-ai-dev/synthetic/watch/README.md` and `README.es.md`, with one entry per case saying what it tests.
- [X] T007 Extend `fixtures/fake-ai-dev/ai-dev` (POSIX `sh`) with the two new forms of the contract table *The fake, new forms*:
  - `watch --help` replays the case directory in `FAKE_AIDEV_WATCH_HELP_CASE`.
  - `watch --format json --feature <id>` (exactly 5 arguments):
    - It replays `$FAKE_AIDEV_WATCH_CASES/<id>/stdout` line by line, sleeping `FAKE_AIDEV_LINE_DELAY` seconds (default 0) before each line.
    - If `FAKE_AIDEV_WATCH_HOLD` is set, it then waits for a signal. On SIGTERM it prints one `watch_stopped` line with reason `signal` and the next `seq`, then exits 0. Otherwise it prints the case's `stderr` and exits with its `exit`.
    - The ids `""`, `.`, `..` and any id containing `/` replay `$FAKE_AIDEV_WATCH_CASES/usage`.
  - Keep every existing form and rule: the argv log in `FAKE_AIDEV_ARGV_LOG`, `FAKE_AIDEV_DELAY`, nothing written in the working directory.
  - Add `fixtures/fake-ai-dev/ignore-term` (POSIX `sh`, executable): it traps and ignores SIGTERM, prints one line, and sleeps until killed. Only `StreamingProcessTests` uses it, to check the SIGKILL grace. It lives outside `macos/` so gate G5 stays clean.
  - Update `fixtures/fake-ai-dev/README.md` and `README.es.md`, including `ignore-term`.
  - Check by hand that the fake replays `approval-without-gate` and holds until SIGTERM, and record it.
- [X] T008 [P] Add watch fixture helpers:
  - In `macos/NEOKit/Tests/NEOCoreTests/Fixtures.swift`: the list of real watch cases and synthetic watch cases, and a function returning a case's `stdout` lines as `[Data]` without `\n`.
  - In `macos/NEOKit/Tests/AIDevClientTests/TestSupport.swift`:
    - `stageWatchCase(_ caseDirectory: URL, as featureID: String, in casesDirectory: URL, droppingFinalStop: Bool = false)`. It copies `stdout`, `stderr` and `exit` into `<casesDirectory>/<featureID>/`. With `droppingFinalStop`, it omits the last line when that line is a `watch_stopped`.
    - A per-test temporary `FAKE_AIDEV_WATCH_CASES` directory, which also stages `usage` and any generated case, such as a line over 1 MiB or an unterminated last line.
    - An environment builder for the fake's watch variables.
    - An argv-log reader.
- [X] T009 [P] Write `macos/NEOKit/Sources/NEOCore/UpdateMode.swift` (data-model.md, research W11). All three types are `Sendable, Equatable`:
  - `public enum UpdateMode` with exactly `off`, `starting`, `live`, `restarting(attempt: Int)`, `unavailable(detail: String?, remedy: String?)`, `unsupported` and `notRetried(NotRetriedCause)`, where `public enum NotRetriedCause` is `projectGone | rejected`;
  - `public enum AIDevSource` with `automatic` and `manual(path: String)`;
  - `public struct AIDevInUse` with `path: String`, `version: String?` (verbatim), `source: AIDevSource` and `usable: Bool` (false when the manual path is set but the file is missing or cannot run).

  No user-facing text. Run `swift build --package-path macos/NEOKit` (0 warnings).

**Checkpoint**: Fixtures captured, the fake replays watch cases, and the package builds.

---

## Phase 3: User Story 1 - NEO reacts at once to a change (Priority: P1) 🎯 MVP

**Goal**: With an ai-dev that can watch, NEO keeps one `ai-dev watch --format json --feature <id>`
process. It shows a change of the observed feature within 2 s, ignores everything else, and does not poll
while live. The requirements are FR-001–FR-007 and FR-011, plus the update-mode line of FR-015.

**Independent Test**: The fake replays `approval-live` staged without its final `watch_stopped`, with `FAKE_AIDEV_LINE_DELAY` and
`FAKE_AIDEV_WATCH_HOLD`. NEO publishes *Waiting for review*, then *Idle*, each within 2 s of the line,
and runs no `workflow state` while live. On hardware, this is M10 and M11.

### Tests for User Story 1 ⚠️ write first, they must fail

- [X] T010 [P] [US1] Write `macos/NEOKit/Tests/NEOCoreTests/WatchEventTests.swift` for `WatchEvent.decode(line:)`:
  - Every real watch case decodes line by line to the event types the contract lists.
  - The snapshot keeps the feature's state:
    - `snapshot-implemented` → `stateReported(implemented)`;
    - `snapshot-feature-unknown` and `snapshot-option-like-id` → `featureUnknown`;
    - `snapshot-state-invalid` → `stateInvalid`.
  - The contract's *Line acceptance* rules 1–5 each reject a line built to break only that rule:
    - not an object;
    - `schema_version` missing or `ai-dev.watch/v2`;
    - `seq` 0, negative, fractional or a string;
    - `type` not a string;
    - `data` not an object;
    - a known type missing a member it reads.
  - The synthetic `not-json` second line and the `other-schema` line give nil.
  - Unknown members anywhere, and an unknown `type`, are accepted (`.other(type:)`), as in `unknown-event-and-members`.
  - `watch_stopped` decodes the reasons `signal`, `project_gone`, `watch_unavailable` and `internal_error`; any other reason gives `.other(String)`. `detail` and `remedy` are kept verbatim.
  - A `state` object whose `feature_id` differs from its `feature` member rejects the line.
  - `human_gate` is never read: `approval-live` and `approval-without-gate` decode to the same kind.
- [X] T011 [P] [US1] Write `macos/NEOKit/Tests/NEOCoreTests/LiveSessionTests.swift` for `LiveSession.apply(_:) -> LiveStep` (data-model.md, research W4), feeding decoded fixture lines:
  - `approval-live` gives `.state(stateReported(implemented))` at the snapshot, then `.state(stateReported(approved))` at the `workflow_state_changed`. Every other event in between (`next_step_changed`, `heartbeat`, or none, depending on capture timing) gives `.nothing`, and the last line gives `.ended(signal, …)`.
  - `approval-without-gate` gives the same states. Through `StateEngine` the last one is *Idle* (Q1, FR-005).
  - `other-feature` gives the snapshot state, then `.nothing` twice.
  - `feature-removed` gives `.state(featureUnknown)`.
  - A snapshot without the observed id gives `featureUnknown`.
  - `unknown-event-and-members` gives the snapshot state, `.nothing`, then the change.
  - `no-snapshot-first` → `.protocolError`; any event after `.ended` → `.protocolError`; `watch-unavailable` at `seq` 1 → `.ended(watchUnavailable, detail, remedy)`.

  - Sequence cases (FR-004):
    - `seq-gap` gives states at 1 and 2, `.nothing` at 4 (phase `.awaitingSnapshot`, last state kept), and the state again at the snapshot at 5 (changed by T059, code review G9: `.protocolError` at 4);
    - `repeat-seq` follows the same pattern at the repeated 2 and is restored at 3 (changed by T059: `.protocolError` at the repeated 2);
    - `resync` gives `.nothing` at 2 and 3 and is restored at 4;
    - while awaiting a snapshot, a snapshot with `seq` ≤ the last is ignored;
    - `watch_stopped` while awaiting a snapshot gives `.ended`.

  Phase transitions are exactly those of data-model.md.
- [X] T012 [P] [US1] Add to `macos/NEOKit/Tests/NEOCoreTests/AIDevReportsTests.swift` the validation of a `state` object without an exit code (research W2):
  - the implied exit code is 0 for `state_reported` and 1 for `feature_unknown` and `state_invalid`;
  - every spec 001 `workflow-state` fixture's stdout gives the same `Outcome` through the new function as through spec 001's validation;
  - a non-canonical `state` or a mismatched `feature_id` is rejected.
- [X] T013 [P] [US1] Write `macos/NEOKit/Tests/AIDevClientTests/StreamingProcessTests.swift` against the fake (research W3). Every case is staged with `stageWatchCase` under the feature id the test observes. The test passes its own registry instance.
  - `start` with the fake and `watch --format json --feature implemented` (a synthetic case staged as `implemented`) delivers each line without `\n`, in order, then `.exited(code)` last.
  - The argv log shows exactly the five elements.
  - Standard input is `/dev/null`, and the working directory is unchanged and empty afterwards.
  - A generated case with a line over 1 MiB gives `.lineTooLong`, then `.exited`, and the process is gone. No partial line is delivered.
  - With `FAKE_AIDEV_WATCH_HOLD`, `stop()` sends SIGTERM, the `watch_stopped` `signal` line arrives, and the exit is 0.
  - `fixtures/fake-ai-dev/ignore-term` (T007) is killed after the injected grace.
  - A generated case whose last line has no trailing `\n` delivers the earlier lines, never the unterminated one, then `.exited`.
  - A non-executable path makes `start` return nil.
- [X] T014 [P] [US1] Write `macos/NEOKit/Tests/AIDevClientTests/ChildProcessRegistryTests.swift` (research W10): register two fake processes held with `FAKE_AIDEV_WATCH_HOLD`; `terminateAll()` returns synchronously and both exit within the grace; unregister removes an identifier; `terminateAll()` on an empty registry does nothing; each test uses its own registry instance, never `shared`; a `ProcessRunner` child held with `FAKE_AIDEV_DELAY` is registered while it runs, unregistered when it ends, and ended by `terminateAll()`.
- [X] T015 [P] [US1] Add `prepareLive` tests to `macos/NEOKit/Tests/AIDevClientTests/AIDevClientTests.swift` (research W7):
  - Ready case: with the fake and `FAKE_AIDEV_WATCH_HELP_CASE` = real `help`, the result is `ready(executable, project, featureID, inUse)` with the fake's absolute path.
  - The probe `watch --help` runs once per executable: a second `prepareLive` adds no `watch --help` to the argv log, and touching the file (new modification date) probes again.
  - A help case with exit 2 gives `unsupported(inUse)`.
  - Nothing chosen, project missing, ai-dev not found or too old give `notReady`.
- [X] T016 [P] [US1] Write `macos/NEOKit/Tests/AIDevClientTests/LiveUpdaterTests.swift`, US1 part (data-model.md *LiveUpdater*, research W5). All cases use the fake with injected short timings and the test's own registry instance. Every case is staged with `stageWatchCase` under the feature id the test observes:
  - `approval-live` staged with `droppingFinalStop: true` and `FAKE_AIDEV_WATCH_HOLD` publishes, in order:
    1. `.inUse`;
    2. `.mode(.starting)`;
    3. `.observation(.queried(featureID: "implemented", .report(… stateReported(implemented))))`;
    4. `.mode(.live)`;
    5. the `approved` observation.
  - With `FAKE_AIDEV_LINE_DELAY`, each observation arrives within 2 s of its line (FR-006).
  - `other-feature` publishes only the snapshot observation.
  - The argv of the live process is `watch --format json --feature <id>`, including for the id `--help`.
  - `setTarget` to another feature stops the first process; no observation of the old generation is published after the call (FR-011).
  - `stop()` leaves no fake process running (`kill -0` on the recorded identifier fails).
  - When `prepareLive` returns `unsupported`, the updater publishes `.mode(.unsupported)` and starts no process (the argv log has no `watch --format`). When it returns `notReady`, it publishes `.mode(.off)` and starts no process.
- [X] T017 [P] [US1] Add live rules to `macos/NEOTests/StatusRefresherTests.swift` (research W6), with a test double of the live updater injected through a small protocol and an injected short poll interval:
  - a live observation is published at once;
  - while the mode is `live`, timer ticks run no `observe`;
  - "Refresh Now", a target change and a wake each run exactly one `observe`, never two at once;
  - a poll that started before the latest live observation was published is discarded when it ends;
  - a target change calls `setTarget`;
  - a wake calls `retryNow()` and polls once.
- [X] T018 [P] [US1] Add the update-mode line to the app tests:
  - In `macos/NEOTests/StatusTextTests.swift`: the seven modes of [contracts/ui-surface.md](contracts/ui-surface.md) *Update mode line* in English and Spanish, exactly as written there. `<detail>` and `<remedy>` are inserted verbatim after `PlainText`, and omitted when nil.
  - In `macos/NEOTests/StatusMenuTests.swift`: a disabled mode line between "Feature…" and "Quit NEO", separated from both.
  - In `macos/NEOTests/LocalizationCatalogTests.swift`: the new keys have English and Spanish values.

### Implementation for User Story 1, NEOCore (pure)

- [X] T019 [US1] In `macos/NEOKit/Sources/NEOCore/AIDevReports.swift`, add the validation of a `state` object without an exit code (implied 0 or 1 by outcome, research W2), reusing spec 001's rules. This makes T012 pass.
- [X] T020 [US1] Write `macos/NEOKit/Sources/NEOCore/WatchEvent.swift` (data-model.md *WatchEvent*): `public struct WatchEvent: Sendable, Equatable` with `seq: Int` (≥ 1) and a `kind`, plus `static func decode(line: Data) -> WatchEvent?`.
  - The `Kind` cases are exactly `snapshot(features: [String: FeatureState])`, `workflowStateChanged(feature:state:)`, `featureAdded(feature:state:)`, `featureRemoved(feature:)`, `resyncRequired`, `watchStopped(reason: StopReason, detail: String?, remedy: String?)`, `heartbeat` and `other(type: String)`.
  - `StopReason` is `signal`, `projectGone`, `watchUnavailable`, `internalError` or `other(String)`.
  - It decodes only the members of the contract table; `human_gate`, `from`, `to`, `time` and `project` are never read.

  This makes T010 pass.
- [X] T021 [US1] Write `macos/NEOKit/Sources/NEOCore/LiveSession.swift` (data-model.md *LiveSession*):
  - Fields: `featureID`, `lastSeq: Int?`, and `phase` with the cases `.awaitingFirst`, `.live`, `.awaitingSnapshot` and `.ended`.
  - `mutating func apply(_:) -> LiveStep`, where `LiveStep` is `.state(FeatureState)`, `.nothing`, `.ended(StopReason, String?, String?)` or `.protocolError`.
  - The transitions are exactly those of data-model.md.

  This makes T011 pass, including the sequence cases.

### Implementation for User Story 1, AIDevClient (I/O)

- [X] T022 [P] [US1] Write `macos/NEOKit/Sources/AIDevClient/StreamingProcess.swift` (research W3):
  - An actor whose `start(executable:arguments:currentDirectory:environment:)` returns `AsyncStream<StreamEvent>?`, where `StreamEvent` is `.line(Data)`, `.lineTooLong` or `.exited(Int32)`, with `.exited` always last.
  - It launches with `Foundation.Process`: absolute URL, exact argv, standard input `/dev/null`, no shell.
  - The 1 MiB line cap is injectable for tests; standard error is kept to 4 KiB for the log.
  - It takes a registry parameter (default `ChildProcessRegistry.shared`) and registers its child while it runs.
  - `stop()` sends SIGTERM, then SIGKILL after the injected grace (default 2 s); it exposes `processIdentifier`.

  If launch code is shared with `ProcessRunner.swift`, extract it without changing `ProcessRunner`'s behavior; spec 001's `ProcessRunnerTests` must still pass. This makes T013 pass.
- [X] T023 [US1] Write `macos/NEOKit/Sources/AIDevClient/ChildProcessRegistry.swift` (research W10): a `final class` that is `Sendable`, holding an `OSAllocatedUnfairLock<Set<pid_t>>`, with `register`, `unregister` and a synchronous `terminateAll()` that sends SIGTERM to each identifier. A `shared` instance is the default registry of `ProcessRunner`, `StreamingProcess` and `LiveUpdater`, each of which accepts another instance in `init`. In `macos/NEOKit/Sources/AIDevClient/ProcessRunner.swift`, register each child after launch and unregister it on exit, without changing its other behavior; spec 001's `ProcessRunnerTests` must still pass. This makes T014 pass.
- [X] T024 [US1] In `macos/NEOKit/Sources/AIDevClient/AIDevClient.swift`, add:
  - `prepareLive(_ target:) async -> LivePreparation`, with the cases `ready(executable: URL, project: URL, featureID: String, inUse: AIDevInUse)`, `unsupported(inUse: AIDevInUse)` and `notReady`;
  - the `watch --help` probe through `ProcessRunner` (10 s timeout; only the exit code is read), cached next to the version per path, size and modification date;
  - `inUse`, the last `AIDevInUse`.

  `observe(_:)` keeps its contract. This makes T015 pass.
- [X] T025 [US1] Write `macos/NEOKit/Sources/AIDevClient/LiveUpdater.swift`, US1 part (data-model.md *LiveUpdater*):
  - An actor with `updates: AsyncStream<LiveUpdate>`, where `LiveUpdate` is `.observation(ObservationResult)`, `.mode(UpdateMode)` or `.inUse(AIDevInUse?)`.
  - `setTarget(_:)` stops the process, then runs `prepareLive`, then starts the process; `unsupported` publishes `.mode(.unsupported)` and `notReady` publishes `.mode(.off)`, without starting a process.
  - `stop()` stops the process with no restart.
  - Timings are injected in `init`.
  - It runs one `StreamingProcess` and one `LiveSession`, and maps `.state(FeatureState)` to `.queried(featureID:, .report(WorkflowStateReport(featureID:, outcome:)))`.
  - It keeps the generation rule (drop anything from an older process) and registers processes in `ChildProcessRegistry`.
  - It logs with category `live` and a timestamp per published observation (for M10).

  Failure handling comes in T034. This makes T016 pass.

### Implementation for User Story 1, app

- [X] T026 [US1] Change `macos/NEO/StatusRefresher.swift` (research W6):
  - Consume the live updater's stream through the protocol of T017.
  - Keep `mode` and `inUse` as published properties.
  - Skip timer ticks while `live`, and discard a stale poll.
  - On a target change, call `setTarget`; on a wake, call `retryNow()` and poll once.
  - Keep spec 001's single-flight.

  This makes T017 pass.
- [X] T027 [P] [US1] Add the update-mode line texts to `macos/NEO/StatusText.swift` and `macos/NEO/Localizable.xcstrings`, in English and Spanish exactly as in [contracts/ui-surface.md](contracts/ui-surface.md). ai-dev's `detail` and `remedy` go through `PlainText`.
- [X] T028 [US1] Wire everything (this makes T018 pass):
  - Add the disabled mode line to `macos/NEO/StatusMenu.swift`.
  - In `macos/NEO/NEOApp.swift`, create the `LiveUpdater` with the app's `AIDevClient` and hand it to the refresher.
  - In `applicationWillTerminate`, call `ChildProcessRegistry.shared.terminateAll()` synchronously.

  Run `scripts/ci-gates.sh` and record G1–G7 in `evidence.md`.

- [X] T029 [US1] ⚠️ OWNER Run M10 and M11 of [quickstart.md](quickstart.md) with the owner on the MacBook, with the real ai-dev and a sample project made by `scripts/capture-fixtures.sh --keep-project`. Record the timings from NEO's `live` log and the owner's observations in `evidence.md`.

**Checkpoint**: US1 works with the fake and on hardware. NEO shows live changes and does not poll while
live.

---

## Phase 4: User Story 2 - NEO keeps working when live updates fail (Priority: P1)

**Goal**: Every way a live session ends leads to the right mode, 30-second polling and the restart rule of
FR-008–FR-010. A slow or broken live process never leaves a stale face.

**Independent Test**: Each SC-003 case through the fake, with injected timings:
- process exit;
- `watch_unavailable`;
- `project_gone`;
- usage error;
- `seq` gap;
- `resync_required`;
- unreadable line;
- other schema version;
- stall.

For each, check the mode, the number and timing of restarts in the argv log, and that polling resumes.
On hardware, this is M12.

### Tests for User Story 2 ⚠️ write first, they must fail

- [X] T030 [P] [US2] Write `macos/NEOKit/Tests/NEOCoreTests/BackoffTests.swift` (data-model.md *Backoff*), with the defaults `initial` 1 s, `maximum` 300 s and `resetAfter` 60 s:
  - Consecutive `nextDelay(ranFor: .zero)` calls give 1, 2, 4, 8, 16, 32, 64, 128, 256, 300 and 300 s.
  - `ranFor` ≥ 60 s resets the delay to 1 s; 59.9 s does not reset it.
  - `failures` counts correctly.
- [X] T031 [P] [US2] Add the failure cases to `macos/NEOKit/Tests/AIDevClientTests/LiveUpdaterTests.swift`. Use injected stall, backoff and grace in milliseconds, and check the published modes and the argv log. Every case is staged with `stageWatchCase` under the feature id the test observes:
  - These end in `.mode(.restarting(attempt: n))` and a restart after the injected backoff, with growing delays and no observation published from the failure itself: exit without `watch_stopped` (`other-feature` without hold, exit 0), `not-json`, `other-schema`, `no-snapshot-first`, a generated line over 1 MiB, `internal-error`, and a `signal` stop NEO did not cause (`approval-live` as captured).
  - `watch-unavailable` gives `.mode(.unavailable(detail:remedy:))` with ai-dev's text verbatim and is retried after the backoff.
  - `project-gone` gives `.mode(.notRetried(.projectGone))` with no restart within 10 × the backoff. Then `retryNow()` restarts, and so does `setTarget` to the same target.
  - The `usage` case (id `..`) gives `.mode(.notRetried(.rejected))` with no restart until `retryNow()`.
  - Stall: a snapshot held with no further line restarts after the injected stall.
  - A session that ran longer than the injected `resetAfter` resets the next delay to `initial`.
  - `seq-gap` and `resync` publish no observation between the gap and the next snapshot (changed by T059, code review G9: `seq-gap` restarts at the gap).
- [X] T032 [P] [US2] Add polling rules to `macos/NEOTests/StatusRefresherTests.swift`:
  - In the modes `restarting`, `unavailable`, `unsupported`, `notRetried` and `off`, timer ticks run `observe` again at the injected interval.
  - A switch back to `live` stops the ticks.
  - A live failure alone does not change the published status, so *Unknown* comes only from a poll's result.
  - Leaving `live` for any other mode runs exactly one `observe` at once, never two at once (FR-008).
  - In the modes `off` and `notRetried(.projectGone)`, a poll returning `.queried(_, .report(_))` calls `retryNow()` exactly once. A poll returning `.queried(_, .failed(exitCode: 2))` (an id ai-dev rejects) or any other failure does not, and in the mode `notRetried(.rejected)` no poll does, even one returning a report (FR-010, owner's decision of 2026-12-07).

### Implementation for User Story 2

- [X] T033 [P] [US2] Write `macos/NEOKit/Sources/NEOCore/Backoff.swift` (data-model.md *Backoff*). `nextDelay(ranFor:)` works as follows: if `ranFor ≥ resetAfter`, set `failures = 0`; then return `min(initial × 2^failures, maximum)` and increment `failures`. This makes T030 pass.
- [X] T034 [US2] Complete `macos/NEOKit/Sources/AIDevClient/LiveUpdater.swift` with the end-of-session table of [contracts/ai-dev-watch-consumption.md](contracts/ai-dev-watch-consumption.md):
  - a stall timer, reset by every accepted line;
  - `Backoff`-scheduled restarts that are cancelled by `setTarget`, `aiDevChanged` and `stop`;
  - `retryNow()`, which restarts at once when not live, including from `notRetried`;
  - `.protocolError` and rejected lines stop the process and count as a failure;
  - exit 2 with no line counts as `rejected`.

  This makes T031 pass.
- [X] T035 [US2] In `macos/NEO/StatusRefresher.swift`, resume the 30 s polling in every mode other than `live`, run one `observe` at once when the mode leaves `live`, and call `retryNow()` after a poll returns `.queried(_, .report(_))` while the mode is `off` or `notRetried(.projectGone)`, never while `notRetried(.rejected)`. This makes T032 pass. Run `scripts/ci-gates.sh` and record the result.
- [X] T036 [US2] ⚠️ OWNER Run M12 and M16 of [quickstart.md](quickstart.md) with the owner. Record the results in `evidence.md`, including the W12 id (`' '`) observed with the real ai-dev.

**Checkpoint**: US1 and US2 together satisfy ANP-18.

---

## Phase 5: User Story 3 - Choose which ai-dev NEO uses (Priority: P2)

**Goal**: The user sets the ai-dev executable by hand from the menu or goes back to the automatic search.
A manual path that cannot be used gives *Unknown* naming it, and the menu shows the ai-dev in use. The
requirements are FR-013–FR-015.

**Independent Test**: Copy the fake to a directory outside the search list and set it as the manual
path; the state is read with it and the menu says "set by hand". Delete the copy: the face is *Unknown*
naming the path. Clear the manual path: the automatic search is back. On hardware, this is M13.

### Tests for User Story 3 ⚠️ write first, they must fail

- [X] T037 [P] [US3] Add to `macos/NEOKit/Tests/AIDevClientTests/AIDevLocatorTests.swift` the tests of `resolve()` with `manualPath` (research W8):
  - A manual path to an executable regular file gives `found(url, .manual(path:))`.
  - A missing file, a directory, or a file without the executable bit each give `manualUnusable(path)`, even when an ai-dev exists on `PATH` and in `~/.local/bin` (Q2).
  - With no manual path, spec 001's search order is unchanged and returns `.automatic`.
- [X] T038 [P] [US3] Add to `macos/NEOKit/Tests/AIDevClientTests/AIDevClientTests.swift`:
  - `setManualPath` to the fake's copy makes the next `observe` run `version` again and then the query with that copy (argv log).
  - A manual copy that reports a version below v0.4.0 gives spec 001's `aiDevTooOld`.
  - A missing manual file gives `ObservationResult.manualAIDevUnusable(path:)`.
  - `inUse` reports the path, the version verbatim and the source; for a missing manual file it has the path, source `.manual` and `usable == false`.
  - `setManualPath(nil)` restores the automatic search and forgets the version and probe caches.
- [X] T039 [P] [US3] Add to `macos/NEOKit/Tests/NEOCoreTests/StateEngineTests.swift`: `manualAIDevUnusable(path:)` maps to *Unknown* with `UnknownReason.manualAIDevUnusable(path:)`, keeping the path verbatim.
- [X] T040 [P] [US3] Add to `macos/NEOKit/Tests/AIDevClientTests/LiveUpdaterTests.swift`, with cases staged by `stageWatchCase`: `aiDevChanged()` stops the running process, publishes the new `.inUse`, and starts again with the new executable (argv log). It also leaves `notRetried`.
- [X] T041 [P] [US3] Add the app tests:
  - `macos/NEOTests/ObservationSettingsTests.swift`: `manualAIDevPath` round-trips under the key `aidev.manualPath`, is nil when absent, and clearing it removes the key.
  - `macos/NEOTests/StatusTextTests.swift`:
    - the ai-dev line in English and Spanish for automatic, manual, manual but unusable ("set by hand, cannot run"/"fijado a mano, no se puede ejecutar") and not found;
    - "version unknown"/"versión desconocida" when the version is nil;
    - paths longer than 60 characters truncated in the middle with "…";
    - the new *Unknown* reason text of the contract in both languages.
  - `macos/NEOTests/StatusMenuTests.swift`:
    - the disabled ai-dev line;
    - "Set ai-dev Path…"/"Fijar ruta de ai-dev…" always present;
    - "Use Automatic Search"/"Usar búsqueda automática" only when a manual path is set;
    - item order as in the contract.
  - `macos/NEOTests/LocalizationCatalogTests.swift`: the new keys exist in both languages.

### Implementation for User Story 3

- [X] T042 [P] [US3] Add the new reason in NEOCore. This makes T039 pass.
  - `macos/NEOKit/Sources/NEOCore/Observation.swift`: add `ObservationResult.manualAIDevUnusable(path: String)`.
  - `macos/NEOKit/Sources/NEOCore/NEOStatus.swift`: add `UnknownReason.manualAIDevUnusable(path: String)`.
  - `macos/NEOKit/Sources/NEOCore/StateEngine.swift`: map one to the other.
- [X] T043 [US3] In `macos/NEOKit/Sources/AIDevClient/AIDevLocator.swift`, add `manualPath: String?` and `resolve() -> LocateResult`, where `LocateResult` is `found(URL, AIDevSource)`, `notFound` or `manualUnusable(path)`. With a manual path set, only that file is considered. This makes T037 pass.
- [X] T044 [US3] In `macos/NEOKit/Sources/AIDevClient/AIDevClient.swift`:
  - Add `setManualPath(_:)`, which replaces the locator's manual path and forgets the remembered executable, the version cache and the probe cache.
  - Make the Locate step use `resolve()`.
  - Keep `inUse` up to date.

  This makes T038 pass.
- [X] T045 [US3] Add `aiDevChanged()` to `macos/NEOKit/Sources/AIDevClient/LiveUpdater.swift`. It does the same as `setTarget` for the current target, after the ai-dev in use changed. This makes T040 pass.
- [X] T046 [P] [US3] Add `manualAIDevPath` to `macos/NEO/ObservationSettings.swift`, under the key `aidev.manualPath`.
- [X] T047 [P] [US3] Add the ai-dev line, the reason text and the item titles of [contracts/ui-surface.md](contracts/ui-surface.md) to `macos/NEO/StatusText.swift` and `macos/NEO/Localizable.xcstrings`, in English and Spanish. Paths go through `PlainText`, with middle truncation at 60 characters.
- [X] T048 [P] [US3] Add the "Choose ai-dev" file picker to `macos/NEO/TargetDialogs.swift`:
  - It uses `NSOpenPanel` with title "Choose ai-dev"/"Elegir ai-dev" and prompt "Use"/"Usar".
  - It allows one file and no directories, and sets `resolvesAliases`.
  - It follows the focus rule of spec 001 FR-006.
  - It returns the absolute path or nil.
- [X] T049 [US3] Wire the manual path:
  - In `macos/NEO/StatusMenu.swift`, add the ai-dev line, "Set ai-dev Path…" and "Use Automatic Search".
  - On a choice, or when the manual path is cleared:
    1. save `ObservationSettings`;
    2. call `AIDevClient.setManualPath`;
    3. call `LiveUpdater.aiDevChanged()`;
    4. poll once.
  - At launch in `macos/NEO/NEOApp.swift`, apply the stored path before the first observation.

  This makes T041 pass. Run `scripts/ci-gates.sh` and record the result.
- [X] T050 [US3] ⚠️ OWNER Run M13 of [quickstart.md](quickstart.md) with the owner and record it in `evidence.md`.

**Checkpoint**: ANP-15's manual path and "which ai-dev" information work.

---

## Phase 6: User Story 4 - Know what is missing and how to fix it (Priority: P3)

**Goal**: When ai-dev is missing, too old, unreadable, an unusable manual path, or without live updates,
the menu says so and offers "Install or Update ai-dev…". That item opens the fixed installation page in
the default browser. This covers FR-016 and US4 scenarios 1–3.

**Independent Test**: With the fake absent, too old, or with a failing `watch --help`, read the menu and
choose the item. The injected opener receives exactly the fixed address. On hardware, this is M14.

### Tests for User Story 4 ⚠️ write first, they must fail

- [X] T051 [P] [US4] Add the install item tests to `macos/NEOTests/StatusMenuTests.swift`:
  - "Install or Update ai-dev…"/"Instalar o actualizar ai-dev…" is present exactly for the reasons `aiDevNotFound`, `aiDevTooOld`, `aiDevVersionUnreadable` and `manualAIDevUnusable`, or for the mode `unsupported`, and absent otherwise.
  - Its action passes exactly `https://github.com/germanmunozs/ai-dev#installation-and-requirements` to an injected URL opener; the real `NSWorkspace` is never called in tests.
  - The menu for `unsupported` shows the "This ai-dev has no live updates" line.
  - `macos/NEOTests/LocalizationCatalogTests.swift` covers the new key.

### Implementation for User Story 4

- [X] T052 [US4] In `macos/NEO/StatusMenu.swift`, add the install item and its condition. The address is a single constant built only from the literal string (spec Q3), and the opener is injectable with a default that calls `NSWorkspace.shared.open(_:)`. Add the item's title to `macos/NEO/StatusText.swift` and `macos/NEO/Localizable.xcstrings` in English and Spanish. This makes T051 pass. Run `scripts/ci-gates.sh` and record the result.
- [X] T053 [US4] ⚠️ OWNER Run M14 of [quickstart.md](quickstart.md) with the owner and record it in `evidence.md`.

**Checkpoint**: All four stories work on their own and together.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Gates, evidence, review and Jira before proposing the pull request into `dev`.

- [X] T054 Run every automated gate again on the final tree with `scripts/ci-gates.sh`: G1–G7, including the network and file-watching checks. Record the date and output in `evidence.md`.
- [X] T055 [P] Check FR-017 and constitution IV on the built app, and record the output in `evidence.md`:
  - `codesign -d --entitlements - --verbose=2` shows the hardened runtime flag and no App Sandbox entitlement.
  - The generated Info.plist has no `NS…UsageDescription` key.
  - `grep -rn 'https://' macos/NEO macos/NEOKit/Sources` prints only the installation-page constant.
  - `grep -rnE '"watch"' macos/NEO macos/NEOKit/Sources` shows only the probe and the live argv.
- [X] T056 [P] Add a traceability table to `evidence.md`: each FR-001–FR-017 and SC-001–SC-007 with the test, gate or manual check that proves it.
- [X] T057 ⚠️ OWNER Run M15 and M17 of [quickstart.md](quickstart.md) with the owner. Confirm that G8 is complete: M10–M17 each pass, or have an exception approved by the owner.
- [X] T058 Write every deviation found during implementation back into `specs/002-watch-manual-path/` (spec, plan, research, data-model, contracts, quickstart), and list each under *Deviations* in `evidence.md`.
- [X] T059 Run G9: `/code-review` on the branch diff against `dev`. Resolve every correctness finding, record the findings and resolutions in `evidence.md`, and re-run `scripts/ci-gates.sh`.
- [X] T060 Run G10: re-check the eight principles of plan.md's Constitution Check against the finished code, and update that section in `specs/002-watch-manual-path/plan.md`.
- [X] T061 ⚠️ OWNER Ask the owner whether to report the W12 finding (a whitespace `--feature` gives `internal_error` instead of a usage error) in the ai-dev repository. Do it only if asked, and record the answer in `evidence.md`.
- [X] T062 Comment in Jira and tell the owner each time:
  - Comment on ANP-18 and ANP-15 with links to the evidence.
  - Move a ticket to Done only if its evidence is complete; ANP-15 is complete only if spec 001's half (automatic search, version check) is also done.
- [X] T063 ⚠️ OWNER Propose a Conventional Commits message, e.g. `feat(macos): live updates with ai-dev watch and a manual ai-dev path (ANP-18, ANP-15, 002)`.
  - Commit, push and open the single pull request into `dev` only when the owner asks (branch-per-spec).
  - Record the answer in `evidence.md`.

---

## Dependencies & Execution Order

### Phase dependencies

- Setup (Phase 1) → Foundational (Phase 2) → US1 (Phase 3) → US2 (Phase 4).
- US2 extends US1's `LiveUpdater` and `StatusRefresher`.
- US3 (Phase 5) needs Phase 2. Its locator, client, settings and dialog tasks (T037–T039, T041–T044, T046–T048) can run alongside US1. T040 and T045 need T025, and T049 needs T026 and T028.
- US4 (Phase 6) needs T042 (the new reason) and T028 (the mode in the menu).
- Polish (Phase 7) needs every story.

### Within each story

Tests come first and must fail. Then NEOCore, then AIDevClient, then the app. The story's gate run and
its manual check come last.

### Task-level dependencies worth noting

- T005 needs T004. T006 copies members from T005's `approval-live`. T007 needs T006's `usage` case.
- T010 and T011 need T005, T006 and T008. T013–T016 need T007.
- T020 needs T019. T021 needs T020. T023 runs after T022, because both may edit `ProcessRunner.swift`. T025 needs T021–T024.
- T026 needs T025. T028 needs T026 and T027.
- T034 needs T033 and T025. T035 needs T026.
- T044 needs T042 and T043. T049 needs T044–T048.
- T052 needs T049, because both edit `StatusMenu.swift`.
- T027, T047 and T052 all edit `StatusText.swift` and `Localizable.xcstrings`, so they run one after another.

### Parallel opportunities

- Setup: T002 and T003. Foundational: T008 and T009.
- US1 tests: T010–T018 (different files). Implementation: T022 alongside T019–T021; T027 with T026.
- US2: T030, T031 and T032; T033 alongside T031.
- US3 tests: T037–T041. Implementation: T042, T046, T047 and T048.
- Polish: T055 and T056.

---

## Parallel Example: User Story 1

```text
# Tests together (different files):
T010 WatchEventTests.swift        T011 LiveSessionTests.swift     T012 AIDevReportsTests.swift
T013 StreamingProcessTests.swift  T014 ChildProcessRegistryTests.swift
T015 AIDevClientTests.swift       T016 LiveUpdaterTests.swift
T017 StatusRefresherTests.swift   T018 StatusTextTests/StatusMenuTests/LocalizationCatalogTests

# Then the independent implementations:
T019–T021 (AIDevReports → WatchEvent → LiveSession)   alongside   T022 StreamingProcess.swift
```

---

## Implementation Strategy

### MVP first (US1)

1. Phases 1 and 2: the fixtures and the fake first, because every test reads them.
2. US1: live updates with the fake, then M10 and M11 on the MacBook.
3. **Stop and validate.** Live changes appear within 2 s, and there is no polling while live.

### Incremental delivery

1. US1 brings live updates (ANP-18, the main path).
2. US2 brings the fallback, backoff, stall and resync (ANP-18 complete).
3. US3 brings the manual path and the "which ai-dev" line (ANP-15 complete).
4. US4 brings the install guidance.
5. Polish brings the gates, review, Jira and the single pull request into `dev`.

---

## Notes

- `[P]` tasks touch different files and depend on no unfinished task.
- Never run the real `ai-dev` from tests.
- Never run a state-changing ai-dev command outside the throw-away project of
  `scripts/capture-fixtures.sh` or the sample project the owner uses in M10–M16.
- No shell in NEO's code (G5). The scripts in `scripts/` and `fixtures/` are POSIX `sh` and are never
  launched by NEO.
- Spanish texts are Claude's translation; the owner checks them in M17, and ANP-33 reviews them later.
- Stop at any checkpoint to validate a story on its own.

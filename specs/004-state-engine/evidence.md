# Evidence: State Engine with the Priority Map

Each entry records the command run and its result, or the manual check and what was observed.
Dates are the local date on the development Mac (M1 Pro, macOS 27.3).

## Phase 1: Setup

### T001 — `scripts/capture-fixtures.sh` captures `workflow next` and `doctor` (2026-12-18)

- The throw-away project gains a feature `artifacts-inconsistent`: approved to `planned` with ai-dev's
  own `workflow approve`, then its `plan.md` deleted.
- New case groups `workflow-next/` (11 cases) and `doctor/` (2 cases). A new `check_case` helper fails
  the capture unless each case has the expected exit code and outcome:
  - `codex-integration-only` must have exactly one failing check;
  - `usage-whitespace-id` must have empty standard output.
- `doctor/codex-integration-only` runs in this repository, which has Claude's Spec Kit integration
  only. This is research E10's "this repository's case": a real report with only
  `codex-integration` failing. The throw-away project is not a Git repository, so its doctor report
  is the `not-a-repository` case. Setting up Spec Kit in the throw-away project would need
  `specify init`, which E10 does not require.
- The generated README (en + es) documents both groups.
- `--keep-project` still works: the script is unchanged before the `exit 0` of that mode, except the
  new feature and its name in the message.
- `sh -n scripts/capture-fixtures.sh`: no syntax errors.

### T002 — capture with ai-dev v0.7.0 (2026-12-18)

- Command: `scripts/capture-fixtures.sh ~/.local/bin/ai-dev`
- Output: `Captured ai-dev v0.7.0 into …/fixtures/ai-dev/v0.7.0`, with every built-in check passing.
- Version:
  `{"schema_version":"ai-dev.version/v1","version":"v0.7.0","commit":"c4e6b47951f765e4ec334934ad49338e08dab956","commit_time":"2026-12-08T00:36:14Z","go_version":"go1.27.4","platform":"darwin/arm64"}`
- `git status`: the only new real fixtures are under `fixtures/ai-dev/v0.7.0/`; `v0.5.2/` is
  unchanged.
- Cases:
  - `workflow-state/`: abandoned, approved, draft, feature-unknown, implemented, option-like-id,
    planned, specified, state-invalid, tasked, usage-whitespace-id.
  - `watch/`: approval-live, help, snapshot-feature-unknown, snapshot-implemented,
    snapshot-option-like-id, snapshot-state-invalid, usage-dotdot, whitespace-id.
  - `workflow-next/`: abandoned, approved, artifacts-inconsistent, draft, feature-unknown,
    implemented, planned, specified, state-invalid, tasked, usage-whitespace-id.
  - `doctor/`: codex-integration-only, not-a-repository.
- These match research E1 and E3:
  - **`step_recommended`, exit 0:**

    | State | `activity` | `role` |
    |---|---|---|
    | draft | specify | specification |
    | specified | plan | planning |
    | planned | tasks | planning |
    | tasked | implement | implementation |
    | implemented | review | review |

  - **Other `workflow next` cases:**
    - `workflow_terminal`, exit 0: approved, abandoned.
    - `artifacts_inconsistent` with `missing_artifacts: ["plan.md"]`, exit 1.
    - `feature_unknown`, exit 1.
    - `state_invalid`, exit 1.
    - Usage line on standard error and empty standard output, exit 2.
  - **`doctor`:**
    - `codex-integration-only`: `not_ready`, exit 1, only `codex-integration` failing.
    - `not-a-repository`: `not_ready`, exit 1. The three tool checks pass; the five repository checks
      fail.

### T003 — `fixtures/ai-dev/v0.7.0/README.md` and `README.es.md` (2026-12-18)

The capture script generates both from the T001 heredocs. They cover the version, commit, platform,
date and command, plus the case tables for `watch/`, `workflow-next/` and `doctor/`.

### T004 — synthetic `doctor/` and `workflow-next/` cases (2026-12-18)

- Generated from the real v0.7.0 captures by a one-off script in the session scratchpad. The script
  is not in the repository.
- `doctor/all-pass` (exit 0), `doctor/both-integrations-fail` (exit 1), `doctor/inconsistent`
  (exit 0) and `doctor/unknown-check-fails` (exit 1).
- `workflow-next/unknown-outcome` (exit 0) and `workflow-next/extra-key` (exit 0).
- Listed as synthetic in `fixtures/fake-ai-dev/synthetic/README.md` and `README.es.md`.

### T005 — synthetic watch cases (2026-12-18)

- `next-step-changed` (feature `planned`), with 4 events:

  | `seq` | Event | Content |
  |---|---|---|
  | 1 | snapshot | `specified`, next `plan` |
  | 2 | change | to `planned`, with an approval gate |
  | 3 | `artifacts_changed` | |
  | 4 | `next_step_changed` | to `tasks` |

  The order follows the watch contract: state, then artifacts, then next.
- `environment-changed` (feature `approved`), 3 events:
  - `git-tool` fails at 2 and passes again at 3.
  - The failure text is ai-dev's own format from `internal/checks/tool.go`.
- `approval-abandonment` (feature `implemented`): a change to `abandoned` with decision
  `abandonment`, then the terminal next step.
- `next-malformed`: the snapshot's `next` has no `current_state`.
- The `next`, `state` and `setup` objects are copied from the real v0.7.0 captures. The environment
  is `doctor/all-pass` unless the case is about the environment. `time` and `project` are fixed
  placeholders.
- Listed in `synthetic/watch/README.md` and `README.es.md`.
- **Note for Phase 5:** the older synthetic watch cases, and the real snapshots, carry an environment
  where repository checks fail. Once Indispuesta exists, tests built on them must expect it, or
  stage an environment that passes.

### T006 — the fake learns `workflow next` and `doctor` (2026-12-18)

- `workflow next --format json -- <id>` replays `$FAKE_AIDEV_NEXT_CASES/<id>/`. Like `workflow state`,
  it falls back to `feature-unknown`, and an empty id, `.`, `..` or an id containing `/` never names a
  case.
- `doctor --format json` replays `$FAKE_AIDEV_DOCTOR_CASE`.
- This is a separate variable instead of tasks.md's first wording (`$FAKE_AIDEV_CASES/<id>/workflow-next/`):
  the real `fixtures/ai-dev/v0.7.0/workflow-next/` directory is used as it is. T006 was reworded to
  match.
- Smoke test of the fake (`FAKE_AIDEV_ARGV_LOG` set):

  | Invocation | Result |
  |---|---|
  | `workflow next … -- planned` | exit 0, `step_recommended` |
  | `… -- nope`, `… -- ../x` | exit 1, `feature_unknown` |
  | `doctor --format json` with `codex-integration-only` | exit 1 |
  | `doctor --format json` with `synthetic/doctor/all-pass` | exit 0 |
  | `doctor` without `--format json` | usage, exit 2 |
  | `doctor --format json` without `FAKE_AIDEV_DOCTOR_CASE` | error, exit 1 |

  The argv log recorded every call.
- Both fake READMEs (en + es) list the new invocations and variables, and say they come from spec 004.

### Phase 1 checkpoint (2026-12-18)

- `git status` shows only:
  - fixtures: `v0.7.0/`, the new synthetic cases, the edited READMEs and the fake;
  - `scripts/capture-fixtures.sh`;
  - `specs/004-state-engine/`.
- `swift test --package-path macos/NEOKit`: 89 tests in 11 suites passed, and 83 tests in 6 suites
  passed.

## Phase 2: Foundational

### T007 — `NextStepReportTests` (2026-12-18)

- Written before the implementation. `swift build --build-tests` failed with
  `cannot find type 'ReadResult' in scope`, and the same for `NextStepReport`.
- **Real fixtures:**
  - the five real `step_recommended` cases, with activity and argv;
  - `approved` and `abandoned` (`workflow_terminal`);
  - `artifacts-inconsistent` (`missing: ["plan.md"]`);
  - `feature-unknown` and `state-invalid`;
  - the real usage failure → `.failed(.exit2)`.
- **Rejected:**
  - another `feature_id`;
  - an exit code that disagrees with the outcome (1, 3, -1, and 0 for `feature_unknown`);
  - each missing required key;
  - each key the contract marks absent, `null` included;
  - the synthetic `extra-key` and `unknown-outcome`;
  - `missing_artifacts` empty, not strings or not an array;
  - a non-canonical `current_state`, or a non-string value;
  - plain text and a JSON array.
- **Ignored:** unknown keys outside the table.
- **Watch `next` objects:** validated with the exit code their outcome implies.

### T008 — `EnvironmentReportTests` (2026-12-18)

- Written before the implementation; it failed to compile with `cannot find 'EnvironmentReport'`.
- **Real cases:** both decode with the eight check ids in ai-dev's order.
- **`firstCountingFailure`:**

  | Case | Result |
  |---|---|
  | `codex-integration-only` | nil (SC-004) |
  | `not-a-repository` | `git-repository`, name "Current Git Repository" |
  | `both-integrations-fail` | `claude-integration` |
  | `unknown-check-fails` | `future-check` |
  | `all-pass` | ready, nil |
  | `claude-integration` alone failing | nil |
  | `claude-integration` plus `git-tool` failing | `git-tool` |

- **Rejected:**
  - `inconsistent`;
  - an exit that disagrees with `overall` (1 with ready; 0 and 3 with not_ready);
  - eleven malformed reports: empty checks, a bad `overall` or `status`, a missing or non-string
    `id`/`name`/`status`, a missing `overall` or `checks`, an array, plain text;
  - `not_ready` with no failing check.
- **Other cases:**
  - exit 2 → `.failed(.exit2)`;
  - unknown members are ignored;
  - a watch `environment` object decodes like the doctor report, and the `inconsistent` one is
    rejected.

### T009 — `ReadFailure`, `ReadResult`, `NextStepReport`, `EnvironmentReport` (2026-12-18)

- **`macos/NEOKit/Sources/NEOCore/AIDevReports.swift`:**
  - Keys are checked with `JSONSerialization`, so a key the contract marks absent must be truly
    absent.
  - An unknown outcome fails closed.
  - `firstCountingFailure` applies research E4.
- **`macos/NEOKit/Sources/NEOCore/EngineInputs.swift`:** `AgentRunStatus`, `AgentRunOutcome` and
  `EngineInputs`.
- `swift test --filter "NextStepReportTests|EnvironmentReportTests"`: 25 tests in 2 suites passed.

### T010 — `FeatureReads`, nine states, `StateDetail`, `changesAt`, new reasons (2026-12-18)

- **NEOCore:**
  - `ObservationResult.queried(featureID:, FeatureReads)`; `FeatureReads` defaults `next` and
    `environment` to nil.
  - `NEOState` has the nine cases (`CaseIterable`).
  - `StateDetail`, `NEOStatus.detail` and `NEOStatus.changesAt`.
  - `UnknownReason.nextStepUnreadable` and `.environmentUnreadable`.
  - `StateEngine` reads `reads.state`, with unchanged three-state behavior.
- **Callers migrated:**
  - `AIDevClient.observe`, `LiveUpdater`, and `StatusRefresher.retryLiveIfReportReturned` (its pattern
    now matches `reads.state`);
  - the tests: `StateEngineTests` (8), `LiveSessionTests` (1), `LiveUpdaterTests` (2),
    `AIDevClientTests` (5) and `StatusRefresherTests` (11). Each wraps its `QueryResult` in
    `FeatureReads(state:)`; no expected result changed.
- **Temporary bridge in the app:**
  - The six new states read and draw like Reposo in `StatusText.full` and `PlaceholderFace`.
  - The two new reasons read like `reason.unreadableOutput`.
  - The engine cannot produce any of them yet. Each bridge names the task that replaces it: T021,
    T022, T026, T027, T034, T036.
- **Verification:**
  - `swift format --in-place --recursive macos/`, then `swift format lint --strict --recursive
    macos/`: no findings.
  - `swift test --package-path macos/NEOKit`: 114 tests in 13 suites passed, and 83 tests in 6 suites
    passed.
  - `xcodebuild … build-for-testing`: TEST BUILD SUCCEEDED, with no compiler warnings from the
    project.
  - `xcodebuild … test`: TEST SUCCEEDED.
  - `scripts/check-architecture.sh`: "G8 architecture rules: OK".

## Phase 3: User Story 1 (the priority map)

### T011 — `StateEngineTests` rewritten as table-driven tests (2026-12-18)

- Written before the implementation. `swift build --build-tests` failed six times with
  `cannot convert value of type 'EngineInputs' to expected argument type 'ObservationResult'`.
- `now` is a fixed instant passed to every call; no test sleeps.
- **§1 Desconocida:**
  - every spec 001/002 reason;
  - a failed next step → `nextStepUnreadable`, for each of the four failures;
  - a failed environment → `environmentUnreadable`, for each of the four failures;
  - both failed → the next step's reason;
  - Desconocida wins over Preocupada, a pending approval and Esperando revisión.
- **§2 rows:**
  - Sugerente in draft, specified, planned and tasked, with the activity verbatim (a non-ASCII
    activity included);
  - implemented with `review` stays Esperando revisión;
  - five disagreements or non-`step_recommended` outcomes never suggest (E6);
  - Indispuesta names the first counting check; `codex-integration` alone gives Reposo;
  - Celebración lasts 10 s: still active 1 ms before its end, Reposo at exactly 10 s.
- **SC-001, every pairwise conflict:**
  - the seven triggers in every ordered pair that can hold together: 34 pairs (42 minus the 6
    with two agent runs, minus the 2 with `implemented` and `tasked` together);
  - each checks the winning state, `featureID`, `workflowState`, detail and `changesAt`.
- **Moments:**
  - all triggers at once → Preocupada, with `changesAt` from the hidden celebration;
  - the earliest active moment sets `changesAt`;
  - an ended moment leaves it nil.
- **Other:**
  - determinism: the same inputs give the same output;
  - end to end from the real files:
    - spec 001's nine v0.5.2 cases;
    - v0.7.0 state, next and doctor together, with each of the two doctor reports, for the seven
      states. Sugerente outranks Indispuesta; Reposo becomes Indispuesta naming
      "Current Git Repository".

### T012 — `StateEngine.status(for: EngineInputs)` (2026-12-18)

- `macos/NEOKit/Sources/NEOCore/StateEngine.swift` follows contracts/state-map.md in order.
  `changesAt` is computed apart from the winning state. `momentDuration` is 10 s.
- The old `status(for: ObservationResult)` was removed.
  - `StatusRefresher` now calls it with `EngineInputs(observation:, now: .now)`, so `approvedAt` is
    nil and `agentRun` is `.none` until T033.
  - `LiveSessionTests` was migrated to the new call.
- **Verification:**
  - `swift format --in-place`, then `swift format lint --strict --recursive macos/`: no findings.
  - `swift test --package-path macos/NEOKit`: 129 tests in 13 suites passed, and 83 tests in 6
    suites passed.
  - `xcodebuild … test`: TEST SUCCEEDED.
  - `scripts/check-architecture.sh`: "G8 architecture rules: OK".

## Phase 4: User Story 2 (Sugerente)

### T013 and T014 — watch members and session tests (2026-12-18)

- Written before the implementation; `swift build --build-tests` failed on the missing
  `WatchFeature`, `nextStepChanged` and `LiveSession.next`/`environment`.
- `WatchEventTests`: snapshot `next` and `environment` decode for v0.5.2 and v0.7.0; `next_step_changed`
  decodes; `next-malformed` and six malformed lines are rejected; a snapshot feature without `next`, or
  a snapshot without `environment`, is rejected; every existing real and synthetic snapshot still
  decodes; an empty snapshot decodes.
- `LiveSessionTests`: `snapshotReads`, `nextStepChanged`, `otherFeatureNext` (another feature's
  `next_step_changed` → nothing), `addedRemovedNext`, `resyncReplaces`. `approvalLive` now also allows
  the `.state(approved)` that v0.5.2's `next_step_changed` adds, and checks
  `next == workflowTerminal(approved)`.

### T015 — `WatchEvent` and `LiveSession` (2026-12-18)

- `WatchFeature(state, next)`; `.snapshot(features:environment:)`, `.featureAdded(feature:_:)`,
  `.nextStepChanged(feature:next:)`. A missing or malformed `next` or `environment` rejects the line.
- `LiveSession` keeps `state`, `next` and `environment`; `next_step_changed` for the observed feature
  republishes the current state.
- `swift test --filter "WatchEventTests|LiveSessionTests|FixturesTests"`: 46 tests passed.

### T016 — client reads tests (2026-12-18)

- New suite `AIDevClientNextDoctorTests` and an updated `report` helper in `AIDevClientTests`. Before
  T017, `swift build --build-tests` failed with `type 'AIDevClient' has no member 'nextRead'` and
  `'environmentRead'`.
- Covered: argv order `version`, `workflow state … -- <id>`, `workflow next --format json -- <id>`,
  `doctor --format json`; `usage-whitespace-id` and `no-such-feature` skip both reads;
  `state-invalid` still reads both; `workflow next` exit 2 → `.failed(.exit2)`, unreadable output and
  a mismatched id → `.failed(.unreadable)`; doctor exit 2 → `.failed(.exit2)`, the synthetic
  `inconsistent` case → `.failed(.unreadable)`; every `ProcessResult` maps to its `ReadFailure`
  (`timedOut`, `launchFailed`, `outputTooLarge` → `unreadable`, exit 2, exit 7 → `unreadable`).
- Three spec 002 expectations changed because each refresh now runs four commands: `queryArgv`,
  `optionLikeID` (last three runs) and `versionCached` (6 → 14 runs).

### T017 — reads in `AIDevClient.observe` (2026-12-18)

- After a state report, `observe` runs `workflow next` and `doctor` with the same runner, timeout,
  output cap, directory and environment; `nextRead` and `environmentRead` interpret the results and
  log failures. No new process path, no shell.

### T018 and T019 — live observations (2026-12-18)

- `LiveUpdaterTests.nextStepChanged` with the synthetic `next-step-changed` case: three observations,
  the first with activity `plan`, the last with `tasks` in `planned`, and a ready environment. It
  failed before T019 (no `next`, no environment).
- `LiveUpdater` builds `FeatureReads(state:next:environment:)` from the session. Spec 002's tests
  compare only the workflow state through the collector's `stateOnly` view; `raw` keeps all of it.

### T020 and T021 — app model and texts (2026-12-18)

- Tests first: `StatusRefresherTests.pollSuggesting` and `liveSuggesting`, a Sugerente status in
  `NEOViewModelTests.statuses`, `StatusTextTests.suggesting`, `AccessibilityTests.suggestingValue`.
  Before T021, `xcodebuild test` failed in `StatusTextTests/suggesting()` and
  `AccessibilityTests/suggestingValue()`; the two refresher tests already passed, because phase 3
  connected the engine to `StatusRefresher`.
- `EngineInputs(observation:now:)` (`approvedAt: nil`, `agentRun: .none`) was already built in
  `StatusRefresher` in phase 3 (T012).
- New key `status.suggesting`: en "%1$@ — next step: %2$@", es "%1$@ — siguiente paso: %2$@". The
  activity goes through `PlainText.singleLine` (a newline becomes a space).

### T022 — Sugerente placeholder face (2026-12-18)

- New test `PlaceholderFaceTests.distinct` draws each shown face (idle, awaitingReview, unknown,
  suggesting) white on black, converts it to 8-bit grayscale and requires every pair to differ in more
  than 2 % of the pixels. Before the drawing it failed with "`.idle and .suggesting look the same`"
  (0 differing pixels).
- Face: open eyes, a raised eyebrow over the right eye, a half smile and an arrow pointing right.
- Grayscale images, written by the test with `TEST_RUNNER_NEO_FACE_EVIDENCE_DIR`:
  [idle](evidence/face-idle-gray.png), [awaiting review](evidence/face-awaitingReview-gray.png),
  [unknown](evidence/face-unknown-gray.png), [suggesting](evidence/face-suggesting-gray.png).
- These are renderings of `PlaceholderFace` at 96 × 96 px, not a capture of the running app over the
  notch. That check stays with the manual checks of phase 8.

### Phase 4 gates (2026-12-18)

- `swift format --in-place`, then `swift format lint --strict --recursive macos/`: no findings.
- `swift test --package-path macos/NEOKit`: 140 tests in 13 suites passed, and 90 tests in 7 suites
  passed.
- `xcodebuild … test`: TEST SUCCEEDED.
- `scripts/check-architecture.sh`: "G8 architecture rules: OK"; `scripts/test-architecture-gate.sh`:
  "G8 self-test: OK".

## Phase 5: User Story 3 (Indispuesta)

### T023 — `environment_changed` tests (2026-12-18)

- Written before the implementation; `swift build --build-tests` failed four times with
  `type 'WatchEvent.Kind' has no member 'environmentChanged'`.
- `WatchEventTests.environmentChanged`: in the synthetic `environment-changed` case, line 2 decodes to
  a not-ready environment whose first counting failure is `git-tool` ("Git"), and line 3 to one with
  none.
- `WatchEventTests.malformedEnvironmentChanged`: four lines rejected (no `environment`, a string, a
  ready environment without checks, a ready environment with a failing check).
- `LiveSessionTests.environmentChanged`: approved, then the environment is replaced twice, each time
  republishing `approved`. `environmentChangedUnknownFeature`: the environment is the project's, so it
  is replaced even while the observed feature is unknown, and `featureUnknown` is republished.

### T024 — `environment_changed` in `WatchEvent` and `LiveSession` (2026-12-18)

- New kind `.environmentChanged(environment:)`, read from `data.environment` with `doctor`'s rules;
  `data.checks` is not read. `LiveSession` replaces its environment and republishes the current state.
- `swift test --package-path macos/NEOKit`: 144 tests in 13 suites passed, and 90 tests in 7 suites
  passed.

### T025 — Indispuesta flow and text tests (2026-12-18)

- `LiveUpdaterTests.environmentChanged`: the engine applied to the three live observations gives
  Reposo, Indispuesta with `.unwell(checkName: "Git")`, then Reposo.
- `StatusRefresherTests`:
  - `codexOnlyPoll`: the real v0.7.0 `codex-integration-only` doctor output → Reposo (SC-004);
  - `bothIntegrationsPoll`: the synthetic `both-integrations-fail` case → Indispuesta naming its first
    counting failure;
  - `doctorExit2Poll`: `.failed(.exit2)` → Desconocida `.environmentUnreadable`.
- `StatusTextTests.unwell` and the two new reasons in `reasons`; `AccessibilityTests.unwellValue`
  (English and Spanish); an Indispuesta status and the two reasons in `NEOViewModelTests.statuses`.
- Before T026, `xcodebuild test` failed in `StatusTextTests/reasons()`, `StatusTextTests/unwell()`
  and `AccessibilityTests/unwellValue()`. The live updater and refresher tests already passed, because
  phase 4 carried the environment through `LiveUpdater` and `AIDevClient`, and phase 3 connected the
  engine to `StatusRefresher`.

### T026 — texts (2026-12-18)

- No wiring change was needed in `LiveUpdater.swift` or `StatusRefresher.swift` (see T025).
- New keys in `Localizable.xcstrings`:
  - `status.unwell`: en "%1$@ — environment check failing: %2$@", es "%1$@ — falla una comprobación
    del entorno: %2$@". The check's `name` goes through `PlainText.singleLine`.
  - `reason.nextStepUnreadable`: en "Could not read the next step from ai-dev", es "No se pudo leer el
    siguiente paso de ai-dev".
  - `reason.environmentUnreadable`: en "Could not read the environment check from ai-dev", es "No se
    pudo leer la comprobación del entorno de ai-dev".

### T027 — Indispuesta placeholder face (2026-12-18)

- `PlaceholderFaceTests.shownStates` gained `.unwell`. Before the drawing it failed with
  "`.idle and .unwell look the same`".
- Face: lids sloping down to the outside over half-closed eyes, and a wavy mouth.
- [unwell](evidence/face-unwell-gray.png), written by the test like the other four. These are
  renderings, not captures of the running app (see T022).

### Phase 5 gates (2026-12-18)

- `swift format --in-place`, then `swift format lint --strict --recursive macos/`: no findings.
- `swift test --package-path macos/NEOKit`: 144 tests in 13 suites passed, and 91 tests in 7 suites
  passed.
- `xcodebuild … test`: TEST SUCCEEDED.
- `scripts/check-architecture.sh`: "G8 architecture rules: OK"; `scripts/test-architecture-gate.sh`:
  "G8 self-test: OK".

## Phase 6: User Story 4 (Celebración)

### T028 — `human_gate` and approval tests (2026-12-18)

- Written before the implementation; `swift build --build-tests` failed six times with
  `cannot find 'HumanGateDecision' in scope`.
- `WatchEventTests.humanGate`: the real v0.5.2 `approval-live` change → `.approval`;
  `approval-without-gate` → none; `approval-abandonment` → `.abandonment`.
- `humanGateValues`: absent, null, `approval`, `abandonment`, an unknown decision (kept as `.other`).
- `malformedHumanGate`: `{}`, a numeric `decision`, a string and an array reject the line.
- `LiveSessionTests.recordedApprovalOnly`: only a change of the observed feature to `approved` with an
  `approval` gate reports it. Another feature, no gate, an abandonment, an unknown decision, and an
  approval gate on a change to `tasked` do not.
- `noApprovalFromFullStates`: never from a snapshot, `feature_added` or the snapshot after a resync.
- `approvalLive` now expects the approval step to carry `recordedApproval: true` and the
  `next_step_changed` after it not to.

### T029 — implementation (2026-12-18)

- `HumanGateDecision` (`approval`, `abandonment`, `other`); `workflowStateChanged` gained
  `humanGate`. Only `decision` is read.
- `LiveStep.state(_:recordedApproval:)`, false by default.
- `swift test --package-path macos/NEOKit`: 148 tests in 13 suites passed, and 91 tests in 7 suites
  passed.

### T030 and T031 — `LiveUpdate.recordedApproval` (2026-12-18)

- `LiveUpdaterTests.recordedApproval`: with `approval-live`, exactly one `.recordedApproval("implemented")`,
  followed by the approved observation. `noRecordedApproval`: none for `approval-without-gate` and
  `approval-abandonment`. Before T031 the build failed with
  `type 'LiveUpdate' has no member 'recordedApproval'`.
- Spec 002's `approvalLive` expectation now includes the marker before the approved observation.
- `swift test --package-path macos/NEOKit`: 148 and 93 tests passed.

### T032 — moment tests (2026-12-18)

- An injected clock (`TestClock`) and sleeper (`FakeSleeper`, which records each requested instant
  and suspends until fired or cancelled), so no test waits 10 s.
- `StatusRefresherTests`:
  - `celebrates`: Celebración with `changesAt` = approval + 10 s; one wake requested; after it fires
    at + 10 s NEO publishes Reposo and no wake is left.
  - `otherTargetApproval`: ignored, no wake.
  - `targetChangeClears`: after `updateTarget`, the poll publishes Reposo with no `changesAt`.
  - `higherStateWins`: Esperando revisión at + 3 s keeps `changesAt`; Celebración again at + 5 s;
    Reposo at + 12 s, with no wake left and every wake asked for the same end.
  - `pollNeverCelebrates`.
  - `secondApprovalRestarts`: a second approval at + 6 s moves `changesAt` to + 16 s, with one wake.
  - `sleepPastMoment` (spec edge case *Sleep*): a wake event at + 15 s polls, publishes Reposo and
    leaves no wake.
- `StatusTextTests.celebrating`, `AccessibilityTests.celebratingValue`, and a Celebración status in
  `NEOViewModelTests.statuses`.
- Before T033, `xcodebuild build-for-testing` failed with `switch must be exhaustive` (the new
  `LiveUpdate` case) and the missing `now:`/`sleep:` parameters.

### T033 — `StatusRefresher` (2026-12-18)

- New `now` and `sleep` parameters, defaulting to `ContinuousClock.now` and
  `Task.sleep(until:clock: .continuous)`; the composition root is unchanged.
- `approvedAt` is set on `.recordedApproval` for the current target's feature id and cleared by
  `updateTarget`.
- Every engine run (poll, live observation, moment end) goes through `evaluate`. It keeps the last
  observation, passes `approvedAt` and `now()`, publishes, and replaces the single `momentWake`. The
  wake sleeps until `changesAt` and re-runs the engine on the last observation; a nil `changesAt`
  leaves no wake. `stop()` cancels it.
- After T033, every moment test passed; only the two Celebración text tests failed until T034.
- `StatusRefresherTests` passed five runs in a row with `test-without-building`.

### T034 — Celebración text and face (2026-12-18)

- New key `status.celebrating`: en "%@ — approved by a person", es "%@ — aprobada por una persona".
- `PlaceholderFaceTests.shownStates` gained `.celebrating`. Before the drawing it failed with
  "`.idle and .celebrating look the same`".
- Face: closed happy eyes (upward arcs), a wide filled smile, and two sparks. Static.
- [celebrating](evidence/face-celebrating-gray.png), written by the test like the others. These are
  renderings, not captures of the running app (see T022).

### Phase 6 gates (2026-12-18)

- `swift format --in-place`, then `swift format lint --strict --recursive macos/`: no findings.
- `swift test --package-path macos/NEOKit`: 148 tests in 13 suites passed, and 93 tests in 7 suites
  passed.
- `xcodebuild … test`: TEST SUCCEEDED.
- `scripts/check-architecture.sh`: "G8 architecture rules: OK"; `scripts/test-architecture-gate.sh`:
  "G8 self-test: OK".

## Phase 7: User Story 5 (agent states, engine only)

### T035 — agent-state engine tests (2026-12-19)

- New tests in `StateEngineTests`:
  - `working`: `.running` → Trabajando; Sugerente wins over it; it wins over Indispuesta.
  - `worried` (for `.failed` and `.executionFailed`): Preocupada an hour after the end (not a moment),
    and over Esperando revisión, Indispuesta and an active celebration at once.
  - `satisfied`: Satisfecha with `changesAt` = end + 10 s; still active 1 ms before; Reposo at exactly
    10 s; never Celebración at 0, 3, 9, 10 or 60 s after (CLAUDE.md §3 rule 4).
- They passed at once: phase 3 (T012) already implemented the whole map, agent states included.
- To prove they test something, the engine was broken by hand in a working copy (`.running` → idle,
  Satisfecha → Celebración). `working`, `satisfied`, the pairwise test and the moment test failed.
  The file was then restored from a backup (`cmp` identical) and the suite passed again.

### T036 — labels, app input and ANP-24 note (2026-12-19)

- No engine change was needed (see T035).
- New keys `status.worried`, `status.working`, `status.satisfied` (en + es), used by `StatusText`:
  - "%@ — the agent run failed" / "%@ — falló la ejecución del agente";
  - "%@ — an agent is working" / "%@ — un agente está trabajando";
  - "%@ — the agent finished" / "%@ — el agente terminó".
- `StatusTextTests.agentStates` failed before the keys existed, for all three, and passed after.
- `StatusRefresher.engineInputs(for:)` now builds every engine input, with `agentRun: .none`.
  `StatusRefresherTests.agentRunAlwaysNone` checks it for a poll, an empty target and after a
  recorded approval. It was written together with that helper, so it never failed. It guards the
  behavior from now on; it did not drive it.
- No face and no path in the app reaches the three states. `PlaceholderFace` draws them like Reposo,
  with a comment that ANP-24 MUST give each a face distinguishable without color before the app can
  reach them (constitution V).

### Phase 7 gates (2026-12-19)

- `swift format --in-place`, then `swift format lint --strict --recursive macos/`: no findings.
- `swift test --package-path macos/NEOKit`: 151 tests in 13 suites passed, and 93 tests in 7 suites
  passed.
- `xcodebuild … test`: TEST SUCCEEDED.
- `scripts/check-architecture.sh`: "G8 architecture rules: OK"; `scripts/test-architecture-gate.sh`:
  "G8 self-test: OK".

## Phase 8: Polish and cross-cutting

### T037 — `CLAUDE.md` (2026-12-19)

- §4: latest ai-dev release v0.8.0 (checked with `git tag` in `~/Developer/ai-dev`), v0.7.0 installed
  here (`ai-dev version --format json`), fixtures in `v0.5.2/` and `v0.7.0/`.
- §5: the `suggesting` and `unwell` triggers from spec 004's *Clarifications*, the integration rule,
  and the agent states being engine-only until ANP-24.
- §12: the trigger question removed from the open decisions.
- Also §8: the line saying ai-dev is not installed on this Mac was no longer true and was replaced.
  This is outside T037's list; it is called out here.

### T038 — String Catalog (2026-12-19)

- `LocalizationCatalogTests`: 4 of 4 passed (`complete`, `manualPathKeys`, `modeKeys`,
  `sourceLanguage`).
- The eight new keys (`status.suggesting`, `status.unwell`, `status.celebrating`, `status.worried`,
  `status.working`, `status.satisfied`, `reason.nextStepUnreadable`, `reason.environmentUnreadable`)
  are `translated` in English and Spanish.

### T039 — `scripts/ci-gates.sh` (2026-12-19)

- Exit 0, "All gates passed": G1 format, G2 package build with 0 warnings, G3 package tests, G4 app
  build with 0 warnings, G5/G6 (no shell, no state-changing command, no network, no ai-dev files, no
  file watching), G8 architecture rules with its self-test (9 of 9 PASS), and G7 app tests.

### T040 — preparation (2026-12-19)

- Release build: `xcodebuild -configuration Release … build` into the session scratchpad
  (`m004-dd`): BUILD SUCCEEDED.
- Sample project (disposable, session scratchpad `m004-sample`): built by
  `scripts/capture-fixtures.sh --keep-project` with ai-dev v0.7.0, one feature per state. To make
  `doctor` meaningful, it is a git repository with a copy of this repository's `.specify/` and
  `.claude/skills/`. `doctor` then reports `not_ready` with only `codex-integration` failing, which
  the integration rule excuses.

### T040 — manual checks M18–M22 (2026-12-19)

Release build from the session scratchpad, ai-dev v0.7.0, the sample project described above. Claude
set NEO's target in its preferences (`observation.projectPath`, `observation.featureID`; the previous
values were exported first to the scratchpad, to restore at the end) and relaunched NEO for each
target with `osascript -e 'quit app "NEO"'`. Claude ran the `workflow approve` commands, with approver
`fixtures@example.invalid`, and the file changes in the sample project; the owner allowed this ("Sí,
lánzalos tú") and watched NEO. Times come from NEO's log (`/usr/bin/log show`, subsystem
`io.github.germanmunozs.neo`) and the end time of each command.

| Check | What was done | Result | Verdict |
|---|---|---|---|
| M18 Suggesting | Target `planned`, live. `workflow approve … planned tasked`. The first try was refused with `artifacts_missing` (no `tasks.md`); Claude copied `tasks.md` from the `tasked` feature and ran it again (end 00:37:36.456) | At launch: Sugerente. After the approval: Reposo at 00:37:36.653 and Sugerente at 00:37:36.654, 0.2 s after the command. The brief Reposo is research E6: the state arrived before the matching `next_step_changed`. `workflow next` then reported `step_recommended` `implement` | Pass from the log. The owner did not see this menu; the visible check is repeated in M23 |
| M19 Priority | Target `implemented`, live. Renamed `.specify/memory/constitution.md` (00:41:15) | `doctor` failed `constitution` and `codex-integration`; the revalidation republished at 00:42:08 as Esperando revisión, never Indispuesta | Pass |
| M20 Unwell, live | Target `approved`, live (Reposo). Renamed the constitution at 00:38:05.8, restored it at 00:40:01.0 | Indispuesta at 00:38:54.8 (49 s), Reposo at 00:40:54.8 (54 s), both within the 60 s `--environment-interval` plus 2 s. The owner confirmed the face and the menu "approved — falla una comprobación del entorno: Project Constitution" ("Sí, lo veo") | Pass |
| M21 Integration rule | (a) Sample project, only `codex-integration` failing: target `approved` at 00:37:54 and 00:40:54. (b) This repository, `004-state-engine` (draft), observed for 66 s | (a) Reposo, never Indispuesta. (b) Sugerente ("specify"), never Indispuesta. (b) alone does not prove the rule, since Sugerente outranks Indispuesta | Pass, by (a) |
| M22 Celebration | Target `implemented`, live. (a) `workflow approve … implemented approved`, end 00:46:31.512. (b) Committed, then `git checkout` of the record back to `implemented` and forward to `approved`. (c) `git checkout` back to `implemented`, then a manual edit of `state` to `approved` with no new approval entry | (a) Celebración at 00:46:31.704 (0.19 s); the moment wake fired at 00:46:42.042 and NEO published Reposo, about 10.3 s (10 s plus about 0.3 s of timer slack). (b) Celebración at 00:47:42.395 and Reposo at 00:47:52.582. A separate read-only `ai-dev watch` showed why: the restored record arrives with `human_gate` `decision: "approval"` (`decided_at` 2026-12-19T03:46:31Z, the approval of (a)). (c) Reposo at 00:48:30.908, no celebration | (a) and (c) Pass. (b) contradicted the expectation; the owner chose to accept the contract (spec *Clarifications*, 2026-12-19), and the wording was corrected in the spec, `quickstart.md` and `CLAUDE.md` §3.4. No code change |
| M23 Polling and accessibility | Live updates off through a test wrapper in the scratchpad (`m23/ai-dev`: `watch` exits 2 with "unknown command", everything else runs the real ai-dev v0.7.0), set as NEO's manual ai-dev path. Target `specified`, Claude copied `plan.md` into it and ran `workflow approve … specified planned` (end 00:52:17.2). VoiceOver read by the owner in Spanish (system language), then in English with `AppleLanguages` `en` set for NEO only (removed afterwards) | No `ai-dev watch` process at any time. Sugerente before ("specified — siguiente paso: plan"); the next poll at 00:52:36.3 (19 s, within 30 s) published Sugerente with "specified — siguiente paso: tasks". The owner confirmed the menu and VoiceOver ("Sí, lo veo"), and in English "specified — next step: tasks" ("Sí, lo lee así") | Pass. The grayscale face check is the rendered evidence of T022, T027 and T034 (`PlaceholderFaceTests`); no grayscale screenshot of the running app was taken |


### T042 — `/code-review` (2026-12-19)

- `/code-review high` over the working-tree diff of the branch (two passes).
- One important finding: `StatusRefresher` accepts a `.recordedApproval` by feature id only. After
  `updateTarget` clears `approvedAt`, an approval that the old watch process had already yielded can
  still arrive and set it, so a new project with the same feature id could celebrate an approval
  that nobody made in it. The window is the time between the target change and `live.setTarget`
  taking effect. Status: **fixed** on 2026-12-19 at the owner's request ("Sí, arréglalo").
- Fix: `LiveUpdate.recordedApproval(target:)` carries the target the watch process was started for
  (project and feature), and `StatusRefresher` records the instant only when it equals
  `settings.target`.
- Test first: `StatusRefresherTests.otherTargetApproval` gained the case "/q", "f" (same feature id,
  other project). With the new shape and the old feature-id comparison it failed (`xcodebuild test
  -only-testing:NEOTests/StatusRefresherTests`: TEST FAILED, the "/q" case); with the target
  comparison it passes. `LiveUpdaterTests.approvalLive` and `recordedApproval` now expect the harness
  target.
- After the fix: `swift format lint --strict` clean; `swift test` 151 tests in 13 suites + 93 tests
  in 7 suites passed; `xcodebuild test` TEST SUCCEEDED; `scripts/ci-gates.sh` "All gates passed".

### T041 — idle measurement (2026-12-19)

`scripts/measure-idle.sh`, 120 s warm-up, then 600 s sampled every 10 s. MacBookPro18,3 (Apple M1
Pro, 16 GB), macOS 27.3 (26C62). Release builds, observing the sample project's feature `specified`,
whose workflow state is `planned` since M18 (NEO shows Sugerente).

| Run | Build | NEO average CPU | NEO max interval CPU | NEO footprint | With children: average CPU, footprint, RSS |
|---|---|---|---|---|---|
| Polling (wrapper that rejects `watch`, as in M23; four ai-dev reads every 30 s) | before the T042 fix | 0.036 % | 0.200 % | 23.0 MB | 0.036 %, 23.0 MB, 68.2 MB |
| Live (`ai-dev watch` v0.7.0) | after the T042 fix | 0.012 % | 0.100 % | 15.0 MB | 0.037 %, 26.0 MB, 54.3 MB |

- SC-005 (CPU < 1 %, memory < 150 MB): **met** in both runs.
- Polling: the short-lived `ai-dev` reads are only counted when a sample catches one running, so the
  "with children" figure is a lower bound for them. During this run the T042 fix was built and the
  test suites ran on the same Mac; NEO's own figures are per process, but the load may have nudged them.
- The polling run used the build from before the T042 fix; the fix touches only the live path's
  approval update, not polling.
- After the live run Claude ended NEO with SIGTERM. As in spec 002 T036, AppKit does not run
  `applicationWillTerminate` then, so its `ai-dev watch` was left with parent 1; it exited on its own
  within about 20 s, once ai-dev found its output closed. NEO's preferences were then restored to
  their values from before the manual checks (`observation.projectPath` = the scratchpad
  `m10-project`, `observation.featureID` = `implemented`, no `aidev.manualPath`), and no NEO is left
  running, as before the checks.

## Merge and Jira (closeout)

- 2026-12-19: before the commit, Claude replaced the local path `/Users/<user>/.local/bin/ai-dev` with
  `~/.local/bin/ai-dev` in `fixtures/ai-dev/v0.7.0/README.md`, its `.es.md` and this file (public
  repository).
- 2026-12-19: #12 (`feature/004-state-engine`, head `7f5641b`) opened after the owner's "Sí, súbelo";
  CI run 50459217456 on `7f5641b` passed (`scripts/ci-gates.sh`, gates G1–G8). The owner merged it
  into `dev` as `3155ea5`.
- Jira, 2026-12-19: after "Sí, publícalos", comments on ANP-21 (10063), ANP-16 (10064) and ANP-17
  (10065). After the merge and "Ya lo fusioné, mueve ANP-21 a Done", ANP-21 moved to Done with a
  merge comment (10066). ANP-16 and ANP-17 stay open.
- Owner's approvals in this stretch: "Sí, arréglalo" (fix the T042 finding), "Sí, sigue con la
  medición en vivo", "Sí, súbelo", "Sí, publícalos", "Ya lo fusioné, mueve ANP-21 a Done" and
  "Sí, prepara el cierre de la spec 004" and "Sí, ábrelo" (open this closeout pull request).

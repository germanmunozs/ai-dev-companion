# Implementation Plan: State Engine with the Priority Map (macOS)

**Branch**: `feature/004-state-engine` | **Date**: 2026-12-18 | **Spec**: [spec.md](spec.md)

**Status**: Approved by the owner on 2026-12-18 ("Sí, apruebo").

**Input**: Feature specification from `specs/004-state-engine/spec.md`, approved by the owner on
2026-12-18 (ANP-21).

## Summary

NEO grows from three states to the nine-state priority map of ANP-21:

- **The engine.** It stays one pure function in `NEOCore`. It takes everything known about the chosen
  feature at one instant: the workflow state, the next step, the environment, the last recorded
  approval, the agent run and the current time. It returns the state, its detail and the instant the
  answer will change on its own.
- **Live updates.** The next step and the environment come from the watch snapshot and from
  `next_step_changed` and `environment_changed`.
- **Polling.** Without live updates, each 30-second poll also runs `ai-dev workflow next` and
  `ai-dev doctor`, both read-only.
- **Approvals.** A `workflow_state_changed` to `approved` whose `human_gate` decision is `approval`
  starts a 10-second Celebración. The observation service records the instant and wakes once when the
  moment ends.
- **What the user sees.** Three new placeholder faces (Sugerente, Indispuesta, Celebración), with
  labels, VoiceOver text and English and Spanish strings.
- **Fixtures.** New `workflow next` and `doctor` fixtures are captured from ai-dev v0.7.0 into
  `fixtures/ai-dev/v0.7.0/`.

Agent-run inputs (Preocupada, Trabajando, Satisfecha) exist in the engine and its tests only (owner's
decision "Engine only").

## Technical Context

**Language/Version**: Swift 6 (language mode 6, strict concurrency), Xcode 27.2 toolchain (CI runner
`xcode-27`).

**Primary Dependencies**: Foundation, Observation, SwiftUI and AppKit (views only, ADR-007). No new
dependency.

**Storage**: none new. The last approval instant lives in memory only and is never persisted.

**Testing**: Swift Testing in `NEOKit` (`NEOCoreTests`, `AIDevClientTests`) and in `NEOTests`, against
`fixtures/ai-dev/v0.5.2`, `fixtures/ai-dev/v0.7.0` and `fixtures/fake-ai-dev`.

**Target Platform**: macOS 14 or later, Apple Silicon and Intel.

**Project Type**: desktop agent app (menu-bar style, `LSUIElement`) with a local Swift package.

**Performance Goals**: a state change shows within 2 s of its watch event (SC-002, SC-003); a moment
lasts 10 ± 1 s.

**Constraints**:

- idle CPU below 1 % and memory below 150 MB, re-measured with live updates and with polling (SC-005);
- at most one wake per moment (FR-011);
- `doctor` runs only in polling mode, at most once per 30-second poll.

**Scale/Scope**: one project and one feature, as in specs 001 and 002.

**ai-dev facts checked for this plan** (research E1–E3):

- `workflow next` and `doctor` exist in every ai-dev NEO accepts. They shipped in v0.1.0, and
  `doctor` has had its eight check ids since v0.2.0. The minimum stays v0.4.0.
- v0.7.0 prints exactly the contract's shapes. The latest release is v0.8.0, which changes nothing
  NEO reads. The fixtures come from v0.7.0, as the owner chose.

## Constitution Check

*GATE: passed before Phase 0, re-checked after Phase 1.*

| Principle | How this plan meets it |
|---|---|
| I. Specification First | Spec 004 was approved on 2026-12-18 and covers ANP-21. Six owner decisions are recorded in its Clarifications. Tasks will follow approval of this plan. |
| II. ai-dev Owns Workflow State | Every input comes from `ai-dev … --format json` or `ai-dev watch`. Field names and outcomes come from the contracts (research E1–E3). A read that fails gives Desconocida (FR-003). Unknown members, outcomes, check ids and events are ignored, except that an unknown failing check still counts (spec edge cases). |
| III. Human Authority | Only a recorded `human_gate` with `decision: approval` celebrates (FR-007). `agent_succeeded` gives Satisfecha, never Celebración. NEO runs no state-changing command. |
| IV. Security and Privacy | `workflow next` and `doctor` run like `workflow state`: absolute path, exact argv, the feature id after `--`, no shell. Activity tokens and check names are shown with `PlainText.singleLine`. No network. |
| V. Native, Quiet and Accessible | The new faces are static placeholders, with no animation, so Reduce Motion is met by construction. Each has a text and VoiceOver label in English and Spanish. One wake per moment, and the idle budget is re-measured. |
| VI. Simplicity and YAGNI | Decoders are added to existing files. No new module and no dependency. Celebration is a static face; animation waits for ANP-12. |
| VII. Testable by Design | The engine stays pure and is tested against the fixtures. The fake ai-dev learns `workflow next` and `doctor`. Tests come before code in `tasks.md`. |
| VIII. AI-Assisted Engineering | Same flow as specs 001–003, with `/code-review` before the pull request. |

Result: no violation. The Complexity Tracking table below lists the additions.

## Project Structure

### Documentation (this feature)

```text
specs/004-state-engine/
├── spec.md
├── plan.md              # this file
├── research.md          # E1–E10
├── data-model.md        # EngineInputs, NextStepReport, EnvironmentReport, NEOStatus v2, moments
├── contracts/
│   ├── ai-dev-next-doctor-consumption.md   # how NEO reads workflow next, doctor and the new watch members
│   └── state-map.md                        # the priority map, reasons and faces (FR-001–FR-008, FR-012/013)
├── quickstart.md        # manual checks M18–M23 and how to run the automated ones
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
macos/NEOKit/Sources/NEOCore/
├── NEOStatus.swift        # NEOState with nine cases; StateDetail; NEOStatus.changesAt; new UnknownReasons
├── StateEngine.swift      # status(for: EngineInputs) with the priority map
├── EngineInputs.swift     # NEW: EngineInputs, AgentRunStatus, ReadResult
├── AIDevReports.swift     # + NextStepReport, EnvironmentReport (decode + validate)
├── WatchEvent.swift       # + next/environment in snapshot, next_step_changed, environment_changed, human_gate
├── LiveSession.swift      # tracks next and environment; reports a recorded approval
└── Observation.swift      # .queried carries FeatureReads (state, next, environment)
macos/NEOKit/Sources/AIDevClient/
├── AIDevClient.swift      # observe() also runs workflow next and doctor
└── LiveUpdater.swift      # yields FeatureReads and .recordedApproval
macos/NEO/
├── Model/StatusRefresher.swift   # keeps the approval instant, builds EngineInputs, one wake per moment
├── ViewModels/StatusText.swift   # texts for the new states and reasons
├── Views/NEOFaceView.swift       # three new placeholder faces
└── Localizable.xcstrings         # en + es strings
fixtures/ai-dev/v0.7.0/{workflow-next,doctor}/   # NEW, captured
fixtures/fake-ai-dev/ai-dev                       # + workflow next, doctor cases
fixtures/fake-ai-dev/synthetic/{watch,doctor}/    # + next_step_changed, environment_changed, both integrations failing
scripts/capture-fixtures.sh                       # + workflow next and doctor
CLAUDE.md                                         # §4 current release; §5 triggers for suggesting and unwell
```

**Structure Decision**: the existing monorepo layout (CLAUDE.md §7) and MVVM (ADR-007) stay. The
engine and decoders go in `NEOCore`, I/O in `AIDevClient`, and the time-keeping in the Model
(`StatusRefresher`), so the engine never reads a clock. Views only draw the new faces, and G8 keeps
checking that.

## Order of Work

1. **Fixtures first.**
   - Extend `scripts/capture-fixtures.sh` and capture from v0.7.0. `workflow next`: each state, plus
     `artifacts_inconsistent`, `feature_unknown`, `state_invalid` and a usage error. `doctor`: this
     repository's case (only `codex-integration` fails) and a case with several failures.
   - Add synthetic cases where a real one cannot be produced: all checks pass, and both integrations
     fail. Add watch cases for `next_step_changed`, `environment_changed` and an approval without
     `human_gate`.
2. **Decoders (tests first).** `NextStepReport` and `EnvironmentReport`, plus the new `WatchEvent`
   members, validated as `WorkflowStateReport` is: exit code, matching `feature_id`, and the
   required and absent keys of the contract tables.
3. **Engine (tests first).** `EngineInputs` → `NEOStatus` with the priority map, the integration rule,
   moments and `changesAt`. Table-driven tests over every combination of the fixture inputs (SC-001).
4. **Live session and updater.** Track `next` and `environment` per session; emit
   `.recordedApproval` for the observed feature; keep the existing sequence rules.
5. **Client polling.** `observe()` runs `workflow state`, then `workflow next` and `doctor` when the
   state is a report. The fake ai-dev learns both commands.
6. **Model.** `StatusRefresher` keeps the approval instant (only from live updates, and only for the
   current target), builds `EngineInputs`, and schedules one wake at `changesAt`. A target change
   clears the instant.
7. **Views and strings.** Three placeholder faces, texts and VoiceOver labels, in English and Spanish.
8. **Docs.** `CLAUDE.md` §4 current release (v0.7.0 installed, v0.8.0 latest) and §5 triggers.
   Update the fixture READMEs (en + es).
9. **Gates, manual checks, idle measurement, review.**

## Test Inventory

- **NEOCoreTests**:
  - `NextStepReportTests` and `EnvironmentReportTests` (every fixture, and every contract-table
    violation rejected);
  - `StateEngineTests` (rewritten: the priority map, each reason, the integration rule, moment
    boundaries at 9.9 s and 10 s, `changesAt`, Desconocida precedence);
  - `WatchEventTests` and `LiveSessionTests` (new members, approval detection, and no approval from a
    snapshot or from `human_gate` null or `abandonment`).
- **AIDevClientTests**:
  - `AIDevClientTests`: the three reads, the argv of each, and a failure of each read;
  - `LiveUpdaterTests`: `.recordedApproval` from the real `approval-live` fixture, none from
    `approval-without-gate`.
- **NEOTests**:
  - `StatusRefresherTests`: approval instant, a single wake, target change, polling never celebrates;
  - `NEOViewModelTests` and `AccessibilityTests`: the new states' labels;
  - `StatusTextTests`: English and Spanish, with untrusted text made plain.
- **Existing tests** that build `.queried(id, .report(...))` move to the new `FeatureReads` shape. The
  expected results stay the same.

## Quality Gates

| Gate | How it runs | Pass condition |
|---|---|---|
| G1 Format | `swift format lint --strict --recursive macos/` | No findings. |
| G2 Package build | `swift build --package-path macos/NEOKit --build-tests` | 0 warnings. |
| G3 Package tests | `swift test --package-path macos/NEOKit` | All pass. |
| G4 App build | `xcodebuild … build` | 0 warnings, 0 errors. |
| G5/G6 Greps | `ci-gates.sh` | No matches. `workflow next` and `doctor` are read-only, so the state-changing grep is unchanged. |
| G8 Architecture | `test-architecture-gate.sh`, `check-architecture.sh` | OK. |
| G7 App tests | `xcodebuild … test` | All pass. |
| Manual checks | M18–M23 (quickstart.md), recorded in `evidence.md` | All pass on the M1 Pro with ai-dev v0.7.0. |
| Idle | `scripts/measure-idle.sh`, live and polling | CPU < 1 %, memory < 150 MB (SC-005). |
| Review | `/code-review` before the pull request | Findings fixed or answered. |

## Risks

- **Polling cost.** `doctor` runs eight checks, some of which start tools (`git`, `specify`). It runs
  only in polling mode, once per 30 s. The idle measurement in polling mode decides; if it fails the
  budget, the plan comes back to the owner (for example, `doctor` every fourth poll).
- **Reads that disagree.** In a poll, `workflow next` can report a different `current_state` from the
  state read a moment earlier. NEO then ignores that next step for this poll (no suggestion), and the
  next poll or event fixes it (research E6).
- **Approval without live updates.** Polling never celebrates (spec US4 scenario 4). A user whose
  ai-dev cannot watch never sees Celebración. This is accepted by the spec.
- **Fixture version.** v0.7.0 is installed and v0.8.0 is the latest release. The contracts NEO reads
  did not change between them (research E2); the fixtures record their version in their folder name.

## Complexity Tracking

| Addition | Why it is needed | Simpler alternative rejected because |
|---|---|---|
| `EngineInputs` struct | The engine needs six inputs and must stay pure (FR-001). | More function parameters would spread through every caller and test. |
| `NEOStatus.changesAt` | One wake per moment without a clock in the engine (FR-011). | A repeating timer wakes more than once per moment and costs idle CPU. |
| `LiveUpdate.recordedApproval` | The instant must be taken in the Model, where the clock lives. | Taking it in `LiveUpdater` would put presentation timing in the client. |

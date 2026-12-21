# Implementation Plan: The Rest of the ai-dev Adapter and Its Shared Fixtures (macOS)

**Branch**: `feature/005-adapter-fixtures` | **Date**: 2026-12-20 | **Spec**: [spec.md](spec.md)

**Status**: Approved by the owner on 2026-12-20 ("Sí, apruebo").

**Input**: Feature specification from `specs/005-adapter-fixtures/spec.md`, approved by the owner on
2026-12-20 (macOS part of ANP-16 and ANP-17), with the correction "Añadir agent select" of the same
day.

## Summary

NEO learns to read, and to reject, every remaining ai-dev report that the panel and the actions will
need:
- the read-only `workflow guide`, `setup show`, `agents` and `agent select`;
- the state-changing `agent run`, `workflow approve` and `workflow abandon`.

**What it adds:**
- Real ai-dev v0.7.0 fixtures for each command and error case, captured by the extended script. No
  coding agent is started.
- Synthetic fixtures for what real ai-dev cannot produce on demand.
- Pure decoders in `NEOCore` that check outcome, exit code, members, schema version and echoes, and
  fail closed.
- Exit 2 from approve or abandon is "outcome unknown".

**What does not change:** NEO itself. No decoder is wired to the engine, the Model or a view. NEO
starts no new process, and the app gets no argument builder for these commands.

## Technical Context

**Language/Version**: Swift 6 (language mode 6, strict concurrency), Xcode 27.2 toolchain (CI runner
`xcode-27`).

**Primary Dependencies**: Foundation only in `NEOCore`. No new dependency.

**Storage**: none.

**Testing**: Swift Testing in `NEOKit` (`NEOCoreTests` for decoders; `AIDevClientTests` for the fake
ai-dev replay), against `fixtures/ai-dev/v0.7.0` and `fixtures/fake-ai-dev/synthetic`.

**Target Platform**: macOS 14 or later, Apple Silicon and Intel.

**Project Type**: desktop agent app with a local Swift package. This feature touches only the
package, the fixtures and the scripts.

**Performance Goals**: none new. The app's idle use cannot change, because no app code changes
(SC-005).

**Constraints**:
- The capture never starts a coding agent (research F6).
- No personal data in fixtures (SC-004).
- Gate G5 is unchanged (research F9).

**Scale/Scope**: seven ai-dev commands, about 45 real and 20 synthetic cases.

**ai-dev facts checked for this plan** (research F1–F7; probed against v0.7.0 on 2026-12-20):
- All seven commands exist since v0.4.0. v0.8.0 changes only the guide's options.
- The real shapes follow the contracts with two additions found by probing:
  - `workflow guide` follows 011 Amendment A2 (`source`, and `configuration_invalid` availability).
  - `setup show` reasons are `{code, value}` objects, which the contract's JSON does not document
    (research F3). **This is an ai-dev documentation gap for the owner**, who also owns ai-dev.

## Constitution Check

*GATE: passed before Phase 0, re-checked after Phase 1.*

| Principle | How this plan meets it |
|---|---|
| I. Specification First | Spec 005 was approved on 2026-12-20 and covers the macOS part of ANP-16 and ANP-17. Three owner decisions are in its Clarifications, including the correction about `agent select`, which was reported, not resolved silently. Tasks follow approval of this plan. |
| II. ai-dev Owns Workflow State | Every shape comes from ai-dev's contracts, checked against real output (research F2–F7). The decoders fail closed (contract file, common rules) and ignore unknown members. NEO reads no ai-dev file. The script's single hand-written `.ai-dev/agents.json` lives only in a throw-away project, to capture `configuration_invalid` (research F10). |
| III. Human Authority | NEO gains no way to run `agent run`, `workflow approve` or `workflow abandon` (research F9), and G5 keeps guarding it. Exit 2 from a gate is never read as applied or not applied (research F7). Celebration logic is untouched. |
| IV. Security and Privacy | No process is started by the app. ai-dev text stays verbatim plain text, and templates are never executed. Fixtures are checked for personal data (research F10). No network. |
| V. Native, Quiet and Accessible | No UI change; idle use is unchanged by construction. |
| VI. Simplicity and YAGNI | No new module or dependency, and no unused builders. Three decoder files follow the existing pattern. |
| VII. Testable by Design | Every case has a test. The fixtures are shared in `fixtures/` for the later Python adapter, and the fake ai-dev replays them. Tests come before code in `tasks.md`. |
| VIII. AI-Assisted Engineering | Same flow as specs 001–004, with `/code-review` before the pull request. |

Result: no violation, and nothing in Complexity Tracking.

## Project Structure

### Documentation (this feature)

```text
specs/005-adapter-fixtures/
├── spec.md
├── plan.md              # this file
├── research.md          # F1–F11
├── data-model.md        # GuideReport, SetupReport, AgentListing, RoleSelection, AgentRunResult, GateResult
├── contracts/
│   └── adapter-consumption.md   # what NEO requires and rejects for each command
├── quickstart.md        # automated checks, C1 capture reproduction, C2 no app change
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
macos/NEOKit/Sources/NEOCore/
├── GuideReport.swift        # NEW: workflow guide
├── SetupReport.swift        # NEW: setup show, agents, agent select
└── ActionReports.swift      # NEW: agent run, workflow approve and abandon (GateResult)
macos/NEOKit/Tests/NEOCoreTests/
├── GuideReportTests.swift   # NEW
├── SetupReportTests.swift   # NEW
├── ActionReportsTests.swift # NEW
└── Fixtures.swift           # + helpers for the new folders
macos/NEOKit/Tests/AIDevClientTests/
└── FakeAIDevReplayTests.swift  # NEW: the fake replays each new case byte for byte; argv checks
fixtures/ai-dev/v0.7.0/{workflow-guide,setup-show,agents,agent-select,agent-run,workflow-approve,workflow-abandon}/  # NEW, captured
fixtures/ai-dev/v0.7.0/README.md, README.es.md       # regenerated with the new sections
fixtures/fake-ai-dev/synthetic/{workflow-guide,setup-show,agents,agent-select,agent-run,workflow-approve}/  # NEW
fixtures/fake-ai-dev/synthetic/README.md, README.es.md
fixtures/fake-ai-dev/ai-dev                           # + the seven forms
fixtures/fake-ai-dev/README.md, README.es.md
scripts/capture-fixtures.sh                           # + the seven sections, the ~ path and the privacy check
CLAUDE.md                                             # §4 read-only list gains `agent select`
```

**Structure Decision**: decoders are pure and live in `NEOCore`, as in specs 001 and 004. Nothing
changes in `AIDevClient`'s sources, the app, its ViewModels or views, so G8 is unaffected.

## Order of Work

1. **Capture first.** Extend `scripts/capture-fixtures.sh` (research F10) and capture from
   v0.7.0. Each section checks its cases' exit codes and outcomes, as the `workflow next` section
   does.
2. **Synthetic cases.** Add them under `fixtures/fake-ai-dev/synthetic/`, one per FR-002 item, with
   READMEs in English and Spanish.
3. **Fake ai-dev (tests first).** A replay test per new form, then the fake's new branches, each
   selected by the exact argument list and an environment variable pointing at its case folder, as
   today.
4. **Decoders (tests first), in this order:**
   - `GuideReport`;
   - `SetupReport`, `AgentListing` and `RoleSelection`;
   - `AgentRunResult` and `GateResult`.

   Each suite is table-driven over every real and synthetic case of its command, and adds one
   mutated-object test per rule of the contract file.
5. **Docs.** Fixture READMEs (en + es). `CLAUDE.md` §4 adds `agent select` to the read-only list.
6. **Gates, C1, C2, review.**

## Test Inventory

- **`GuideReportTests`**:
  - every `workflow-guide` case;
  - `step_recommended` with each availability, including `configuration_invalid` without `agent`;
  - templates kept verbatim;
  - a wrong `schema_version`, a feature-id mismatch, an exit mismatch, and a missing `statement`.
- **`SetupReportTests`**:
  - `setup show` for all three outcomes, with the warning case;
  - reasons as `{code, value}` and `value` optional;
  - a wrong `command`; `source` present for `configuration_invalid`;
  - `agents` with eight agents and an unknown availability;
  - `agent select` for all five outcomes, a role echo mismatch, and `mapped_agent_id` on
    `role_selected`.
- **`ActionReportsTests`**:
  - `agent run` for its three outcomes and the agent-id echo;
  - `approve` and `abandon` for every outcome;
  - the reason rules and the decision/verb match;
  - **exit 2 gives `.outcomeUnknown` even with a valid `transition_applied` on standard output**.
- **`FakeAIDevReplayTests`**: each new case is replayed byte for byte. Every real case's `argv` puts
  the feature id or role after `--`, and passes no instruction to an available agent.
- **Existing tests**: unchanged, and must pass.

## Quality Gates

| Gate | How it runs | Pass condition |
|---|---|---|
| G1 Format | `swift format lint --strict --recursive macos/` | No findings. |
| G2 Package build | `swift build --package-path macos/NEOKit --build-tests` | 0 warnings. |
| G3 Package tests | `swift test --package-path macos/NEOKit` | All pass, including the new suites. |
| G4 App build | `xcodebuild … build` | 0 warnings, 0 errors. |
| G5/G6 Greps | `ci-gates.sh`, unchanged | No matches. The new sources contain no `"approve"`, `"abandon"` or `"agent"` literal (research F2, F9). |
| G8 Architecture | `test-architecture-gate.sh`, `check-architecture.sh` | OK; `NEOCore` imports only Foundation. |
| G7 App tests | `xcodebuild … test` | All pass, unchanged. |
| C1 Capture | quickstart C1 | Fixtures reproduce; privacy check clean. |
| C2 No app change | quickstart C2 | Same argv log as v0.2.0. |
| Idle | not run | No app code changes. The v0.2.0 measurement stands; the plan states this instead of re-measuring. |
| Review | `/code-review` before the pull request | Findings fixed or answered. |

## Risks

- **Machine-dependent capture.** "Agent unavailable" needs an agent that is not installed. The
  development Mac has four. On a Mac with all eight installed, the script stops with a clear message
  (research F6), and the committed fixtures stay valid.
- **Accidental agent launch.** This is the one dangerous mistake in the capture. The script never
  passes an instruction to an agent that `ai-dev agents` reports as available, and a replay test
  checks every committed `agent-run` argv.
- **Undocumented reason shape.** If ai-dev changes `{code, value}`, the decoder fails closed to
  unreadable. The gap is reported to the owner (research F3).
- **Synthetic drift.** Synthetic cases are hand-written from the contract. Each one names, in its
  README row, the contract line it follows.

## Complexity Tracking

None. No addition needs justification beyond the spec.

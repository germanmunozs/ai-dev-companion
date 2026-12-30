# Implementation Plan: Approve and Abandon from the Panel (macOS)

**Branch**: `feature/008-human-gates` | **Date**: 2026-12-27 | **Spec**: [spec.md](spec.md)

**Status**: Approved by the owner on 2026-12-27 ("Sí, apruebo").

**Input**: Feature specification from `specs/008-human-gates/spec.md`, approved by the owner on 2026-12-27 (ANP-25 and
ANP-26, macOS).

## Summary

The first feature of NEO that changes something: a person approves or abandons a feature from the panel.

- **One dialog**, in a window of its own, shows the exact command and follows the feature while it is open (research H1).
- **One value** is shown and run: `GateCommand` (H3). One Confirm, one process, no retry.
- **The result** claims only what ai-dev proves, and is followed by a newer reading (H4, H5).
- **The approver** comes from git, read without a shell, or from NEO's preferences (H7, H8).

## Technical Context

**Language/Version**: Swift 6 (language mode 6, strict concurrency), Xcode 27.2 toolchain (CI runner `xcode-27`).

**Primary Dependencies**: Foundation, AppKit, SwiftUI. No third-party dependency. External programs: ai-dev v0.4.0 or
later, and git, optional.

**Storage**: `UserDefaults`: `approver.byProject`.

**Testing**: Swift Testing with the fixtures of spec 005, the fake ai-dev and a fake git. Manual checks M40–M46.

**Target Platform**: macOS 14 or later, Apple Silicon and Intel.

**Project Type**: desktop agent app with a local Swift package.

**Performance Goals**: the dialog opens at once; git's answer fills in later, 3 s at most.

**Constraints**: idle CPU below 1 % and memory below 150 MB; nothing runs while the dialog is closed.

**Scale/Scope**: one project, one decision at a time; two ViewModels, two windows, one Model service.

No open question remains (research H1–H10).

## Constitution Check

*GATE: passed before Phase 0, re-checked after Phase 1.*

| Principle | How this plan meets it |
|---|---|
| I. Specification First | Spec 008 was approved on 2026-12-27. The owner's decisions are in its Clarifications. |
| II. ai-dev Owns Workflow State | Only `ai-dev workflow approve` and `abandon` write. NEO reads the state again through ai-dev. Unclear answers are "unknown". |
| III. Human Authority | Only in the panel; exact command; explicit Confirm (its button or ⌘Return); no proposed reason; no default Confirm. Gates check where it can be called from (H9). Celebration only for `approved`. |
| IV. Security and Privacy | Absolute paths and exact argument lists. Project text is one argument and shown quoted. The approver stays in NEO's preferences and out of its logs; the dialog says that ai-dev writes it in the project. |
| V. Native, Quiet and Accessible | Opens only at the user's request; the keyboard goes back. Keyboard and VoiceOver for everything, both languages. |
| VI. Simplicity and YAGNI | No dependency. A window instead of an alert is justified in H1. No history, retry or preferences window. |
| VII. Testable by Design | Command, verdict and celebration are pure. The fake ai-dev accepts only the exact arguments. |
| VIII. AI-Assisted Engineering | Same flow as specs 001–007, with `/code-review` before the pull request. Claude never confirms a real decision. |

Result: no violation.

## Requirements Replaced

| Earlier requirement | What changes |
|---|---|
| 001 FR-021 | The menu gains "Approver…". |
| 006 FR-017 | The panel offers two actions that change state, only through the dialog. |
| 005 research F9 | NEO can build and run both commands, in one place. 003 FR-014 stays: the menu cannot. |
| CLAUDE.md §3 and §4 | git is the only other program NEO runs, for one reading. |

## Project Structure

### Documentation (this feature)

```text
specs/008-human-gates/
├── spec.md, plan.md, research.md (H1–H10), data-model.md, quickstart.md
├── contracts/ui-surface.md             # rows, dialog, result, menu
├── checklists/requirements.md
└── tasks.md                            # /speckit-tasks
```

### Source Code (repository root)

```text
macos/NEOKit/Sources/NEOCore/
├── GateCommand.swift              # NEW: exact arguments and their display
├── GateRun.swift                  # NEW: verdict
├── ApprovalLog.swift              # NEW: one celebration per approval
└── WorkflowState, ActionReports, PlainText
macos/NEOKit/Sources/AIDevClient/
├── GitIdentity.swift              # NEW: finds git and reads user.email
└── AIDevClient.swift
macos/NEO/Model/
├── ApproverSettings.swift         # NEW: preferences and origin
├── DecisionService.swift          # NEW: run, celebrate, read again
└── StatusRefresher.swift
macos/NEO/ViewModels/
├── DecisionViewModel.swift        # NEW
├── ApproverViewModel.swift        # NEW
└── Ports, PanelViewModel, PanelRows, MenuViewModel, StatusText
macos/NEO/Views/
├── DialogWindowController.swift   # NEW: the window of both dialogs
├── DecisionView.swift             # NEW
└── ApproverView.swift             # NEW
macos/NEO/App/AppDelegate.swift, macos/NEO/Localizable.xcstrings
fixtures/fake-git/git              # NEW
scripts/ci-gates.sh, scripts/check-architecture.sh, scripts/test-architecture-gate.sh
CLAUDE.md, README(.es).md, CHANGELOG(.es).md
```

**Structure Decision**: ADR-007 as it is. The confirmation is decided in `DecisionViewModel`, never in a view.

## Order of Work

1. **Gates**: G5 narrowed and proved, `CLAUDE.md` updated, before any code can build the commands.
2. **Rules, tests first**: `next`, `GateCommand`, `GateRun`, `ApprovalLog`.
3. **Approver** (US3): git, preferences and source.
4. **Approve** (US1): client, service, dialog, panel row. **The keyboard and focus of the window are checked first (M46),
   because they are the least certain part. NEO can be tried here.**
5. **Abandon** (US2) and **unclear answers and changes** (US4).
6. **The approver's menu dialog** (US3).
7. **Docs**: `CLAUDE.md`, READMEs and changelogs in both languages.
8. **Gates, `/code-review` and its fixes, M40–M46, idle measurement**, in this order.

## Test Inventory

- **`NEOCoreTests`**: every state's next one; arguments equal to every `argv` of spec 005; missing texts; display of quotes,
  `$`, line breaks, direction characters and leading `-`; every row of the verdict table; approvals from both sources in
  both orders.
- **`AIDevClientTests`**: exact arguments and one run per call with the fake ai-dev, including `004-$(touch x)`; exit code 2,
  no answer, too much output, a signal, a missing file; warnings kept; every git case of H7, `/usr/bin/git` never chosen,
  `GIT_…` variables removed.
- **`NEOTests`**:
  - nothing runs before Confirm, in any way of closing; two quick Confirms run one command;
  - the state changes, becomes unreadable, or changes back while the dialog is open; another feature or project is chosen;
  - what is run equals what was shown; a changed approver is saved only on Confirm;
  - git answers late, after the user typed; the reading shown is newer than the run;
  - rows only for the chosen, readable, non-final feature; no menu intent or notification leads to a decision;
  - Return alone never confirms; Escape cancels; a second dialog on top; catalog complete in both languages.

## Quality Gates

| Gate | Command or evidence | Pass condition |
|---|---|---|
| G1–G8 | `scripts/ci-gates.sh` | All pass, 0 warnings, with the new G5. |
| Manual | M40–M46 in `evidence.md` | Each as quickstart.md says, or an exception approved by the owner. |
| Idle | `scripts/measure-idle.sh`, live and polling | SC-008. |
| Review | `/code-review` and `/security-review` | Findings and their resolution recorded. |

## Risks

| Risk | Answer |
|---|---|
| A confirmation by habit or accident | Return does nothing, focus never starts on Confirm, the command and both states are always visible. |
| Focus of a window opened from the panel, which does not activate NEO | Checked first (order of work, 4). NEO's other dialogs already activate it and give the keyboard back. |
| Without live updates the state shown can be up to 30 s old | A reading when the dialog opens. ai-dev checks the step again. When abandoning, the result shows the state ai-dev really left. |
| NEO is closed, or the Mac loses power, during a run | ai-dev replaces its record in one step. NEO shows what it reads next time. |
| The approver's email ends in a public repository | The dialog says that it is written in the project, and it can be changed there. |

## Complexity Tracking

Nothing to justify.

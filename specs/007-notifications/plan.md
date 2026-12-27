# Implementation Plan: Notifications (macOS)

**Branch**: `feature/007-notifications` | **Date**: 2026-12-26 | **Spec**: [spec.md](spec.md)

**Status**: Approved by the owner on 2026-12-26 ("Sí, apruebo").

**Input**: Feature specification from `specs/007-notifications/spec.md`, approved by the owner on 2026-12-26 (ANP-23,
macOS).

## Summary

NEO tells the user, through macOS, when a feature starts waiting for a review.

- **What it reads**: nothing new. It compares each reading of spec 006 with the previous one (research N4).
- **What it sends**: one local notification for what is new, without sound or buttons.
- **What the user controls**: on and off, and one hour of silence, from NEO's menu.
- **What a click does**: opens the panel, and gives the keyboard back when it closes (N2).

## Technical Context

**Language/Version**: Swift 6 (language mode 6, strict concurrency), Xcode 27.2 toolchain (CI runner `xcode-27`).

**Primary Dependencies**: Foundation, AppKit, SwiftUI, and `UserNotifications`, part of macOS, in one file only. No
third-party dependency.

**Storage**: `UserDefaults`: `notifications.enabled` and `notifications.silencedUntil`.

**Testing**: Swift Testing: `NEOCoreTests` for the rules, `NEOTests` with a fake notification center and clock. Tests
never touch the real Notification Center. Manual checks M33–M39.

**Target Platform**: macOS 14 or later, Apple Silicon and Intel.

**Project Type**: desktop agent app with a local Swift package.

**Performance Goals**: SC-001 (3 s live, 35 s polling).

**Constraints**: idle CPU below 1 % and memory below 150 MB; no timer added; the permission is asked only on request.

**Scale/Scope**: one project, up to 200 features; one new ViewModel, one adapter, three small pure types.

No open question remains (research N1–N10). The one that could stop the feature, whether macOS accepts NEO's local
signature, was answered on the owner's Mac.

## Constitution Check

*GATE: passed before Phase 0, re-checked after Phase 1.*

| Principle | How this plan meets it |
|---|---|
| I. Specification First | Spec 007 was approved on 2026-12-26 and covers ANP-23 for macOS. Four owner decisions are in its Clarifications. |
| II. ai-dev Owns Workflow State | No new command and no file. A failed reading notifies nothing. |
| III. Human Authority | Notifications have no buttons, and a gate checks it (N9). A click only opens the panel and chooses a feature. The text never says "approved". |
| IV. Security and Privacy | One permission, needed for this feature and asked only on request. Notifications are local. Project text is plain; the id and the project's path travel only inside the notification, on this Mac. |
| V. Native, Quiet and Accessible | Off by default, no sound, Focus respected, one hour of silence. The panel opens only by the user's click, and the keyboard goes back. |
| VI. Simplicity and YAGNI | No dependency, no timer, no preferences window. The agent rule without a source is the owner's decision. |
| VII. Testable by Design | What is new, silence, text and clicks are pure or behind protocols, with tests first. |
| VIII. AI-Assisted Engineering | Same flow as specs 001–006, with `/code-review` before the pull request. |

Result: no violation.

## Requirements Replaced

| Earlier requirement | What changes |
|---|---|
| 001 FR-021 | The menu gains the notifications group. |
| 006 FR-010, FR-021 | A click on a notification also opens the panel. Only then does macOS activate NEO; closing gives the keyboard back. |
| 006 FR-011 | The panel opens on Now, except from a notification about several features, which opens Features. |

## Project Structure

### Documentation (this feature)

```text
specs/007-notifications/
├── spec.md, plan.md, research.md (N1–N10), data-model.md, quickstart.md
├── contracts/ui-surface.md             # texts and menu
├── checklists/requirements.md
└── tasks.md                            # /speckit-tasks
```

### Source Code (repository root)

```text
macos/NEOKit/Sources/NEOCore/
├── ReviewWatch.swift              # NEW: what starts waiting
├── AgentRunWatch.swift            # NEW: failed runs, not connected
├── NotificationSubject.swift      # NEW: what a notification is about
└── Silence.swift                  # NEW: the quiet hour
macos/NEO/Model/
└── NotificationSettings.swift     # NEW: preferences
macos/NEO/ViewModels/
├── NotificationsViewModel.swift   # NEW
└── Ports, MenuViewModel, PanelViewModel, StatusText
macos/NEO/Views/
├── SystemNotifications.swift      # NEW: the only file that imports UserNotifications
├── KeyboardReturn.swift           # NEW: gives the keyboard back after a click
└── StatusMenu, NotchWindowController, PanelWindowController
macos/NEO/App/AppDelegate.swift, macos/NEO/Localizable.xcstrings
scripts/ci-gates.sh, scripts/check-architecture.sh, scripts/test-architecture-gate.sh
CLAUDE.md, README(.es).md, CHANGELOG(.es).md
```

**Structure Decision**: ADR-007 as it is. G8 gains A7, and A4 also names `NotificationSettings` and
`NotificationPreferences`. G5 also searches for notification buttons.

## Order of Work

1. **Rules, tests first**: `ReviewWatch`, `AgentRunWatch`, `Silence`, `NotificationSubject`.
2. **Gates**: A7, the G5 search and `CLAUDE.md` §3 rule 9 and §8, before the framework is used.
3. **Turn on and notify** (US1, US2): preferences, ViewModel, adapter, menu. **NEO can be tried here.**
4. **Click** (US3): panel on a tab, a click with NEO closed, the keyboard handed back.
5. **Silence** (US4).
6. **Docs**: `CLAUDE.md` §6; READMEs and changelogs in both languages.
7. **Gates, `/code-review` and its fixes, M33–M39, idle measurement**, in this order.

## Test Inventory

- **`NEOCoreTests`**: each row of the `ReviewWatch` table; random sequences of readings compared with a second, simple
  implementation (SC-002); one notice per failed run; silence at its limits and with a wrong clock; subjects that do not
  decode.
- **`NEOTests`**:
  - nothing sent at launch, on turning on, on resuming, after a failed reading or for another project;
  - one notification for several; order of sending and removing; permission asked only by `turnOn`;
  - every menu situation; a permission that changes while the menu is open;
  - every row of the click table, and a click before the first reading;
  - the keyboard goes back only when NEO is active;
  - hostile ids in the text; catalog complete in both languages.

## Quality Gates

| Gate | Command or evidence | Pass condition |
|---|---|---|
| G1–G8 | `scripts/ci-gates.sh` | All pass, 0 warnings, with A7 and the new G5 search. |
| Manual | M33–M39 in `evidence.md` | Each as quickstart.md says, or an exception approved by the owner. |
| Idle | `scripts/measure-idle.sh`, live and polling | SC-008. |
| Review | `/code-review` | Findings and their resolution recorded. |

## Risks

| Risk | Answer |
|---|---|
| macOS does not give the keyboard back to the previous app | Same method as NEO's dialogs, which works; checked first with the real panel (M36). Fallback in N2. |
| Two copies of NEO on the Mac: macOS may open the other one on a click | Only with development builds; quickstart.md uses an identifier of its own. |
| A signed release has another identity than the local build | macOS may ask for the permission again. Nothing is lost; noted for ANP-29. |

## Complexity Tracking

Nothing to justify.

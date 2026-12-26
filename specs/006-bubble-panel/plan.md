# Implementation Plan: Bubble and Panel (macOS)

**Branch**: `feature/006-bubble-panel` | **Date**: 2026-12-21 | **Spec**: [spec.md](spec.md)

**Status**: Approved by the owner on 2026-12-21 ("Sí, apruebo").

**Input**: Feature specification from `specs/006-bubble-panel/spec.md`, approved by the owner on 2026-12-21
(ANP-22, macOS).

## Summary

NEO stops looking at one feature and looks at the project.

- **What it reads**: one `ai-dev watch` for the whole project, or the same command with `--once` every 30 s.
  It replaces three commands per read (research P1).
- **What it decides**: the pure engine takes the whole project and the chosen feature, and follows FR-004's
  order.
- **What it shows**: a one-line bubble on hover, and a panel with four tabs, fully usable from the keyboard,
  that opens by click, menu or an optional global shortcut.
- **What it never does**: change anything in ai-dev or in a project.

## Technical Context

**Language/Version**: Swift 6 (language mode 6, strict concurrency), Xcode 27.2 toolchain (CI runner
`xcode-27`).

**Primary Dependencies**: Foundation, AppKit, SwiftUI. Carbon's `RegisterEventHotKey`, part of macOS, in one
file only. No third-party dependency.

**Storage**: `UserDefaults`: today's keys plus `panel.shortcut`.

**Testing**: Swift Testing: `NEOCoreTests`, `AIDevClientTests` with the fake ai-dev, and `NEOTests` with fake
services. Manual checks M24–M32 for windows, focus and VoiceOver.

**Target Platform**: macOS 14 or later, Apple Silicon and Intel.

**Project Type**: desktop agent app with a local Swift package.

**Performance Goals**: SC-002 (2 s), SC-003 (0.5 s bubble, 0.3 s panel), 200 features without a visible wait.

**Constraints**: idle CPU below 1 % and memory below 150 MB; no permission; no focus taken unless the user
opens the panel.

**Scale/Scope**: one project, up to 200 features; two new windows, three new ViewModels, one new Model class.

No open question remains (research P1–P11). Two points can only be confirmed on hardware, each with a
fallback already chosen: the keyboard hand-over (M24) and VoiceOver (M30).

## Constitution Check

*GATE: passed before Phase 0, re-checked after Phase 1.*

| Principle | How this plan meets it |
|---|---|
| I. Specification First | Spec 006 was approved on 2026-12-21 and covers ANP-22. Six owner decisions are in its Clarifications. What it changes in earlier specs is listed below. |
| II. ai-dev Owns Workflow State | Two published commands give everything (contracts/ai-dev-project-consumption.md). A broken line, exit code or schema gives Desconocida. NEO reads no ai-dev file. |
| III. Human Authority | No state-changing action exists: G5 is unchanged and still finds none. The shortcut can only send `toggle`. Celebración keeps CLAUDE.md §3 rule 4, now for any feature. |
| IV. Security and Privacy | Exact argument lists, ids only after `--`. Text goes through `PlainText`; a copied command is one line, so pasting cannot run it (P10). No permission: the shortcut function and the mouse monitor need none. `RegisterEventHotKey` is a public, documented interface (P9). |
| V. Native, Quiet and Accessible | Non-activating windows; the panel takes the keyboard only when opened by the user. Keyboard map, labels and non-color marks are in contracts/ui-surface.md. Idle use is measured again (SC-007). |
| VI. Simplicity and YAGNI | No dependency and no new module. The app loses three reads and two failure reasons. The panel's content exists only while it is open. |
| VII. Testable by Design | Engine, session, layout, key map, rows and shortcut rules are pure or behind protocols, with tests first. Only windows, focus and speech are manual. |
| VIII. AI-Assisted Engineering | Same flow as specs 001–005, with `/code-review` before the pull request. |

Result: no violation. `CLAUDE.md` rule 8 gets the exception the owner approved.

## Requirements Replaced

| Earlier requirement | What changes |
|---|---|
| 001 FR-006 | NEO may also take the keyboard while the panel the user opened is on screen. |
| 001 FR-010, FR-011 | The state comes from `watch --once`, not `workflow state`. The rest stays: no files, no shell, ids unchanged after `--`. |
| 001 FR-014; 004 FR-002, FR-003, FR-004 | The map covers the whole project, in 006 FR-004's order. |
| 001 FR-015 | Same moments, with the new read. |
| 001 FR-020 | Single line stays for the bubble, menu and rows; the panel may show several lines, still plain. |
| 001 FR-021, FR-022 | The menu gains the panel and the shortcut. An empty feature id no longer means that nothing is chosen. |
| 001 research R6 | A primary click opens the panel; so does the VoiceOver press. |
| 002 FR-001, FR-003, FR-011 | One live process per project, without `--feature`. Changing the feature does not restart it. |
| 002 FR-012 | An ai-dev without `watch` can no longer be polled (P1). |
| 004 FR-007 | A recorded approval of any feature celebrates; it is forgotten when the project changes. |
| 004 FR-009, FR-010 | Next step and environment come from the same read as the state. |

## Project Structure

### Documentation (this feature)

```text
specs/006-bubble-panel/
├── spec.md, plan.md, research.md (P1–P11), data-model.md, quickstart.md
├── contracts/
│   ├── ai-dev-project-consumption.md   # commands and what NEO accepts
│   ├── state-map.md                    # the priority map
│   └── ui-surface.md                   # texts, tabs, keys, menu, shortcut
├── checklists/requirements.md
└── tasks.md                            # /speckit-tasks
```

### Source Code (repository root)

```text
macos/NEOKit/Sources/NEOCore/
├── ProjectSnapshot.swift      # NEW: ProjectFeature, ArtifactStatus, ProjectSnapshot
├── ProjectSession.swift       # replaces LiveSession.swift
├── PanelLayout.swift          # NEW
├── PanelShortcut.swift        # NEW
├── WatchEvent, SetupReport, Observation, EngineInputs, StateEngine, NEOStatus, NotchLayout, PlainText
macos/NEOKit/Sources/AIDevClient/
├── AIDevClient.swift          # one read, plus the guide
└── LiveUpdater.swift          # by project
macos/NEO/Model/
├── GuideReader.swift          # NEW
├── ShortcutSettings.swift     # NEW
├── StatusRefresher, ObservationSnapshot
macos/NEO/ViewModels/
├── PanelViewModel.swift, PanelRows.swift   # NEW: state and keys; rows of each tab
├── BubbleViewModel.swift      # NEW
├── ShortcutViewModel.swift    # NEW
├── Ports, MenuViewModel, StatusText
macos/NEO/Views/
├── PanelWindow.swift, PanelWindowController.swift, PanelView.swift   # NEW
├── BubbleWindowController.swift   # NEW
├── PanelHotKey.swift          # NEW: the only file that imports Carbon
├── ShortcutDialog.swift       # NEW
├── NEOHostingView, NotchWindowController, StatusMenu, TargetDialogs, AppKitEffects
macos/NEO/App/AppDelegate.swift, macos/NEO/Localizable.xcstrings
fixtures/ai-dev/v0.7.0/watch/          # NEW cases: whole-project snapshots and a live run
fixtures/fake-ai-dev/                  # the two watch forms and synthetic cases
scripts/capture-fixtures.sh, scripts/check-architecture.sh, scripts/test-architecture-gate.sh
CLAUDE.md, README(.es).md, CHANGELOG(.es).md
```

**Structure Decision**: ADR-007 as it is. G8 gains two rules: A4 also names `GuideReader` and
`ShortcutSettings`, and a new **A6** allows `import Carbon` only in `Views/PanelHotKey.swift`. The gate's own
test proves both on a deliberate violation.

## Order of Work

1. **Hardware spike (M24)**: a throw-away panel, not kept in the repository, that answers the keyboard
   hand-over before anything is built on it. It needs the owner's Mac for about five minutes.
2. **Fixtures and fake**: capture whole-project snapshots; add the synthetic cases.
3. **Core, tests first**: snapshot and event decoding, session, engine, layout, shortcut, multi-line text.
4. **Client, tests first**: the one read, the guide, the live updater by project.
5. **App Model**: refresher, snapshot, guide reader. **At this point NEO watches the whole project (user
   story 1, without the bubble) and can be tried.**
6. **Bubble** (US1), then **panel with Now** (US2), **Features** (US3), **Agents and Environment** (US4).
7. **Shortcut and full keyboard pass** (US5).
8. **Docs**: CLAUDE.md §4, §5 and §8 (§3 rule 8 changes in step 7, before the function is used); READMEs and changelogs in both languages.
9. **Gates, M24–M32, idle measurement, `/code-review`.**

## Test Inventory

- **`NEOCoreTests`**: every real and synthetic snapshot; each mutated member rejects the line; session
  events, order by bytes, unknown id, gaps and resync; the full engine table with several features,
  naming and `others`, compared with the rules by a second, simple implementation in the test; layout at
  screen edges; shortcut rules; `multiline`.
- **`AIDevClientTests`**: exact argument lists; each row of the `--once` table; guide with ids such as
  `--help`; one process per project; no restart when the feature changes.
- **`NEOTests`**:
  - refresher: late results of another project, approval of another feature, no approval at launch;
  - guide reader: nothing read while hidden, re-read keys, dropped answers, failures;
  - rows of the four tabs for each fixture (SC-004), for 200 features and for hostile text (SC-008);
  - every key of the key map; bubble timing with an injected clock;
  - shortcut: a refused one keeps the previous one; restore at launch;
  - windows: style, level, who can become key; catalog complete in both languages.

## Quality Gates

| Gate | Command or evidence | Pass condition |
|---|---|---|
| G1 Format | `swift format lint --strict --recursive macos/` | No findings. |
| G2 Package build | `swift build --package-path macos/NEOKit --build-tests` | 0 warnings. |
| G3 Package tests | `swift test --package-path macos/NEOKit` | All pass. |
| G4 App build | `xcodebuild … build` | 0 warnings, 0 errors. |
| G5/G6 Greps | `ci-gates.sh` | No matches; patterns unchanged. |
| G8 Architecture | `test-architecture-gate.sh`, `check-architecture.sh` | OK, with A4 and A6 as above. |
| G7 App tests | `xcodebuild … test` | All pass. |
| Manual | M24–M32 in `evidence.md` | Each as quickstart.md says, or an exception approved by the owner. |
| Idle | `scripts/measure-idle.sh`, live and polling | SC-007. |
| Review | `/code-review` | Findings and their resolution recorded. |

## Risks

| Risk | Answer |
|---|---|
| The panel does not give the keyboard back over full-screen apps | Found first (step 1); fallback in research P6. |
| VoiceOver does not reach the panel | Same fallback when VoiceOver is on; if that fails too, it is reported to the owner before closing the spec, because FR-023 would not be met. |
| A conflict with a macOS shortcut is not reported | Cannot be detected with public interfaces; the dialog says so (P9). |
| `ai-dev watch` costs more for a whole project | Measured in SC-007; ai-dev, not NEO, watches the files. |

## Complexity Tracking

Nothing to justify.

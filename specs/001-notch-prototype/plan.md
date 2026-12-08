# Implementation Plan: NEO Notch Prototype (macOS)

**Branch**: `feature/001-notch-prototype` | **Date**: 2026-12-04 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/001-notch-prototype/spec.md` (approved 2026-12-04; FR-006
amended during planning with the owner's answer).

**Jira**: ANP-7, ANP-9 (macOS half), epic ANP-1.

**Status**: Approved for task breakdown on 2026-12-04 (owner's words: "Sí, apruebo"; declared,
unauthenticated assertion). Amended on 2026-12-05 with the `/speckit-analyze` remediation the owner
approved ("Sí, aplícalas"): Spanish strings in this feature, an app-target test bundle `NEOTests` (G7 now
applies), FR-012 reworded, and a static check for state-changing commands (G5). Amended again on
2026-12-05 after the second analysis pass ("Sí, aplícalas"): `NEOTests` also covers the menu's
contents, the accessibility attributes and the single-instance rule; fixture READMEs get Spanish copies.

## Summary

A macOS agent app, NEO, that draws a placeholder robot face in a black wing to the right of the notch
(or in a centered pill on displays without one), stays visible on every Space and over full-screen apps
without taking focus, and shows whether one chosen feature of one chosen project is *Waiting for review*,
*Idle* or *Unknown*, by running `ai-dev workflow state --format json -- <id>` every 30 seconds and on demand.

The decisions that drive *what* NEO shows (state engine, version check, notch geometry, plain-text
sanitization) live in a pure Swift package module (`NEOCore`), the ai-dev process handling in a second
module (`AIDevClient`), and the window, menu and drawing in a thin AppKit + SwiftUI app target. Real
ai-dev v0.5.2 outputs, captured into shared fixtures, and a fake ai-dev script drive the tests. Details
and alternatives: [research.md](research.md).

## Technical Context

**Language/Version**: Swift 6 language mode with strict concurrency (toolchain Swift 6.4, Xcode 27).
Package manifest `swift-tools-version: 6.0`.

**Primary Dependencies**: Apple frameworks only — Foundation, AppKit, SwiftUI, CoreGraphics
(`CGDisplayIsBuiltin`), Observation, `os` (Logger). No third-party packages.

**Storage**: `UserDefaults` (domain `io.github.germanmunozs.neo`): project path and feature id.

**Testing**: Swift Testing (`import Testing`) in `macos/NEOKit`, run with `swift test`; Swift Testing in
the app's unit-test bundle `NEOTests` (hosted by NEO.app), run with `xcodebuild … test`, for the app-target
logic that needs no hardware (status texts in both languages, preferences, refresh single-flight, menu
contents, accessibility attributes, single-instance rule);
manual hardware checks recorded in `evidence.md` per [quickstart.md](quickstart.md).

**Target Platform**: macOS 14 or later, Apple Silicon and Intel; developed on macOS 27.2 (Apple Silicon).

**Project Type**: desktop app (menu-bar-style agent app) + local Swift package.

**Performance Goals**: NEO visible within 2 s of launch and of any display change; status updated
within 30 s of a change, within 2 s of "Refresh Now" chosen while no query is running.

**Constraints**: no shell; no ai-dev file access; no network; no extra permissions; no App Sandbox,
Hardened Runtime on (`ENABLE_HARDENED_RUNTIME = YES`; Release ad-hoc builds carry the runtime flag,
Debug builds do not, see research R1 *Outcome (T071)*); ad-hoc signing ("Sign to Run Locally") until ANP-29; at most one ai-dev process at
a time, 10 s timeout, 1 MiB output cap; no animation in this feature. Idle budget (CPU < 1 %, memory
< 150 MB) is measured in ANP-10, not here, but nothing in this design runs between refreshes.

**Scale/Scope**: one project, one feature, three NEO states, one display at a time, two languages
(English, Spanish); about 20 source files plus tests.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-checked after Phase 1 design.*

| Principle | Status | How this plan complies |
|---|---|---|
| I. Specification First | Pass | Spec approved 2026-12-04; ANP-7/ANP-9 traced; planning-time decisions recorded in the spec's Clarifications and in research.md. |
| II. ai-dev Owns Workflow State | Pass | Only `version` and `workflow state` with `--format json` ([contract](contracts/ai-dev-consumption.md)); no file access beyond "does the folder exist"; fails closed to *Unknown*; minimum v0.4.0 checked. |
| III. Human Authority | Pass | Read-only feature; no state-changing command exists in the code (FR-017). Fixture approvals happen only in a throw-away directory with a reserved `.invalid` approver (R16). |
| IV. Security and Privacy | Pass | `Process` with absolute path and exact argv (R7); plain-text sanitization incl. bidi controls (R13); no network or permissions; preferences in the app's domain; logs redact paths (R19). |
| V. Native, Quiet, Accessible | Pass | AppKit + SwiftUI; non-activating panel, no Dock icon, click-through outside the shape; shape-based faces; VoiceOver element; String Catalog with English **and Spanish** for every string of this feature (amended 2026-12-05; the first check missed that FR-024 deferred Spanish). Reduce Motion is moot (no animation); there is no panel yet, so panel keyboard operation does not apply. |
| VI. Simplicity and YAGNI | Pass | No dependencies; only the three states the spec needs (`NEOState` grows in ANP-21); no preferences window, no watch client. Two package modules follow `CLAUDE.md` §6. The `NEOTests` bundle is a test target, not product infrastructure: the simplest way to test app-target logic without moving it into a third module. |
| VII. Testable by Design | Pass | Pure engine and layout tested against real fixtures; integration tests run the fake ai-dev through the real process runner; app-target logic that needs no hardware (status texts, preferences, refresh single-flight of FR-015, menu contents of FR-021, accessibility attributes of FR-019, single-instance rule of FR-009) tested in `NEOTests` (amended 2026-12-05, twice); behavior that needs the real window server or hardware (clicks, focus, Spaces, displays, VoiceOver speech, a second launch) has manual checks with evidence. |
| VIII. AI-Assisted Engineering | Pass | Claude Code implements from tasks.md; independent `/code-review` before the pull request, findings recorded. |

**Post-design re-check (after Phase 1)**: Pass. The design added no dependency, no extra module and no
ai-dev command beyond the two above; the one spec change (FR-006 wording) was approved by the owner.

**Re-check after `/speckit-analyze` (2026-12-05)**: the analysis found two conflicts the first check
missed — Spanish deferred against principle V, and app-target logic without automated tests against
principle VII. Both are resolved above with the owner's approval; all principles pass. A second pass
found two more: menu contents, accessibility attributes and the single-instance rule were testable but
only checked by hand (VII), and the fixture READMEs had no Spanish copy (public documentation rule).
Both resolved with the owner's approval the same day.

**G10 re-check against the finished code (T075, 2026-12-06)**, HEAD `cb51e5f` plus the Phase 7 documents:

| Principle | Status | Evidence in the code |
|---|---|---|
| I | Pass | Every task T001–T072 traced to the spec; deviations written back (T073, `evidence.md` *Deviations*). |
| II | Pass | `AIDevClient` runs only `version --format json` and `workflow state --format json -- <id>`; the only file-system checks are "does the project folder exist" and the locator's "is this a regular executable"; G5/G6 `grep`s find no ai-dev file path; M6 shows NEO changed nothing in a project. Every failure maps to *Unknown* (`AIDevClientTests`, M5). |
| III | Pass | No `approve`, `abandon` or `agent run` in `macos/` (G5 third `grep`); no action changes ai-dev state. |
| IV | Pass | `ProcessRunner` uses `Process` with `executableURL` and an argv array only, 10 s timeout, 1 MiB cap; no shell (G5); `PlainText` sanitizes project text; logs redact ids, paths and standard error (`.private`); no network API, no usage-description key, no sandbox, Hardened Runtime in Release (T071). |
| V | **Pass with approved exception** | Native stack, no Dock icon, non-activating panel, click-through (M3); shapes tell the states apart (M7, 3 of 3 in gray); English and Spanish catalog (`LocalizationCatalogTests`, M8); no animation. But the "text equivalent for screen readers" is not reachable: VoiceOver does not reach NEO (M8), so US4 scenario 3 and FR-019's VoiceOver part are not met. Exception approved by the owner on 2026-12-06 ("Sí, apruébala"; spec *Clarifications*, session 2026-12-06): accepted for the prototype, resolved in ANP-32. |
| VI | Pass | No third-party dependency; three states; no watch client, no preferences window. |
| VII | Pass | 45 + 31 package tests and 39 app tests; real fixtures and the fake ai-dev; hardware behavior covered by M1–M9 with evidence (M9 appearance and wallpaper steps still to run). |
| VIII | Pass | `/code-review` (high) ran on the branch (T074): 4 findings, 3 fixed with gates re-run, 1 (`--` before the feature id) waits for the owner because it changes the argv contract; recorded in `evidence.md` *Code review (T074)*. |

## Quality Gates

| Gate | How it is run or evidenced | Pass condition |
|---|---|---|
| G1 Format | `swift format lint --strict --recursive macos/` with the pinned `.swift-format` | no output, exit 0 |
| G2 Package build | `swift build --package-path macos/NEOKit` | succeeds, 0 warnings |
| G3 Package tests | `swift test --package-path macos/NEOKit` | all pass; every fixture case and every `UnknownReason` covered |
| G4 App build | `xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' build` | `** BUILD SUCCEEDED **`, 0 compiler warnings in the log |
| G5 No shell, no state-changing command | first and third commands below | no match |
| G6 No ai-dev files | second command below | no match |
| G7 App-target tests | `xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' test` | `** TEST SUCCEEDED **`; every `NEOStatus` text checked in English and Spanish; every String Catalog entry has both languages |
| G8 Hardware checks | M1–M9 of [quickstart.md](quickstart.md), recorded in `evidence.md` | every check meets its expected result, or an exception approved by the owner |
| G9 Independent review | `/code-review` on the branch diff | no unresolved correctness finding; findings and resolutions recorded |
| G10 Constitution | this section, re-checked in review | all principles pass |

Static checks for G5 and G6 (each must print nothing). The third one backs FR-017: NEO's code never
names a state-changing ai-dev command.

```bash
grep -rnE --exclude-dir=.build '/bin/(ba|z)?sh|zsh|osascript|NSAppleScript|"-c"' macos/
grep -rnE 'workflow-state\.json|\.ai-dev/' macos/NEO macos/NEOKit/Sources
grep -rnE '"(approve|abandon|agent)"' macos/NEO macos/NEOKit/Sources
```

## Project Structure

### Documentation (this feature)

```text
specs/001-notch-prototype/
├── spec.md              # approved specification
├── plan.md              # this file
├── research.md          # Phase 0 decisions (R1–R20)
├── data-model.md        # Phase 1 entities and state engine
├── quickstart.md        # Phase 1 validation guide
├── contracts/
│   ├── ai-dev-consumption.md
│   ├── fixtures-and-fake.md
│   └── ui-surface.md
├── checklists/requirements.md
├── evidence.md          # created during implementation: gate and manual check results
├── evidence/            # screenshots referenced from evidence.md
└── tasks.md             # Phase 2 (/speckit-tasks), not created by this command
```

### Source Code (repository root)

```text
.swift-format                         # pinned swift format configuration (R20)
scripts/
└── capture-fixtures.sh               # developer tool: real ai-dev → fixtures/ (R16)
fixtures/
├── ai-dev/v0.5.2/                    # real outputs (contract: fixtures-and-fake.md)
│   ├── README.md / README.es.md      # provenance, English and Spanish
│   ├── version/
│   └── workflow-state/<case>/
└── fake-ai-dev/
    ├── ai-dev                        # POSIX sh fake (R17)
    ├── README.md / README.es.md
    └── synthetic/                    # README.md / README.es.md, then <case>/
macos/
├── NEOKit/
│   ├── Package.swift                 # products: NEOCore, AIDevClient; platform macOS 14
│   ├── Sources/
│   │   ├── NEOCore/                  # pure: no I/O, Foundation only
│   │   │   ├── WorkflowState.swift
│   │   │   ├── SemanticVersion.swift
│   │   │   ├── AIDevReports.swift            # AIDevVersionReport, WorkflowStateReport decoding
│   │   │   ├── Observation.swift             # ObservationTarget, Observation
│   │   │   ├── NEOStatus.swift               # NEOState, UnknownReason, NEOStatus
│   │   │   ├── StateEngine.swift
│   │   │   ├── PlainText.swift
│   │   │   └── NotchLayout.swift             # ScreenDescriptor, Placement, layout function
│   │   └── AIDevClient/              # I/O: depends on NEOCore
│   │       ├── ProcessRunner.swift           # actor; argv-only Process, timeout, caps
│   │       ├── AIDevLocator.swift
│   │       └── AIDevClient.swift             # version cache, workflow state query → Observation
│   └── Tests/
│       ├── NEOCoreTests/             # engine vs fixtures, versions, plain text, layout
│       └── AIDevClientTests/         # fake ai-dev through ProcessRunner; locator; timeouts
├── NEO.xcodeproj/                    # hand-written (R1): app target NEO, test bundle NEOTests, shared scheme
├── NEO/                              # app target sources (synchronized folder)
│   ├── NEOApp.swift                  # entry point, AppDelegate, single instance
│   ├── NotchPanel.swift              # NSPanel configuration (R2)
│   ├── NotchWindowController.swift   # reads NSScreen → NotchLayout → frame; screen-change handling
│   ├── ScreenReader.swift            # NSScreen → ScreenDescriptor
│   ├── NEOFaceView.swift             # NEOFaceRenderer + PlaceholderFace (Canvas)
│   ├── StatusMenu.swift              # context menu, dialogs, focus restore
│   ├── StatusRefresher.swift         # single-flight refresh loop (R11), injectable observer
│   ├── ObservationSettings.swift     # UserDefaults keys (R14), injectable defaults
│   ├── StatusText.swift              # NEOStatus → localized text (English, Spanish)
│   └── Localizable.xcstrings         # English and Spanish
└── NEOTests/                         # unit-test bundle hosted by NEO.app (synchronized folder)
    ├── StatusTextTests.swift         # every NEOStatus in English and Spanish; truncation
    ├── ObservationSettingsTests.swift
    ├── StatusRefresherTests.swift    # single-flight and coalescing (FR-015)
    ├── StatusMenuTests.swift         # menu items, order, titles in both languages (FR-021)
    ├── AccessibilityTests.swift      # role, label, value of NEO's element (FR-019)
    ├── SingleInstanceTests.swift     # earlier launch wins, tie rule (FR-009)
    └── LocalizationCatalogTests.swift  # every catalog entry has English and Spanish
```

**Structure Decision**: The monorepo layout of `CLAUDE.md` §7, created only as far as this feature
needs: `macos/` (package + app), `fixtures/` and one script. `linux/` and `docs/` are not created yet.
Dependencies point inward: app → `AIDevClient` → `NEOCore`.

## Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Hand-written `project.pbxproj` rejected by Xcode | Medium | Validate early with `xcodebuild -list` and `build-for-testing` (app and test bundle); fallback: create the project in Xcode's UI with the same settings (R1). |
| Spanish texts read unnaturally | Low | Written by Claude, checked by the owner (a Spanish speaker) in M8; ANP-33 reviews the translation. |
| Window level not above full-screen apps or the hidden menu bar | Medium | Single constant to tune; checked in M1 (R2). |
| Auxiliary-area coordinates differ from the assumption | Medium | Conversion isolated and unit-tested; alignment checked on hardware in M1 (R3). |
| VoiceOver cannot reach a non-activating panel | Low | Checked in M8; fallback: expose the status through the menu only and record the limitation. **Happened** (M8, 2026-12-06): fallback applied, US4 scenario 3 not met, decision moved to ANP-32 (research R6 *Outcome*). |
| ai-dev release not installable (network, GitHub) | Low | Fixtures can be captured later; unit tests run on synthetic cases meanwhile, and the gap is reported. |

## Complexity Tracking

No constitution violations; nothing to justify.

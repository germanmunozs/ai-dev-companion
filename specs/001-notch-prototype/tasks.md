---

description: "Task list for feature 001: NEO Notch Prototype (macOS)"
---

# Tasks: NEO Notch Prototype (macOS)

**Input**: Design documents from `specs/001-notch-prototype/` — [spec.md](spec.md) (approved),
[plan.md](plan.md) (approved 2026-12-04), [research.md](research.md), [data-model.md](data-model.md),
[contracts/](contracts/), [quickstart.md](quickstart.md); governed by
`.specify/memory/constitution.md` v1.0.0.

**Jira**: ANP-7, ANP-9 (macOS half), epic ANP-1.

**Status**: Approved on 2026-12-04 (owner's words: "apruebo task y continúa /speckit-analyze"; declared,
unauthenticated assertion). Regenerated twice on 2026-12-05 with the `/speckit-analyze` remediations the
owner approved ("Sí, aplícalas", both times): Spanish strings, the `NEOTests` bundle (G7), FR-012
reworded, the FR-017 static check, tests for the menu, accessibility and single instance, Spanish copies
of the fixture READMEs, and minor fixes. The third pass found no critical issue; its four minor fixes
(the `updateTarget` test for FR-015, a safe dash example in T036, quickstart and CLAUDE.md wording) were
applied with the owner's approval on 2026-12-05 ("Sí, aplícalas").

**Tests**: Requested (constitution VII, plan G3 and G7, owner's instruction). Within each story, test tasks
come first and MUST fail for the expected reason before the implementation task that makes them pass.
Tests use Swift Testing (`import Testing`): package tests in `macos/NEOKit/Tests/` (`swift test`) and
app-target tests in `macos/NEOTests/` (`xcodebuild … test`). They read `fixtures/` and never run the real
`ai-dev` (integration tests run `fixtures/fake-ai-dev/ai-dev`).

**Evidence**: A task is marked `[X]` only with evidence (constitution, Development Workflow): the command
run and its result, or a manual check recorded in [evidence.md](evidence.md). Deviations from the design
are written back into the governing document in the same task.

**Owner gates**: Tasks marked **⚠️ OWNER** need the owner's explicit answer in chat before anything is
run; record the answer, with the owner's words and the date, in `evidence.md`.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: User story the task belongs to (US1–US4, from spec.md)
- Paths are relative to the repository root

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Package, Xcode project (app and test bundle) and evidence log exist and build empty.

- [X] T001 Create `specs/001-notch-prototype/evidence.md` with these sections: *Environment* (date, Mac model, macOS version, Xcode and Swift versions, ai-dev version); *Owner approvals* (date, question, owner's words); *Quality gates* (one row per G1–G10 of plan.md: command, date, result, short output excerpt); *Manual checks* (one row per M1–M9 of quickstart.md: steps run, expected, observed, pass/fail, screenshot path under `specs/001-notch-prototype/evidence/`); *Deviations* (what changed, which document was updated) — **Done 2026-12-05**: evidence.md created (see *Task log*)
- [X] T002 ⚠️ OWNER Ask the owner whether to commit the approved documents as the first commit on `main` and create branch `feature/001-notch-prototype` for this work; run no git command that writes until the owner asks for it; record the answer in `specs/001-notch-prototype/evidence.md` — **Done 2026-12-05**: owner's answer and outcome in evidence.md (*Owner approvals*, *Task log*)
- [X] T003 Create the directories of plan.md's structure: `macos/NEOKit/Sources/NEOCore/`, `macos/NEOKit/Sources/AIDevClient/`, `macos/NEOKit/Tests/NEOCoreTests/`, `macos/NEOKit/Tests/AIDevClientTests/`, `macos/NEO/`, `macos/NEOTests/`, `scripts/`, `fixtures/ai-dev/v0.5.2/`, `fixtures/fake-ai-dev/synthetic/`, `specs/001-notch-prototype/evidence/` — **Done 2026-12-05** (see evidence.md *Task log*)
- [X] T004 Write `macos/NEOKit/Package.swift`: `// swift-tools-version: 6.0`, name `NEOKit`, `platforms: [.macOS(.v14)]`, library products `NEOCore` and `AIDevClient`, targets `NEOCore` (no dependencies), `AIDevClient` (depends on `NEOCore`), Swift 6 language mode (the test targets `NEOCoreTests` and `AIDevClientTests` are declared by T011 and T036 with their first test file, because SwiftPM warns about a target without sources and G2 allows no warning; deviation of 2026-12-05); no package dependencies. Add one placeholder source file per target (`macos/NEOKit/Sources/NEOCore/NEOCore.swift`, `macos/NEOKit/Sources/AIDevClient/AIDevClient.swift`) so `swift build --package-path macos/NEOKit` succeeds; record the result — **Done 2026-12-05**: `swift build` exit 0, 0 warnings (evidence.md G2)
- [X] T005 [P] Pin the formatter configuration (R20): `swift format dump-configuration > .swift-format` at the repository root; run `swift format lint --strict --recursive macos/` and record the result — **Done 2026-12-05**: lint exit 0 after `swift format --in-place` (evidence.md G1)
- [X] T006 [P] Hand-write `macos/NEO.xcodeproj/project.pbxproj` and the shared scheme `macos/NEO.xcodeproj/xcshareddata/xcschemes/NEO.xcscheme` (R1): project `developmentRegion = en`, `knownRegions = (en, es, Base)`; macOS app target `NEO` whose sources are a file-system synchronized group for `macos/NEO/`; an `XCLocalSwiftPackageReference` to `NEOKit` with the products `NEOCore` and `AIDevClient` linked; build settings `PRODUCT_NAME = NEO`, `PRODUCT_BUNDLE_IDENTIFIER = io.github.germanmunozs.neo`, `INFOPLIST_KEY_CFBundleDisplayName = NEO`, `GENERATE_INFOPLIST_FILE = YES`, `INFOPLIST_KEY_LSUIElement = YES`, `MACOSX_DEPLOYMENT_TARGET = 14.0`, `SWIFT_VERSION = 6.0`, `SWIFT_STRICT_CONCURRENCY = complete`, `ENABLE_HARDENED_RUNTIME = YES`, no App Sandbox and no entitlements file, `CODE_SIGN_STYLE = Automatic` with `CODE_SIGN_IDENTITY = "-"` (Sign to Run Locally, no team), `SWIFT_EMIT_LOC_STRINGS = YES`, `LOCALIZATION_PREFERS_STRING_CATALOGS = YES`, standard architectures (Apple Silicon and Intel); unit-test bundle target `NEOTests` (synchronized group `macos/NEOTests/`, `PRODUCT_BUNDLE_IDENTIFIER = io.github.germanmunozs.neo.tests`, `TEST_HOST` and `BUNDLE_LOADER` set to NEO.app, same Swift settings, links `NEOCore`); the scheme builds `NEO` and runs `NEOTests` in its test action — **Done 2026-12-05** (see evidence.md *Task log*)
- [X] T007 Write a minimal `macos/NEO/NEOApp.swift` (`@main` entry with an `NSApplicationDelegate` that imports `NEOCore` and `AIDevClient` and does nothing else), then run `xcodebuild -list -project macos/NEO.xcodeproj` (lists targets `NEO` and `NEOTests` and scheme `NEO`), `xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' build` and `… build-for-testing`; if Xcode rejects the hand-written project, apply R1's fallback (create the project in Xcode's UI with the same settings), and record either outcome as a deviation in `specs/001-notch-prototype/research.md` R1 and `evidence.md` — **Done 2026-12-05**: hand-written project accepted, `build` and `build-for-testing` succeeded with 0 warnings, fallback not needed (evidence.md G4, *Task log*, *Deviations*)

**Checkpoint**: `swift build`, `swift format lint`, the Xcode build and `build-for-testing` succeed on
empty targets. US3's fixture tasks (T025–T029) can start now.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The status types every story shows, and the app shell every story runs in.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete (except T025–T029).

- [X] T008 Write `macos/NEOKit/Sources/NEOCore/NEOStatus.swift` (data-model.md) and delete the placeholder `NEOCore.swift`: `public enum NEOState: Sendable, Equatable { case awaitingReview, idle, unknown }`; `public enum UnknownReason: Sendable, Equatable` with exactly the cases `nothingChosen`, `projectFolderMissing`, `aiDevNotFound`, `aiDevTooOld(found: String)` (ai-dev's `version` string verbatim), `aiDevVersionUnreadable`, `featureUnknown(id: String)`, `stateInvalid(id: String)`, `aiDevFailed(exitCode: Int32)`, `unreadableOutput`, `timedOut`; `public struct NEOStatus: Sendable, Equatable` with `state: NEOState`, `featureID: String?`, `workflowState: String?` ("shown verbatim"), `reason: UnknownReason?`, plus a static `initial` = unknown with `nothingChosen`. No user-facing text in `NEOCore` (R15) — **Done 2026-12-05**: `swift build` exit 0, 0 warnings (evidence.md *Task log*)
- [X] T009 [P] Write `macos/NEOTests/SingleInstanceTests.swift` (tests first, R5, FR-009) for a pure decision function `SingleInstance.shouldQuit(own:others:)` over (launch date, process identifier) pairs: no other instance → stay; another launched earlier → quit; another launched later → stay; same instant → the higher process identifier quits, so exactly one of the two survives; a missing launch date counts as the latest — **Done 2026-12-05**: failed first as expected (`cannot find 'SingleInstance' in scope`, `xcodebuild test` exit 65), see evidence.md *Task log*
- [X] T010 Replace `macos/NEO/NEOApp.swift` with the app shell: `@main` `NSApplication` entry and `AppDelegate` (`@MainActor`); `SingleInstance.shouldQuit(own:others:)` (make T009 pass) applied at launch to `NSRunningApplication.runningApplications(withBundleIdentifier: "io.github.germanmunozs.neo")`, terminating at once when it says so (FR-009); `os.Logger` with subsystem `io.github.germanmunozs.neo` and category `app` (R19); no Dock icon comes from `LSUIElement` (T006), so no activation-policy call; when running as the test host of `NEOTests`, skip the single-instance check and the window; run `xcodebuild … build` and `xcodebuild … test` and record — **Done 2026-12-05**: `xcodebuild test` 9/9 passed, 0 warnings; two-launch smoke check (evidence.md G7, *Task log*)

**Checkpoint**: Foundation ready; US1 and US2 can start.

---

## Phase 3: User Story 1 - NEO lives in the notch (Priority: P1) 🎯 MVP

**Goal**: On a MacBook with a notch, NEO appears within 2 s in a black wing right of the notch, on every
Space and over full-screen apps, never takes focus and lets every click outside its shape through
(FR-001, FR-004, FR-006, FR-007, FR-008, FR-018).

**Independent Test**: Start NEO on a MacBook with a notch without ai-dev installed (it shows the *Unknown*
face); switch Spaces, open full-screen apps, click around NEO (quickstart M1, M3).

### Tests for User Story 1 ⚠️ write first, they must fail

- [X] T011 [P] [US1] Write `macos/NEOKit/Tests/NEOCoreTests/NotchLayoutTests.swift` for the notch wing (R3), and declare `.testTarget(name: "NEOCoreTests", dependencies: ["NEOCore"])` in `macos/NEOKit/Package.swift` (see T004), with descriptors of a 14-inch and a 16-inch MacBook (safe-area top, auxiliary top-left/right areas, frame at the origin and at a non-zero origin), asserting the data-model invariants verbatim: "exactly one placement; `windowFrame` lies inside the chosen screen's `frame`; in `notchWing` mode the window's left edge equals the notch's left edge, its top equals the screen's top, its height equals the notch height and nothing extends left of or below the notch"; the wing right of the notch is `1.25 × notch height` wide; `cornerRadius` is `notch height / 3`; `faceRect` lies inside the wing, right of the notch; a display counts as notched only when "`safeAreaInsets.top > 0` and both `auxiliaryTopLeftArea` and `auxiliaryTopRightArea` are present"; and one test pinning the conversion of auxiliary areas into the screen's coordinate space (R3, verified on hardware in M1/M2) — **Done 2026-12-05**: 6 tests (12 cases: 14- and 16-inch, origin and non-zero origin); before T012 `swift test` failed for the expected reason (`cannot find type 'ScreenDescriptor' in scope`); rectangles are `LayoutRect` (deviation, evidence.md)

### Implementation for User Story 1

- [X] T012 [US1] Implement `macos/NEOKit/Sources/NEOCore/NotchLayout.swift`: `ScreenDescriptor` (`id`, `frame`, `visibleFrame`, `safeAreaTop`, `auxiliaryTopLeft` optional rect, `auxiliaryTopRight` optional rect, `isBuiltin`, `isPrimary`, `menuBarFallbackHeight`), `Placement` (`screenID`, `mode` `notchWing`|`pill`, `windowFrame`, `cornerRadius`, `faceRect`) and `NotchLayout.placement(for: [ScreenDescriptor]) -> Placement?` for the notch wing; Foundation only, no AppKit; make T011 pass — **Done 2026-12-05**: `swift test` 6/6 passed (evidence.md G3); notch edges from the auxiliary areas' widths (R3 amendment); non-notched setups return `nil` until T021
- [X] T013 [P] [US1] Implement `macos/NEO/ScreenReader.swift`: `NSScreen` → `ScreenDescriptor` using only public API (FR-008): `safeAreaInsets.top`, `auxiliaryTopLeftArea`, `auxiliaryTopRightArea` (converted as pinned by T011), `isBuiltin` from `CGDisplayIsBuiltin` on `deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]`, `isPrimary` for `NSScreen.screens.first`, `menuBarFallbackHeight = NSStatusBar.system.thickness` — **Done 2026-12-05**: also describes every screen in order with `isPrimary` for the first (T022's wording), since it costs nothing; auxiliary areas passed as reported
- [X] T014 [P] [US1] Implement `macos/NEO/NotchPanel.swift` (R2): borderless `NSPanel` subclass with `.nonactivatingPanel`, `canBecomeKey` and `canBecomeMain` false, `level = .statusBar`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]`, `hidesOnDeactivate = false`, `isOpaque = false`, `backgroundColor = .clear`, `hasShadow = false`; the level is a single named constant (the value expected to need tuning on hardware) — **Done 2026-12-05**: constant `NotchPanel.windowLevel = .statusBar`
- [X] T015 [P] [US1] Implement `macos/NEO/NEOFaceView.swift` (R12): `protocol NEOFaceRenderer` (draws a `NEOState` into a rect) and `PlaceholderFace` drawn with SwiftUI `Canvas`, white on black, static: *Idle* "round open eyes, soft smile"; *Waiting for review* "eyes looking up-right, exclamation mark beside the face"; *Unknown* "question mark for one eye, flat mouth"; a SwiftUI view that fills the black shape (rounded bottom corners with the placement's `cornerRadius`, square top) and draws the face only inside `faceRect`; black in light and dark appearance; no animation — **Done 2026-12-05**: `NEOFaceRenderer`, `PlaceholderFace`, `NotchViewModel`, `NEOFaceView` (`UnevenRoundedRectangle`, forced dark scheme)
- [X] T016 [US1] Implement `macos/NEO/NotchWindowController.swift`: reads screens with `ScreenReader`, calls `NotchLayout.placement(for:)`, sets the panel frame and hosts the face view in an `NSHostingView` subclass `NEOHostingView` (accessibility added in US4); shows a `NEOStatus` passed in by the app (`func show(_ status: NEOStatus)`); clicks outside the visible shape pass through (transparent corner pixels, R2), a primary click on NEO does nothing; `Logger` category `layout` (paths never logged); orders the panel front without activating the app — **Done 2026-12-05**: `NEOHostingView` with `sizingOptions = []`, `mouseDown` ignored, `orderFrontRegardless()`; `Log.layout`
- [X] T017 [US1] Wire `macos/NEO/NEOApp.swift`: after the single-instance check, create `NotchWindowController` and show `NEOStatus.initial` (the *Unknown* face) within 2 s of launch — **Done 2026-12-05**: smoke launch on this Mac logged "Placed NEO (notchWing) on display 1" after `open -n NEO.app` (launch time not measured; the 2 s and visual checks are part of T019)
- [X] T018 [US1] Run G1 (`swift format lint --strict --recursive macos/`), G2, G3 (`swift test --package-path macos/NEOKit`), G4 (`xcodebuild … build`, 0 compiler warnings) and G7 (`xcodebuild … test`) and record them in `specs/001-notch-prototype/evidence.md` — **Done 2026-12-05**: G1, G2, G3, G4, G5, G6, G7 pass (evidence.md)
- [X] T019 [US1] With the owner, on the MacBook with a notch: run quickstart M1 (placement, Spaces, full-screen apps, auto-hidden menu bar) and M3 (20 clicks, never active, no Dock icon, not in Command-Tab), plus the second-launch step of M9; record observations and screenshots in `specs/001-notch-prototype/evidence.md`; if the window level must change, change the constant from T014 and record it in research.md R2 — **Done 2026-12-05**: M1 and M3 pass, M9 second-launch step passes; window level unchanged (`.statusBar`); evidence.md *Manual checks*

**Checkpoint**: US1 works on its own: NEO sits in the notch wing and shows the *Unknown* face.

---

## Phase 4: User Story 2 - A pill on displays without a notch (Priority: P1)

**Goal**: Without a usable notch, NEO is a black pill centered at the top of the primary display, and it
follows every display change within 2 s (FR-002, FR-003, FR-005).

**Independent Test**: Start NEO with an external display without a notch as main; connect and disconnect,
close and open the lid, change scaling (quickstart M2).

### Tests for User Story 2 ⚠️ write first, they must fail

- [X] T020 [US2] Extend `macos/NEOKit/Tests/NEOCoreTests/NotchLayoutTests.swift` (after T012): pill on a display without a notch, "`2.2 × h` wide and `h` high, where `h` is the menu bar height (`frame.maxY − visibleFrame.maxY`, or `NSStatusBar.system.thickness` when the menu bar is hidden)", top edge at the screen's top, "horizontally centered"; display choice per FR-003: built-in with a notch plus external primary → notch wing on the built-in; lid closed (no built-in in the list) → pill on the primary; built-in without a notch plus external → pill on the primary; single non-notched display → pill; empty list → `nil`; and the invariants of T011 ("`windowFrame` lies inside the chosen screen's `frame`", exactly one placement) over a table of screen sizes, origins and scales — **Done 2026-12-05**: `PillLayoutTests` (8 tests; the table covers 7 sizes × 4 origins × 4 menu bar heights); before T021, 6 tests failed for the expected reason (no placement without a notched built-in display)

### Implementation for User Story 2

- [X] T021 [US2] Extend `macos/NEOKit/Sources/NEOCore/NotchLayout.swift` with pill mode and display choice; make T020 pass without breaking T011 — **Done 2026-12-05**: `swift test` 14/14 (T011 still passes); pill `cornerRadius = h / 2` (not fixed by the documents; recorded in evidence.md)
- [X] T022 [P] [US2] Extend `macos/NEO/ScreenReader.swift` to describe every screen in `NSScreen.screens`, in order, with `isPrimary` only for the first (the main display of System Settings > Displays) — **Done 2026-12-05**: already implemented by T013; no change needed
- [X] T023 [US2] Extend `macos/NEO/NotchWindowController.swift` (R4): observe `NSApplication.didChangeScreenParametersNotification` and `NSWorkspace.didWakeNotification`, coalesce bursts with a 0.2 s delay, recompute and apply the placement; order the panel out when the placement is `nil` and back in when a screen returns, so NEO never stays off-screen — **Done 2026-12-05**: observers on `NotificationCenter.default` and `NSWorkspace.shared.notificationCenter`, 0.2 s coalescing `Task`, `applyPlacement()` orders the panel out on `nil`; each notification logged in category `layout` for M2 timing
- [X] T024 [US2] Run G1–G4 and G7 and record them; with the owner, run quickstart M2 (10 display changes) and record each change, the display NEO chose and the time to reappear in `specs/001-notch-prototype/evidence.md`; record any coordinate-space correction from M2 in research.md R3 — **Done 2026-12-06**: gates pass (2026-12-05); M2 passes per the owner, every logged relayout within 0.53 s; no R3 correction

**Checkpoint**: US1 and US2 work: NEO is always on the display FR-003 picks, in the right form.

---

## Phase 5: User Story 3 - NEO shows the real state of a feature (Priority: P1)

**Goal**: NEO reads one feature's state through `ai-dev workflow state` and shows *Waiting for review*,
*Idle* or *Unknown* with a reason, in English or Spanish, refreshing every 30 s and on demand, read-only
(FR-010–FR-017, FR-019's status text, FR-020, FR-024).

**Independent Test**: With ai-dev v0.5.2 and the sample project, set the target with
`defaults write io.github.germanmunozs.neo observation.projectPath <dir>` and
`… observation.featureID <id>`, then compare NEO's face and menu status line with
`ai-dev workflow state <id> --format json` run by hand (quickstart M4–M7).

### Fixtures and fake ai-dev (shared with the future Linux client, ANP-17)

- [X] T025 [US3] ⚠️ OWNER Ask the owner to run or approve `sh ~/Developer/ai-dev/scripts/install.sh --version v0.5.2` (downloads the release from GitHub and verifies it); run nothing before the answer; then run `~/.local/bin/ai-dev version --format json` and confirm `"schema_version":"ai-dev.version/v1"` and `"version":"v0.5.2"`; record the approval and the output in `specs/001-notch-prototype/evidence.md`. If the owner declines, continue with T028–T029 and the synthetic cases, and report that real fixtures are missing (plan.md Risks) — **Done 2026-12-06**: owner approved ("Sí, ejecútalo tú"); `version` reports `ai-dev.version/v1`, `v0.5.2` (evidence.md)
- [X] T026 [P] [US3] Write `scripts/capture-fixtures.sh` (POSIX `sh`, executable, R16; contract `contracts/fixtures-and-fake.md`): argument = absolute path of an installed ai-dev; reads the version with `version --format json` and writes into `fixtures/ai-dev/<version>/`; builds a throw-away project with `mktemp -d` following ai-dev's contracts `~/Developer/ai-dev/specs/006-human-gates/contracts/workflow-gate.md` (outcomes, `artifacts_missing`) and `sdd-missingartifacts.md` (the `spec.md`, `plan.md`, `tasks.md` each target requires) and `~/Developer/ai-dev/specs/004-workflow-state/contracts/workflow-state.md` (feature lookup under `specs/`); one feature per workflow state named after the state (`draft` … `abandoned`) advanced only with `workflow approve --approver fixtures@example.invalid --reason "fixture capture" <id> <target>` and `workflow abandon --approver fixtures@example.invalid --reason "fixture capture" abandoned abandoned`, stopping with an error if any approval does not report `transition_applied`; a `state-invalid` feature with a malformed record written into the temporary project; captures `version`, every `workflow state --format json <id>` case of the contract (`draft/ specified/ planned/ tasked/ implemented/ approved/ abandoned/ feature-unknown/ state-invalid/ usage-whitespace-id/`) as `argv` (one argument per line), `stdout` and `stderr` byte for byte, and `exit` (decimal and newline), with the temporary project as working directory; writes `README.md` and its Spanish copy `README.es.md` (ai-dev version and commit, platform, capture date, command used); deletes the temporary project on exit (trap); `--keep-project DIR` builds the same project in `DIR` and keeps it (quickstart M4/M6) — **Done 2026-12-06**: `scripts/capture-fixtures.sh` (POSIX sh, `sh -n` clean); approvals checked for `transition_applied`; `--keep-project DIR` builds the project only
- [X] T027 [US3] Run `scripts/capture-fixtures.sh ~/.local/bin/ai-dev` (after T025 and T026) and check that `fixtures/ai-dev/v0.5.2/` has `README.md`, `README.es.md`, `version/` and the ten `workflow-state/<case>/` directories, each with exactly `argv`, `stdout`, `stderr`, `exit`, and that the exit codes are 0 for the seven states, 1 for `feature-unknown` and `state-invalid`, 2 for `usage-whitespace-id`; confirm no temporary directory is left; record in `evidence.md`. Fixtures are never edited by hand — **Done 2026-12-06**: 10 `workflow-state/` cases + `version/`, four files each; exits 0×7, 1×2, 2×1; no temporary directory left
- [X] T028 [P] [US3] Write `fixtures/fake-ai-dev/ai-dev` (POSIX `sh`, executable, R17), `fixtures/fake-ai-dev/README.md` and its Spanish copy `fixtures/fake-ai-dev/README.es.md` exactly per `contracts/fixtures-and-fake.md`: `version --format json` replays `$FAKE_AIDEV_VERSION_CASE`; `workflow state --format json <id>` replays `$FAKE_AIDEV_CASES/<id>/` if it exists, otherwise `$FAKE_AIDEV_CASES/feature-unknown/`, and an `<id>` that is empty, `.`, `..` or contains `/` has no case directory; anything else prints a usage line on standard error and exits 2; optional `FAKE_AIDEV_DELAY` (sleep first) and `FAKE_AIDEV_ARGV_LOG` (append each argument on its own line, then an empty line); "replays" = `stdout` and `stderr` unchanged, exit with the code in `exit`; never writes inside the working directory — **Done 2026-12-06**: `fixtures/fake-ai-dev/ai-dev` + READMEs (en, es); smoke-tested: replay, feature-unknown fallback for unknown, `..`, `a/b` and empty ids, usage exit 2, argv log
- [X] T029 [P] [US3] Write the synthetic cases under `fixtures/fake-ai-dev/synthetic/` with the same four files, plus `README.md` and its Spanish copy `README.es.md` labeling them hand-written: `version-too-old/` (the real `version` output of T027 with `"version":"v0.3.0"`), `version-devel/` (same with `"version":"(devel)"`), `not-json/` (plain text on standard output, exit 0), `state-exit-mismatch/` (a `state_reported` report for feature id `state-exit-mismatch` with exit 1). If T027 has not run yet, base the version shape on ai-dev's `internal/report/version.go` and recheck it after T027 — **Done 2026-12-06**: four synthetic cases from the real T027 `version` output + READMEs (en, es) labeled hand-written

### Tests for User Story 3, package ⚠️ write first, they must fail

- [X] T030 [P] [US3] Write `macos/NEOKit/Tests/NEOCoreTests/Fixtures.swift`: locate the repository root from `#filePath`, list and load a case directory (`argv`, `stdout` as `Data`, `stderr`, `exit` as `Int32`) from `fixtures/ai-dev/v0.5.2/` and `fixtures/fake-ai-dev/synthetic/`; fail the test with a clear message when the fixture directory is missing — **Done 2026-12-06**: `Fixtures.swift` with its own two tests (all cases present; missing directory fails with a clear message)
- [X] T031 [P] [US3] Write `macos/NEOKit/Tests/NEOCoreTests/WorkflowStateTests.swift`: the seven tokens `draft`, `specified`, `planned`, `tasked`, `implemented`, `approved`, `abandoned` decode to their cases, `approved` and `abandoned` are terminal, "any other token is rejected" (empty, `Draft`, `implemented ` with a trailing space, `unknown`) — **Done 2026-12-06**: `WorkflowStateTests.swift`
- [X] T032 [P] [US3] Write `macos/NEOKit/Tests/NEOCoreTests/SemanticVersionTests.swift`: parses "`vMAJOR.MINOR.PATCH[-pre][+build]`; the leading `v` is required"; rejects `0.5.2`, `v0.5`, `unknown`, `(devel)`, empty; precedence per Semantic Versioning ("a pre-release sorts before its release", `build` ignored): `v0.4.0-dev+abc` < `v0.4.0` (rejected), `v0.5.3-dev+abc` ≥ `v0.4.0` (accepted), `v0.3.0` < `v0.4.0`, `v0.10.0` > `v0.9.0`; `minimumSupported` is `v0.4.0` — **Done 2026-12-06**: `SemanticVersionTests.swift` (also the Semantic Versioning §11 example chain)
- [X] T033 [P] [US3] Write `macos/NEOKit/Tests/NEOCoreTests/AIDevReportsTests.swift` against the real fixtures: `AIDevVersionReport` accepted only when "`schemaVersion` (must be `ai-dev.version/v1`)" and `version` parses, other members ignored; `WorkflowStateReport` validated with its exit code per data-model: "`state_reported` ⇔ exit 0 and `state` present and canonical; `feature_unknown` or `state_invalid` ⇔ exit 1; `featureID` equals the requested id. Anything else is unreadable" — every real case, the synthetic `not-json` and `state-exit-mismatch`, a `feature_id` that differs from the requested one, a non-object JSON value and unknown extra members (ignored) — **Done 2026-12-06**: `AIDevReportsTests.swift`
- [X] T034 [P] [US3] Write `macos/NEOKit/Tests/NEOCoreTests/StateEngineTests.swift`: `StateEngine.status(for: Observation)` per data-model's table — `implemented` → `awaitingReview`; each of the six other states → `idle` with the state verbatim; every `UnknownReason` case reached from its `Observation` step (`nothingChosen`, `projectFolderMissing`, `aiDevNotFound`, `aiDevTooOld(found:)`, `aiDevVersionUnreadable`, `featureUnknown(id:)`, `stateInvalid(id:)`, `aiDevFailed(exitCode: 2)`, `aiDevFailed(exitCode: -1)` for a query that failed to start, `unreadableOutput`, `timedOut`); and SC-004's nine real cases end to end from the fixture files — **Done 2026-12-06**: `StateEngineTests.swift` (the engine's input is named `ObservationResult`, see evidence.md *Deviations*)
- [X] T035 [P] [US3] Write `macos/NEOKit/Tests/NEOCoreTests/PlainTextTests.swift` (R13): `PlainText.singleLine(_:)` replaces control characters (Unicode `Cc`), bidirectional controls U+202A–U+202E and U+2066–U+2069, and line/paragraph separators (U+2028, U+2029) with a space and collapses runs of whitespace; `truncated(to: 60)` ends with "…" and counts characters, not bytes; text without such characters is unchanged — **Done 2026-12-06**: `PlainTextTests.swift`
- [X] T036 [P] [US3] Declare `.testTarget(name: "AIDevClientTests", dependencies: ["AIDevClient", "NEOCore"])` in `macos/NEOKit/Package.swift` (see T004); write `macos/NEOKit/Tests/AIDevClientTests/TestSupport.swift` (repository root from `#filePath`, paths of the fake and fixtures, a temporary project directory helper, an environment dictionary with the `FAKE_AIDEV_*` variables) and `macos/NEOKit/Tests/AIDevClientTests/ProcessRunnerTests.swift` (R7): argv reaches the child exactly, one element per argument, including ids with spaces, quotes, `..`, a newline and a leading dash such as `--format` (not `-c`, which the G5 `grep` would flag) (checked through `FAKE_AIDEV_ARGV_LOG`); the working directory is the requested folder (`/bin/pwd`); standard input is `/dev/null` (`/bin/cat` with no arguments ends at once with empty output); a run past the timeout (short timeout injected, fake with `FAKE_AIDEV_DELAY`) ends as `timedOut`, the child is gone and the runner returns within about 1 s of the kill although the fake's `sleep` still holds the pipes; standard output over the cap (`/bin/cat` of a 2 MiB temporary file) ends as `outputTooLarge`; a missing or non-executable path ends as `launchFailed`; no file is created in the working directory (directory listing before and after) — **Done 2026-12-06**: `AIDevClientTests` target, `TestSupport.swift`, `ProcessRunnerTests.swift` (no shell script in the tests; see evidence.md)
- [X] T037 [P] [US3] Write `macos/NEOKit/Tests/AIDevClientTests/AIDevLocatorTests.swift` (R8, FR-012) with injected `PATH`, home directory and fixed directories pointing at temporary folders: order "each directory of NEO's own process `PATH`, then `~/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin`"; the first "regular, executable file named `ai-dev`" wins; a directory named `ai-dev`, a non-executable file and a dangling symlink are skipped; a symlink to an executable is accepted (Homebrew); empty and relative `PATH` entries are skipped; nothing found → `nil`; the result is an absolute path — **Done 2026-12-06**: `AIDevLocatorTests.swift`
- [X] T038 [P] [US3] Write `macos/NEOKit/Tests/AIDevClientTests/AIDevClientTests.swift`: `AIDevClient.observe(_:)` through the fake and the real `ProcessRunner` returns the expected `Observation` for every real case and for `version-too-old`, `version-devel`, `not-json` (as version and as workflow output) and `state-exit-mismatch`; an empty feature id or project path → `nothingChosen`; a missing folder or a file instead of a folder → `projectFolderMissing` with no process started (argv log absent); no ai-dev → `aiDevNotFound`, and a later `observe` finds it once it appears; the version is read once per executable path, size and modification date (count `version` runs in the argv log; touching the file forces a new read); the argv logged for a query is exactly `workflow`, `state`, `--format`, `json`, `<id>`; an id with no case directory comes back as the `feature-unknown` replay, whose `feature_id` differs, so the result is `unreadableOutput`; the project directory is unchanged afterwards (SC-007) — **Done 2026-12-06**: `AIDevClientTests.swift`
- [X] T039 [US3] Run `swift test --package-path macos/NEOKit` and confirm the new tests fail because the types do not exist yet (red); record in `evidence.md` — **Done 2026-12-06**: `swift test` failed to build: `cannot find 'WorkflowState' in scope` (and the other new types)

### Implementation for User Story 3, NEOCore (pure)

- [X] T040 [P] [US3] Implement `macos/NEOKit/Sources/NEOCore/WorkflowState.swift` (data-model WorkflowState; terminal: `approved`, `abandoned`); make T031 pass — **Done 2026-12-06**: `WorkflowState.swift`
- [X] T041 [P] [US3] Implement `macos/NEOKit/Sources/NEOCore/SemanticVersion.swift` (`major`, `minor`, `patch`, `preRelease`, `build`; `Comparable` by Semantic Versioning 2.0.0 precedence, including dot-separated pre-release identifiers compared numerically or lexically; `minimumSupported = v0.4.0`); make T032 pass — **Done 2026-12-06**: `SemanticVersion.swift`
- [X] T042 [US3] Implement `macos/NEOKit/Sources/NEOCore/AIDevReports.swift`: `AIDevVersionReport` and `WorkflowStateReport` decoding (`feature_id`, `outcome`, `state`, `terminal`; `terminal` is not used in this feature) plus the exit-code cross-check of R10; make T033 pass (depends on T040, T041) — **Done 2026-12-06**: `AIDevReports.swift` (`AIDevVersionReport`, `VersionCheck`, `WorkflowStateReport`, `QueryResult.interpret`)
- [X] T043 [P] [US3] Implement `macos/NEOKit/Sources/NEOCore/PlainText.swift` (`singleLine(_:)`, `truncated(to:)`); make T035 pass — **Done 2026-12-06**: `PlainText.swift`
- [X] T044 [US3] Implement `macos/NEOKit/Sources/NEOCore/Observation.swift` (`ObservationTarget` with `projectPath` — "empty or missing → nothing chosen" — and `featureID` — "empty → nothing chosen; otherwise passed to ai-dev unchanged"; `Observation` steps Target → Locate → Version → Query, "the first failing step ends the refresh") and `macos/NEOKit/Sources/NEOCore/StateEngine.swift` (`StateEngine.status(for:) -> NEOStatus`, data-model's mapping table); make T034 pass (depends on T042) — **Done 2026-12-06**: `Observation.swift` (`ObservationTarget`, `ObservationResult`) and `StateEngine.swift`

### Implementation for User Story 3, AIDevClient (I/O)

- [X] T045 [P] [US3] Implement `macos/NEOKit/Sources/AIDevClient/ProcessRunner.swift` per research R7 and data-model ProcessResult: `actor ProcessRunner` running `Foundation.Process` with `executableURL` (absolute), `arguments` (exact argv), `currentDirectoryURL`, standard input `FileHandle(forReadingAtPath: "/dev/null")`, environment inherited unless a test passes one, standard output and error read concurrently, each capped at 1 MiB (`outputTooLarge`); timeout (10 s by default, injectable): SIGTERM, then SIGKILL after 1 s, result `timedOut`; after the child exits, reading stops within 1 s even if a grandchild holds a pipe; a signal the runner did not send → `completed` with exit code `128 + signal number`; async over `terminationHandler`, no blocking waits, no `DispatchQueue` juggling; make T036 pass — **Done 2026-12-06**: `ProcessRunner.swift` (actor; `readabilityHandler` + `AsyncStream` events, no blocking waits)
- [X] T046 [P] [US3] Implement `macos/NEOKit/Sources/AIDevClient/AIDevLocator.swift` (R8, FR-012) with injectable `PATH`, home directory and fixed directories; empty and relative `PATH` entries skipped; symlinks resolved when checking the file, the found absolute path returned; make T037 pass — **Done 2026-12-06**: `AIDevLocator.swift`
- [X] T047 [US3] Implement `macos/NEOKit/Sources/AIDevClient/AIDevClient.swift` (replacing the placeholder): `actor AIDevClient` with `observe(_ target: ObservationTarget) async -> Observation`: target check (the only project file-system call: the folder exists and is a directory), locate (search again after "not found" or a launch failure), version (`version`, `--format`, `json`, cwd = project folder; cache key = executable path, size and modification date of the resolved file; launch failure, timeout or invalid report → unreadable; below `v0.4.0` → too old with the verbatim version string), query (`workflow`, `state`, `--format`, `json`, `<feature-id>`; mapping of contracts/ai-dev-consumption.md, `outputTooLarge` and any unexpected exit code → `unreadableOutput`, a query that fails to start → `aiDevFailed(-1)`); `Logger` category `aidev`, paths and ids `.private`, standard error only on failure, truncated to 512 bytes, `.private` (R19); make T038 pass (depends on T044, T045, T046) — **Done 2026-12-06**: `AIDevClient.swift` (placeholder replaced)
- [X] T048 [US3] Run G1, G2 (0 warnings) and G3 (all tests pass, every fixture case and every `UnknownReason` covered) and record them in `evidence.md` — **Done 2026-12-06**: G1 pass; G2 0 warnings (also `--build-tests`); G3 75 tests pass, 5 runs in a row

### Tests for User Story 3, app target ⚠️ write first, they must fail

- [X] T049 [P] [US3] Write `macos/NEOTests/StatusTextTests.swift`: for every `NEOStatus` (waiting, idle with each of the six states, every `UnknownReason` case) the text equals the English and the Spanish strings of data-model's UnknownReason table and contracts/ui-surface.md's status table, rendered from the app's `en.lproj` and `es.lproj` bundles; feature ids and state names appear verbatim (not translated) after `PlainText.singleLine` (an id with a newline and a U+202E shows as one plain line); the menu variant is cut to 60 characters with "…"; the VoiceOver variant is never cut — **Done 2026-12-06**: `StatusTextTests.swift` (+ `TestBundles.swift` for the `en.lproj`/`es.lproj` bundles)
- [X] T050 [P] [US3] Write `macos/NEOTests/ObservationSettingsTests.swift` with a `UserDefaults(suiteName:)` unique per test and removed afterwards: missing or empty `observation.projectPath` or `observation.featureID` → nothing chosen; written values come back exactly as typed (spaces, quotes, a newline, non-ASCII); the keys are exactly `observation.projectPath` and `observation.featureID` — **Done 2026-12-06**: `ObservationSettingsTests.swift`
- [X] T051 [P] [US3] Write `macos/NEOTests/StatusRefresherTests.swift` with an injected observing function that suspends until the test releases it and records how many calls run at once: several `requestRefresh()` calls during a running refresh produce exactly one more refresh after it; at no point do two run at once (FR-015); each refresh reads the target from the injected settings at the time it starts; `updateTarget(projectPath:featureID:)` writes both values to the settings exactly as given and requests exactly one refresh (FR-015 "after the project or feature changes"); the published `NEOStatus` is `StateEngine.status(for:)` of the observation; nothing runs when no request is made (timers and notifications are not started in tests) — **Done 2026-12-06**: `StatusRefresherTests.swift`
- [X] T052 [P] [US3] Write `macos/NEOTests/StatusMenuTests.swift` (R6, FR-021) against `StatusMenu.makeMenu(for:projectPath:bundle:)`, which returns the menu without showing it: the first item is the status text, disabled, cut to 60 characters with "…"; the next item is "Refresh Now" in English and "Actualizar ahora" in Spanish, enabled, with an action; ids in the status line appear verbatim after plain-text sanitization — **Done 2026-12-06**: `StatusMenuTests.swift` (`makeMenu` also takes `onRefresh`)
- [X] T053 [P] [US3] Write `macos/NEOTests/LocalizationCatalogTests.swift`: read `macos/NEO/Localizable.xcstrings` (path from `#filePath`) as JSON; every key has a non-empty English and Spanish `stringUnit` with state `translated`; format specifiers match between the two languages — **Done 2026-12-06**: `LocalizationCatalogTests.swift`
- [X] T054 [US3] Run `xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' test` and confirm the new tests fail because the types or strings do not exist yet (red); record in `evidence.md` — **Done 2026-12-06**: `xcodebuild test` failed to build: `cannot find 'ObservationSettings' / 'StatusText' / 'StatusMenu' in scope`

### Implementation for User Story 3, app

- [X] T055 [P] [US3] Implement `macos/NEO/ObservationSettings.swift` (R14): takes a `UserDefaults` (default `.standard`, domain `io.github.germanmunozs.neo`); keys `observation.projectPath` (String, absolute path) and `observation.featureID` (String, "stored exactly as typed"); read into an `ObservationTarget`; write methods used by US4; nothing written outside NEO's preferences (FR-022); make T050 pass — **Done 2026-12-06**: `ObservationSettings.swift`
- [X] T056 [P] [US3] Implement `macos/NEO/StatusText.swift` and create `macos/NEO/Localizable.xcstrings` with English and Spanish (R15, FR-024): `NEOStatus` → text per contracts/ui-surface.md and data-model's UnknownReason table (both columns, verbatim); `StatusText` takes the bundle to read from (default `.main`); values from ai-dev or the user pass through `PlainText.singleLine` and are inserted verbatim; a menu variant truncated to 60 characters and a full variant for VoiceOver; make T049 and T053 pass — **Done 2026-12-06**: `StatusText.swift`, `Localizable.xcstrings` (13 keys, en + es, all `translated`)
- [X] T057 [US3] Implement `macos/NEO/StatusRefresher.swift` (R11, FR-015): `@MainActor` single refresh loop that receives the observing function (in the app, `AIDevClient.observe`) and an `ObservationSettings`; `requestRefresh()` runs a refresh or, while one runs, sets a pending flag that triggers exactly one more when it ends, so two never overlap; `updateTarget(projectPath:featureID:)` writes the choice to `ObservationSettings` and calls `requestRefresh()`; each refresh reads the settings, awaits the observation, maps it with `StateEngine.status(for:)` and publishes the `NEOStatus`; a separate `start()` begins the 30 s timer and observes `NSWorkspace.didWakeNotification`, and refreshes at once; nothing runs between refreshes; make T051 pass — **Done 2026-12-06**: `StatusRefresher.swift`; each published status logged in category `app`
- [X] T058 [US3] Implement `macos/NEO/StatusMenu.swift` with `makeMenu(for:projectPath:bundle:)` building the first two items of contracts/ui-surface.md — the status text (disabled, truncated to 60 characters) and "Refresh Now" / "Actualizar ahora" (calls `requestRefresh()`) — rebuilt each time the menu opens; NEO opens it on a secondary click or Control-click from `macos/NEO/NotchWindowController.swift` (R6); make T052 pass — **Done 2026-12-06**: `StatusMenu.swift` (`ClosureMenuItem`); secondary click and Control-click in `NEOHostingView`
- [X] T059 [US3] Wire `macos/NEO/NEOApp.swift`: create `AIDevClient`, `ObservationSettings` and `StatusRefresher`, call `start()`, pass each published status to `NotchWindowController.show(_:)` so the face and the menu change together — **Done 2026-12-06**: `NEOApp.swift` wiring; smoke run against a `--keep-project` sample: "Status awaitingReview" 50 ms after "Placed NEO"
- [X] T060 [US3] Run G1–G7 (G5 and G6 are the three `grep` commands of plan.md, each must print nothing; G7 is `xcodebuild … test`) and record them in `evidence.md` — **Done 2026-12-06**: G1–G7 pass (evidence.md)
- [X] T061 [US3] With the owner, using `scripts/capture-fixtures.sh --keep-project DIR` and the target set with `defaults write`: run quickstart M4 (SC-005), M5 (SC-006), M6 (SC-007, `diff -r` of a copy) and M7 (SC-008, grayscale screenshots of the three faces named by the owner), plus the wake-from-sleep step of M9; record in `specs/001-notch-prototype/evidence.md` — **Done 2026-12-06**: M4, M5, M6, M7 (3 of 3) and the wake step of M9 pass (evidence.md *Manual checks*)

**Checkpoint**: Phase 0's exit criterion: NEO in the notch shows a real `workflow state`.

---

## Phase 6: User Story 4 - Basic controls without a Dock icon (Priority: P2)

**Goal**: From NEO's menu the user chooses the project and feature, refreshes and quits; the choice persists;
VoiceOver reads NEO's status; everything works in English and Spanish (FR-019, FR-021, FR-022, FR-024,
FR-006 as amended).

**Independent Test**: Secondary-click NEO and use every menu item; quit and restart; repeat with VoiceOver
and with NEO in Spanish (quickstart M8).

### Tests for User Story 4 ⚠️ write first, they must fail

- [X] T062 [US4] Extend `macos/NEOTests/StatusMenuTests.swift` (after T058) to the full menu of contracts/ui-surface.md, in English and Spanish, ignoring separators: status text, "Refresh Now", "Choose Project…", the disabled project line (the path after plain-text sanitization, truncated, or "No project chosen" / "Ningún proyecto elegido"), "Feature…", "Quit NEO" / "Salir de NEO"; every enabled item has an action — **Done 2026-12-06**: full menu in English and Spanish, project line (none, plain text, truncated, disabled), every enabled item's handler
- [X] T063 [P] [US4] Write `macos/NEOTests/AccessibilityTests.swift` (R6, FR-019): a `NEOHostingView` showing a status is an accessibility element with role button, label "NEO" in both languages, and value equal to the full, untruncated status text; the value follows a new status; the view supports the press action — **Done 2026-12-06**: `AccessibilityTests.swift` (the view's status setter is `show(_:)`: `display(_:)` is taken by `NSView`)
- [X] T064 [US4] Run `xcodebuild … test` and confirm T062 and T063 fail for the expected reason (red); record in `evidence.md` — **Done 2026-12-06**: `xcodebuild test` failed to build: `value of type 'NEOHostingView' has no member 'show'` / `'statusText'` / `'onPress'`

### Implementation for User Story 4

- [X] T065 [US4] Complete `macos/NEO/StatusMenu.swift` per contracts/ui-surface.md: "Choose Project…" (`NSOpenPanel`, directories only, one selection, prompt "Choose") followed by a disabled line with the current project path (plain text, truncated) or "No project chosen"; "Feature…" (`NSAlert` titled "Feature to observe" with an `NSTextField` prefilled with the current id; OK saves the text exactly as typed, Cancel keeps it; an empty id counts as nothing chosen); "Quit NEO" (terminates the app, no NEO process remains); before a dialog, remember `NSWorkspace.shared.frontmostApplication`, activate NEO, and reactivate that app when the dialog closes (FR-006 as amended); make T062 pass — **Done 2026-12-06**: `StatusMenu.makeMenu(…onRefresh:onChooseProject:onChooseFeature:onQuit:)` and `TargetDialogs.swift` (`NSOpenPanel`, `NSAlert` + `NSTextField`, focus returned to the previous app)
- [X] T066 [US4] Connect the choices in `macos/NEO/StatusMenu.swift`: saving a project or feature calls `StatusRefresher.updateTarget(projectPath:featureID:)` (tested in T051), which writes `ObservationSettings` and requests a refresh at once — **Done 2026-12-06**: both dialogs save through `StatusRefresher.updateTarget(projectPath:featureID:)`
- [X] T067 [US4] Accessibility in `NEOHostingView` (`macos/NEO/NotchWindowController.swift`, R6, FR-019): one accessibility element with role button, label "NEO" and value = the full status text (untruncated, from T056); its press action opens the menu; make T063 pass — **Done 2026-12-06**: `NEOHostingView`: one element (SwiftUI drawing `accessibilityHidden`), role button, label "NEO", value = full status text, press opens the menu below NEO
- [X] T068 [US4] Add every string of contracts/ui-surface.md's menu, dialog and accessibility sections, in English and Spanish, to `macos/NEO/Localizable.xcstrings`; T053 and T062 must pass — **Done 2026-12-06**: 10 keys added (23 in all), English and Spanish, `translated`
- [X] T069 [US4] Run G1, G4, G5, G6 and G7 and record them; with the owner, run quickstart M8 (every menu item, quit and restart, VoiceOver, focus back to the previous app after each dialog, and the Spanish pass) and record it in `specs/001-notch-prototype/evidence.md`, with any wording the owner wants changed applied to the catalog; if VoiceOver cannot reach the panel, apply the plan's fallback and record the limitation — **Done 2026-12-06**: gates pass; M8 passes except VoiceOver, which cannot reach the panel: plan fallback applied (status through the menu only) and limitation recorded in evidence.md and research.md R6

**Checkpoint**: All four stories work; the prototype is operable without a terminal, in both languages.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Gates, evidence and review before proposing a pull request.

- [X] T070 Run every automated gate again on the final tree — G1 format, G2 package build (0 warnings), G3 package tests, G4 app build (0 compiler warnings), G5 and G6 static checks (three `grep` commands), G7 app-target tests — and record date and output in `specs/001-notch-prototype/evidence.md` — evidence: `evidence.md` *Quality gates*, row T070
- [X] T071 [P] Check FR-023 and constitution IV on the built app and record the output in `evidence.md`: `codesign -d --entitlements - --verbose=2` shows the hardened runtime flag and no App Sandbox entitlement; the generated Info.plist has `LSUIElement = YES` and no `NS…UsageDescription` key; `grep -rnE 'URLSession|NWConnection|import Network' macos/` prints nothing — evidence: `evidence.md` *Quality gates*, row FR-023 / IV (Release has the runtime flag; `get-task-allow` goes with ANP-29)
- [X] T072 [P] Add a traceability table to `specs/001-notch-prototype/evidence.md`: each FR-001–FR-024 and SC-001–SC-008 with the test, gate or manual check that proves it — evidence: `evidence.md` *Traceability (T072)*
- [X] T073 Write every deviation found during implementation back into `specs/001-notch-prototype/` (spec, plan, research, data-model, contracts, quickstart) and list it under *Deviations* in `evidence.md`; confirm every task here is `[X]` with evidence (G8 complete: M1–M9 each pass or have an exception approved by the owner) — evidence: deviations written back (research R1/R4/R6/R19, data-model, plan, ui-surface contract) and listed in `evidence.md` *Deviations*; G8 complete: M1–M9 pass, M8 with the VoiceOver exception the owner approved on 2026-12-06
- [X] T074 Run G9: `/code-review` on the branch diff; resolve every correctness finding; record findings and resolutions in `specs/001-notch-prototype/evidence.md` — evidence: `evidence.md` *Code review (T074)*: 4 findings, 3 fixed, 1 waits for the owner; gates re-run
- [X] T075 Run G10: re-check the eight principles in plan.md's Constitution Check against the finished code and update that section in `specs/001-notch-prototype/plan.md` — evidence: plan.md *G10 re-check*; principle V needs the owner's approval of the VoiceOver exception
- [X] T076 Jira (tell the owner each time): comment on ANP-7 and ANP-9 with links to the evidence; move ANP-7 to Done only if its evidence is complete; leave ANP-9 In Progress, since only its macOS half is in this feature — evidence: 2026-12-06 comments on ANP-7 (10003) and ANP-9 (10004) linking `evidence.md` at `01e1ad2`; ANP-7 moved to Done; ANP-9 left In Progress (Linux half pending); owner told each time
- [X] T077 ⚠️ OWNER Propose a Conventional Commits message (e.g. `feat(macos): NEO notch prototype with real workflow state (ANP-7, ANP-9, 001)`) and commit or open a pull request only if the owner asks; record the answer in `specs/001-notch-prototype/evidence.md` — evidence: owner: "Sí, commit y push"; commit `01e1ad2` pushed to `feature/001-notch-prototype`; the pull request into `dev` waits for the owner

---

## Phase 8: Bugfix — feature id separator (amended 2026-12-06)

**Purpose**: Review finding 4 (`evidence.md` *Code review (T074)*): pass `--` before the feature id so
an id that starts with `-` is read as an id (FR-010, FR-011 as amended; spec *Clarifications*, session
2026-12-06 bugfix). Branch `bugfix/001-feature-id-separator` from `dev`.

- [X] T078 Update `scripts/capture-fixtures.sh` to capture `workflow state --format json -- <id>` for every case and to add the case `option-like-id` (id `--help`); run it with ai-dev v0.5.2 to capture `fixtures/ai-dev/v0.5.2/` again (READMEs regenerated) and record any output that changed — evidence: `evidence.md` task log T078
- [X] T079 [P] Add the case `option-like-id` to the shared fixture list in `macos/NEOKit/Tests/NEOCoreTests/Fixtures.swift` and a `StateEngineTests`/`AIDevReportsTests` check that it is `feature_unknown` for the id `--help` — evidence: task log T079
- [X] T080 [P] Change the argv expectations in `macos/NEOKit/Tests/AIDevClientTests/AIDevClientTests.swift` and `ProcessRunnerTests.swift` to `workflow state --format json -- <id>`, and add an `AIDevClientTests` case: the id `--help` gives `report(--help, featureUnknown)`. Run them and record that they fail before T081–T082 — evidence: task log T080 (3 failures before the fix)
- [X] T081 Change `fixtures/fake-ai-dev/ai-dev` to accept exactly `workflow state --format json -- <id>` (6 arguments) and print a usage error for anything else, including the old form without `--` — evidence: task log T081
- [X] T082 Change the query argv in `macos/NEOKit/Sources/AIDevClient/AIDevClient.swift` to `["workflow", "state", "--format", "json", "--", featureID]` and its doc comments in `AIDevReports.swift` — evidence: task log T082
- [X] T083 Run gates G1–G7 (`scripts/ci-gates.sh`) and record the result in `specs/001-notch-prototype/evidence.md` — evidence: `evidence.md` *Quality gates*, row T083
- [X] T084 Manual check with the real ai-dev: point NEO at feature `--help` of a sample project and confirm the menu says it does not exist in this project; record it in `evidence.md` — evidence: `evidence.md` task log T084; owner: "No existe en proyecto"
- [X] T085 ⚠️ OWNER Mark finding 4 resolved in `evidence.md`; commit, push and open a pull request into `dev` only when the owner asks — evidence: finding 4 marked fixed in `evidence.md` *Code review (T074)*; owner: "Sí, ábrelo" (commit, push and pull request into `dev`)

---

## Dependencies & Execution Order

### Phase dependencies

- **Setup (Phase 1)**: none. T002 waits for the owner but blocks nothing except git work.
- **Foundational (Phase 2)**: after Setup; blocks every story except US3's fixture tasks.
- **US1 (Phase 3)**: after Phase 2.
- **US2 (Phase 4)**: after US1's T012 (extends `NotchLayout.swift` and its tests) and T016 (extends the
  window controller); otherwise independent of US1's manual checks.
- **US3 (Phase 5)**: T025–T029 (fixtures and fake) can start right after Phase 1; the package work
  (T030–T048) after Phase 2; the app work (T049–T061) after US1 (it draws into US1's window).
- **US4 (Phase 6)**: after US3's T058 (extends the menu and its tests) and T055 (settings).
- **Polish (Phase 7)**: after the stories that are in the delivery.

### Within each story

- Tests before implementation; run them red (T039, T054, T064; T009 before T010) before implementing.
- `NEOCore` before `AIDevClient` before app code.
- Gates of the story before its manual checks.

### Task-level dependencies worth noting

- T027 needs T025 (owner-approved install) and T026.
- T029 copies the shape of T027's `version` output when it exists (fallback in the task).
- T042 needs T040, T041; T044 needs T042; T047 needs T044, T045, T046.
- T049–T053 need T008 and T043 (types they reference) and T006 (the `NEOTests` target).
- T057 needs T047 and T055; T058 needs T056 and T016.
- T062 extends T052's file after T058; T067 extends T016's `NEOHostingView`.

### Parallel opportunities

- Setup: T005 and T006. Foundational: T008 and T009.
- US1: T013, T014 and T015 (three different app files) once T012 is done.
- US3: T026, T028, T029; package test files T030–T038; T040, T041, T043; T045, T046; app test files
  T049–T053; T055, T056.
- US4: T063 alongside T062.
- Polish: T071, T072.

---

## Parallel Example: User Story 3

```text
# Package tests together (all different files):
T031 WorkflowStateTests.swift    T032 SemanticVersionTests.swift   T033 AIDevReportsTests.swift
T034 StateEngineTests.swift      T035 PlainTextTests.swift
T036 ProcessRunnerTests.swift    T037 AIDevLocatorTests.swift      T038 AIDevClientTests.swift

# App-target tests together:
T049 StatusTextTests.swift   T050 ObservationSettingsTests.swift   T051 StatusRefresherTests.swift
T052 StatusMenuTests.swift   T053 LocalizationCatalogTests.swift

# Then the independent implementations:
T040 WorkflowState.swift   T041 SemanticVersion.swift   T043 PlainText.swift
T045 ProcessRunner.swift   T046 AIDevLocator.swift
T055 ObservationSettings.swift   T056 StatusText.swift + Localizable.xcstrings
```

---

## Implementation Strategy

### MVP first (US1)

1. Phase 1 and Phase 2.
2. US1: NEO in the notch wing with the *Unknown* face.
3. **Stop and validate** M1 and M3 on the MacBook; tune the window level if needed.

### Incremental delivery

1. US1 → NEO lives in the notch (ANP-7, notch half).
2. US2 → pill and display changes (ANP-7 complete).
3. US3 → real `workflow state`, English and Spanish (ANP-9 macOS half; Phase 0 exit criterion).
4. US4 → controls from the menu and VoiceOver.
5. Polish → gates, review, Jira evidence.

Ask the owner for the ai-dev install (T025) early, so fixtures are ready when US3 starts.

---

## Notes

- `[P]` tasks touch different files and depend on no unfinished task.
- Never run the real `ai-dev` from tests; never run a state-changing ai-dev command outside the
  throw-away project of `scripts/capture-fixtures.sh` or the sample project the owner uses in M4.
- No shell in NEO's code (G5); the developer scripts in `scripts/` and `fixtures/` are POSIX `sh` and are
  never launched by NEO.
- Spanish texts are Claude's translation; the owner checks them in M8 and ANP-33 reviews them later.
- Stop at any checkpoint to validate a story on its own.

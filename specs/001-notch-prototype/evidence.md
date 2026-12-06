# Evidence: NEO Notch Prototype (macOS)

**Feature**: [spec.md](spec.md) · **Tasks**: [tasks.md](tasks.md) · **Checks**: [quickstart.md](quickstart.md)

Every task marked `[X]` in tasks.md points here: the command run and its result, or the manual check
and what was observed. Screenshots live in [evidence/](evidence/).

## Environment

| Item | Value |
|---|---|
| Date started | 2026-12-05 |
| Mac | MacBookPro18,3 (14-inch MacBook Pro, Apple Silicon, built-in display with a notch) |
| macOS | 27.2.1 |
| Xcode | 27.2 (27B52) |
| Swift | 6.4.2 (`swift format` 6.4.4) |
| ai-dev | not installed yet (T025) |
| External display | to be recorded in M2 |

## Owner approvals

Declared, unauthenticated assertions, with the owner's words.

| Date | Question | Owner's answer |
|---|---|---|
| 2026-12-05 | Apply the third analysis pass's fixes and start `/speckit-implement` with Phase 1? | "Sí, aplícalas" |
| 2026-12-05 | T019: run M1, M3 and the second-launch step of M9 on the MacBook with a notch | "Sí, hagamos T019"; results: "1.- OK … 7.- OK" with a screenshot |
| 2026-12-06 | T024: run quickstart M2 (10 display changes) | "Las 10 pruebas estan OK" |
| 2026-12-05 | T002: commit the approved documents as the first commit on `main` and create branch `feature/001-notch-prototype` for this work? | "Haz commit de los cambios del árbol de trabajo con un mensaje adecuado." |

## Quality gates

| Gate | Task | Date | Command | Result | Output excerpt |
|---|---|---|---|---|---|
| G1 | T005, T007 | 2026-12-05 | `swift format lint --strict --recursive macos/` | Pass (after `swift format --in-place --recursive macos/` re-indented `Package.swift` to the pinned 2 spaces) | exit 0, no findings |
| G2 | T004, T007 | 2026-12-05 | `swift build --package-path macos/NEOKit` | Pass, 0 warnings | `Build complete!` |
| G4 | T007 | 2026-12-05 | `xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' build` | Pass, 0 warnings | `** BUILD SUCCEEDED **`; result bundle: `warningCount 0`, `errorCount 0` |
| G5 | T007 | 2026-12-05 | the two G5 `grep` commands of plan.md | Pass (placeholder code only) | no matches (exit 1) |
| G6 | T007 | 2026-12-05 | the G6 `grep` command of plan.md | Pass (placeholder code only) | no matches (exit 1) |
| G7 (build only) | T007 | 2026-12-05 | `xcodebuild … build-for-testing` | Pass, 0 warnings; `xcodebuild … test` not run yet (no tests until T009) | `** TEST BUILD SUCCEEDED **`; result bundle: `warningCount 0`, `errorCount 0` |
| G1 | T010 | 2026-12-05 | `swift format lint --strict --recursive macos/` | Pass | exit 0 (after `swift format --in-place`) |
| T011 | 2026-12-05 | `macos/NEOKit/Tests/NEOCoreTests/NotchLayoutTests.swift` and `.testTarget(name: "NEOCoreTests", dependencies: ["NEOCore"])`: data-model invariants over 14- and 16-inch MacBooks at the origin and at non-zero origins, wing width `1.25 × h`, corner radius `h / 3`, face inside the wing, notch detection, conversion of auxiliary areas (local and global give the same result), empty list. Before T012, `swift test` failed: `cannot find type 'ScreenDescriptor' in scope` |
| T012 | 2026-12-05 | `macos/NEOKit/Sources/NEOCore/NotchLayout.swift`: `LayoutRect`, `ScreenDescriptor` (`hasNotch`, `notchRect`), `Placement`, `NotchLayout.placement(for:)` (notch wing only; `nil` otherwise until T021); Foundation only; `swift test` 6/6 |
| T013–T016 | 2026-12-05 | `macos/NEO/ScreenReader.swift`, `NotchPanel.swift`, `NEOFaceView.swift`, `NotchWindowController.swift`; built with 0 warnings (G4) |
| T017 | 2026-12-05 | `NEOApp.swift` creates `NotchWindowController` after the single-instance check and shows `NEOStatus.initial`. Smoke launch on this Mac (`open -n NEO.app`): unified log, category `layout`: "Placed NEO (notchWing) on display 1". No screenshot: the shell has no screen-recording permission; the visual check is M1 (T019) |
| T020 | 2026-12-05 | `PillLayoutTests` in `NotchLayoutTests.swift`: pill size, top edge and centering; fallback height with the menu bar hidden; the five display-choice cases of FR-003; invariants over 7 sizes × 4 origins × 4 menu bar heights. Before T021: 6 tests failed (no placement) |
| T021 | 2026-12-05 | `NotchLayout.placement(for:)`: built-in with a notch, else the first primary, else the first screen; notch wing on a notched display, pill otherwise; `menuBarHeight(of:)`; `swift test` 14/14 |
| T022 | 2026-12-05 | `ScreenReader.screens()` already describes every screen in order with `isPrimary` for the first (T013) |
| T023 | 2026-12-05 | `NotchWindowController`: observes `didChangeScreenParametersNotification` and `NSWorkspace.didWakeNotification`, coalesces with a 0.2 s `Task`, re-applies the placement; logs "Received <notification>" and "Placed NEO (<mode>) on display <id>" in category `layout` |
| G2 | T008 | 2026-12-05 | `swift build --package-path macos/NEOKit` | Pass, 0 warnings | `Build complete!` |
| G4 | T010 | 2026-12-05 | `xcodebuild … build` | Pass, 0 warnings | `** BUILD SUCCEEDED **` |
| G5 | T010 | 2026-12-05 | the two G5 `grep` commands of plan.md | Pass | no matches (exit 1) |
| G6 | T010 | 2026-12-05 | the G6 `grep` command of plan.md | Pass | no matches (exit 1) |
| G7 | T010 | 2026-12-05 | `xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' test` | Pass, 0 warnings | 9 tests, 9 passed, 0 failed, 0 skipped (result bundle); `warningCount 0`, `errorCount 0` |
| G1 | T018 | 2026-12-05 | `swift format lint --strict --recursive macos/` | Pass | exit 0 (after `swift format --in-place`) |
| G2 | T018 | 2026-12-05 | `swift build --package-path macos/NEOKit` | Pass, 0 warnings | `Build complete!` |
| G3 | T018 | 2026-12-05 | `swift test --package-path macos/NEOKit` | Pass | `Test run with 6 tests in 1 suite passed` (NotchLayoutTests, 12 cases) |
| G4 | T018 | 2026-12-05 | `xcodebuild … build` | Pass, 0 warnings | `** BUILD SUCCEEDED **`; result bundle: `warningCount 0`, `errorCount 0` (the `appintentsmetadataprocessor` log line "Metadata extraction skipped" is a tool note, not a compiler warning) |
| G5 | T018 | 2026-12-05 | the two G5 `grep` commands of plan.md (first one with `--exclude-dir=.build`, see *Deviations*) | Pass | no matches (exit 1) |
| G6 | T018 | 2026-12-05 | the G6 `grep` command of plan.md | Pass | no matches (exit 1) |
| G7 | T018 | 2026-12-05 | `xcodebuild … test` | Pass, 0 warnings | 9 tests, 9 passed, 0 failed (result bundle); `warningCount 0`, `errorCount 0` |
| G1 | T024 | 2026-12-05 | `swift format lint --strict --recursive macos/` | Pass | exit 0 (after `swift format --in-place`) |
| G2 | T024 | 2026-12-05 | `swift build --package-path macos/NEOKit` | Pass, 0 warnings | `Build complete!` |
| G3 | T024 | 2026-12-05 | `swift test --package-path macos/NEOKit` | Pass | `Test run with 14 tests in 2 suites passed` |
| G4 | T024 | 2026-12-05 | `xcodebuild … build` | Pass, 0 warnings | `** BUILD SUCCEEDED **`; result bundle: `warningCount 0`, `errorCount 0` |
| G5, G6 | T024 | 2026-12-05 | the three `grep` commands of plan.md | Pass | no matches |
| G7 | T024 | 2026-12-05 | `xcodebuild … test` | Pass, 0 warnings | `** TEST SUCCEEDED **`; 9 passed, 0 failed; `warningCount 0`, `errorCount 0` |

## Manual checks

| Check | Task | Date | Steps run | Expected | Observed | Result | Screenshot |
|---|---|---|---|---|---|---|---|
| M1 | T019 | 2026-12-05 | MacBookPro18,3 alone: started NEO; visited 3 Spaces; opened 2 apps in full screen; turned "Automatically hide and show the menu bar" on and off | quickstart M1 | NEO placed 0.15 s after `open -n` (22:01:21.137 → log "Placed NEO (notchWing) on display 1" at 22:01:21.284); black wing right of the notch, merged with it, *Unknown* face; nothing left of or below the notch; visible on every Space, over both full-screen apps and with the menu bar hidden and shown (owner: "OK" for each step) | Pass | [m1-notch-wing-unknown.png](evidence/m1-notch-wing-unknown.png) |
| M2 | T024 | 2026-12-06 | The ten changes of the M2 table given to the owner (connect the external display; make it main; close and open the lid; "More Space" on the external display; "More Space" on the MacBook and back; MacBook main again; move the external display in the arrangement; disconnect), about 14:24–14:26 | quickstart M2 | Owner: "Las 10 pruebas estan OK": NEO fully visible after every change, notch wing on the built-in display and a pill on the external display with the lid closed. Unified log, category `layout`: 6 bursts of `NSApplicationDidChangeScreenParametersNotification`, each followed by exactly one placement 0.22–0.53 s after the burst's first notification (14:24:42.277 → 42.752 wing on 1; 14:25:07.627 → 08.148 **pill on 3**; 14:25:16.826 → 17.150 wing on 1; 14:25:22.130 → 22.349 wing on 1; 14:25:46.518 → 47.043 wing on 1; 14:25:57.596 → 58.118 wing on 1); no "No placement" entry. The log has 6 bursts for 10 changes, so it cannot be matched step by step: some changes were coalesced or produced no separate notification. One more placement at 14:23:27.430 has no logged notification before it; cause unknown, harmless. External display model not recorded. No coordinate correction needed (R3 unchanged) | Pass | no screenshot |
| M3 | T019 | 2026-12-05 | 20 clicks on menu bar items, status items and windows around NEO, plus clicks on NEO; checked Dock and Command-Tab | quickstart M3 | Every click reached its target; clicks on NEO did not change the active app; no Dock icon, not in Command-Tab (owner: "OK") | Pass | — |
| M4 | T061 | | | quickstart M4 | | | |
| M5 | T061 | | | quickstart M5 | | | |
| M6 | T061 | | | quickstart M6 | | | |
| M7 | T061 | | | quickstart M7 | | | |
| M8 | T069 | | | quickstart M8 | | | |
| M9 | T019, T061 | 2026-12-05 | Second-launch step only (T019): `open -n -W NEO.app` while NEO ran | quickstart M9 | The second instance quit by itself (`open -W` returned, exit 0; one NEO process, pid 23833); log category `app`: "Another NEO is already running; this instance quits". Sleep/wake, appearance and wallpaper steps stay with T061 | Partial (T019 part passes) | — |

## Task log

Evidence for tasks that are not gates or manual checks.

| Task | Date | Evidence |
|---|---|---|
| T001 | 2026-12-05 | This file, with the sections T001 lists |
| T002 | 2026-12-05 | The owner asked for one commit of the whole working tree (see *Owner approvals*). It is the repository's first commit, made on the new branch `feature/001-notch-prototype` so that nothing is committed straight to `main`; `main` has no commit yet. Nothing was pushed (the repository has no remote) |
| T003 | 2026-12-05 | Directories created: `macos/NEOKit/Sources/{NEOCore,AIDevClient}`, `macos/NEOKit/Tests/{NEOCoreTests,AIDevClientTests}`, `macos/NEO`, `macos/NEOTests`, `scripts`, `fixtures/ai-dev/v0.5.2`, `fixtures/fake-ai-dev/synthetic`, `specs/001-notch-prototype/evidence` |
| T004 | 2026-12-05 | `macos/NEOKit/Package.swift` (tools 6.0, macOS 14, products `NEOCore` and `AIDevClient`, Swift 6 mode, no dependencies) and the two placeholder sources; G2 |
| T005 | 2026-12-05 | `.swift-format` = output of `swift format dump-configuration` (swift-format 6.4.4: 2-space indentation, line length 100); G1 |
| T006 | 2026-12-05 | `macos/NEO.xcodeproj/project.pbxproj` (objectVersion 77; synchronized groups `NEO` and `NEOTests`; local package `NEOKit`; `knownRegions = (en, es, Base)`) and the shared scheme `NEO.xcscheme` (builds `NEO`, tests `NEOTests`) |
| T007 | 2026-12-05 | `macos/NEO/NEOApp.swift`; `xcodebuild -list` shows targets `NEO`, `NEOTests` and schemes `AIDevClient`, `NEO`, `NEOCore` (Xcode generates the two package schemes); G4 and G7 (build only). Built `NEO.app` Info.plist: `CFBundleIdentifier io.github.germanmunozs.neo`, `CFBundleDisplayName NEO`, `LSUIElement true`, `NSPrincipalClass NSApplication`, `LSMinimumSystemVersion 14.0`, `CFBundleShortVersionString 0.1.0`. `codesign -dv`: `Signature=adhoc`, `flags=0x2(adhoc)`, no team; no App Sandbox entitlement (the Debug build carries only Xcode's test-manager entitlements) |
| T008 | 2026-12-05 | `macos/NEOKit/Sources/NEOCore/NEOStatus.swift` (`NEOState`, `UnknownReason` with the ten cases of data-model.md, `NEOStatus` with `initial` = unknown/`nothingChosen`; no user-facing text); placeholder `NEOCore.swift` deleted; `swift build` exit 0, 0 warnings |
| T009 | 2026-12-05 | `macos/NEOTests/SingleInstanceTests.swift`: the five cases T009 lists plus "the list may contain this instance itself", "both launch dates missing", "of three instances only the first stays" and test-host detection. Before T010, `xcodebuild … test` failed for the expected reason: exit 65, `error: cannot find 'SingleInstance' in scope` |
| T010 | 2026-12-05 | `macos/NEO/NEOApp.swift`: entry point, `AppDelegate` (single-instance check in `applicationWillFinishLaunching`, skipped as test host), `AppEnvironment.isTestHost`, `Log.app` (`os.Logger`, subsystem `io.github.germanmunozs.neo`, category `app`), pure `SingleInstance.shouldQuit(own:others:)`. `xcodebuild … test`: 9/9 passed. Smoke check on this Mac: `open -n NEO.app` twice; the second instance quit on its own (`open -n -W` returned, one NEO process left), unified log: "Another NEO is already running; this instance quits"; under `xcodebuild test` the log shows "Running as the test host of NEOTests; launch checks skipped". The full M9 check stays with T019/T061 |

## Deviations

| Date | Task | What changed and why | Document updated |
|---|---|---|---|
| 2026-12-05 | T004 | `Package.swift` declares no test targets yet: SwiftPM warns about a target without sources and G2 allows no warning. `NEOCoreTests` is declared by T011 and `AIDevClientTests` by T036, together with their first test file | tasks.md T004, T011, T036 |
| 2026-12-05 | T007 | Xcode disables the Hardened Runtime when it signs ad hoc (build note "Disabling hardened runtime with ad-hoc codesigning"): the setting is on, but the local signature has no runtime flag until ANP-29 gives a signing identity. T071 expects the flag; open for the owner to decide before T071 | research.md R1 *Outcome*, plan.md *Constraints* |
| 2026-12-05 | T011, T012 | Rectangles in `NEOCore` are a `LayoutRect` of `Double`s, not `CGRect`: with only `import Foundation` (CLAUDE.md §6) `CGRect` has no `Equatable` conformance, which lives in CoreGraphics. The app converts `CGRect` ↔ `LayoutRect` in `ScreenReader.swift` | data-model.md unchanged (field names kept); this row |
| 2026-12-05 | T011, T012 | The notch's edges are `frame.minX + auxiliaryTopLeft.width` and `frame.maxX − auxiliaryTopRight.width`: only the auxiliary areas' widths are used, so the result does not depend on the coordinate space `NSScreen` reports them in. Pinned by a test; still checked on hardware in M1/M2 | research.md R3 *Amended* |
| 2026-12-05 | T018 | The first G5 `grep` searched `macos/NEOKit/.build` (SwiftPM build products, git-ignored), which matched `zsh`/`-c` in generated build manifests. It now excludes `.build` | plan.md G5 command |
| 2026-12-05 | T021 | The pill's bottom corners use `cornerRadius = h / 2` (a half-stadium hanging from the top edge); the documents fix the wing's radius (`h / 3`) but not the pill's | this row |

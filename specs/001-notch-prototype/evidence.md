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
| G2 | T008 | 2026-12-05 | `swift build --package-path macos/NEOKit` | Pass, 0 warnings | `Build complete!` |
| G4 | T010 | 2026-12-05 | `xcodebuild … build` | Pass, 0 warnings | `** BUILD SUCCEEDED **` |
| G5 | T010 | 2026-12-05 | the two G5 `grep` commands of plan.md | Pass | no matches (exit 1) |
| G6 | T010 | 2026-12-05 | the G6 `grep` command of plan.md | Pass | no matches (exit 1) |
| G7 | T010 | 2026-12-05 | `xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' test` | Pass, 0 warnings | 9 tests, 9 passed, 0 failed, 0 skipped (result bundle); `warningCount 0`, `errorCount 0` |

## Manual checks

| Check | Task | Date | Steps run | Expected | Observed | Result | Screenshot |
|---|---|---|---|---|---|---|---|
| M1 | T019 | | | quickstart M1 | | | |
| M2 | T024 | | | quickstart M2 | | | |
| M3 | T019 | | | quickstart M3 | | | |
| M4 | T061 | | | quickstart M4 | | | |
| M5 | T061 | | | quickstart M5 | | | |
| M6 | T061 | | | quickstart M6 | | | |
| M7 | T061 | | | quickstart M7 | | | |
| M8 | T069 | | | quickstart M8 | | | |
| M9 | T019, T061 | | | quickstart M9 | | | |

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

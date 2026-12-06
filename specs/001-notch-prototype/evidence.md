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
| ai-dev | v0.5.2 (commit 6b0c92a684d1, go1.27.4, darwin/arm64) in `~/.local/bin/ai-dev`, installed 2026-12-06 (T025) |
| External display | to be recorded in M2 |

## Owner approvals

Declared, unauthenticated assertions, with the owner's words.

| Date | Question | Owner's answer |
|---|---|---|
| 2026-12-05 | Apply the third analysis pass's fixes and start `/speckit-implement` with Phase 1? | "Sí, aplícalas" |
| 2026-12-05 | T019: run M1, M3 and the second-launch step of M9 on the MacBook with a notch | "Sí, hagamos T019"; results: "1.- OK … 7.- OK" with a screenshot |
| 2026-12-06 | T024: run quickstart M2 (10 display changes) | "Las 10 pruebas estan OK" |
| 2026-12-06 | T025: run `sh ~/Developer/ai-dev/scripts/install.sh --version v0.5.2` (downloads the release from GitHub)? | "Sí, ejecútalo tú" |
| 2026-12-06 | T061: M4–M7 and the wake step of M9 | ran each step with Claude; M4: "Sí, al instante"; M7: "A Reposo, B Desconocida, C Esperando revisión"; M9: "Listo, ya desperté el Mac" |
| 2026-12-06 | T069: M8 | "1 y 2 OK, ya salí de NEO"; "VoiceOver no llega a neo, se quedo en la app de claude, los textos estan OK" |
| 2026-12-06 | T075: approve VoiceOver not reaching NEO (US4 scenario 3, FR-019's VoiceOver part) as an exception to constitution principle V for this prototype, to be resolved in ANP-32? | "Sí, apruébala" |
| 2026-12-06 | T073: M9 appearance and wallpaper steps | "Sí, los hago ahora"; result: "Todo negro, OK" |
| 2026-12-06 | T077: commit the Phase 7 work as `fix(macos): bound captured output, re-locate a removed ai-dev, finish spec 001 polish (ANP-7, ANP-9, 001 T070-T075)` and push? | "Sí, commit y push" (commit `01e1ad2`) |
| 2026-12-06 | Bugfix: how to take `--` before the feature id through SDD; approve the amendments; commit, push and open the pull request | "Hagamos el bugfix del `--` antes del id"; "Amend spec 001"; "Sí, apruébalas"; "Sí, ábrelo" |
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
| T025 | 2026-12-06 | `sh ~/Developer/ai-dev/scripts/install.sh --version v0.5.2` (script read first; ai-dev at f69144f): "Checksum verified.", "Provenance attestation verified.", "Installed /Users/german/.local/bin/ai-dev", exit 0. `~/.local/bin/ai-dev version --format json`: `{"schema_version":"ai-dev.version/v1","version":"v0.5.2","commit":"6b0c92a684d10340c239f116e38481f29546393f","commit_time":"2026-12-03T11:58:21Z","go_version":"go1.27.4","platform":"darwin/arm64"}`, exit 0 |
| T026 | 2026-12-06 | `scripts/capture-fixtures.sh`. Before writing it, ai-dev v0.5.2 was probed in a scratch project: `workflow approve` to `specified` without `spec.md` → `artifacts_missing`; with the artifacts, `specified → planned → tasked → implemented → approved` all `transition_applied`; `workflow abandon … abandoned` → `transition_applied`; a whitespace id → usage, exit 2 |
| T027 | 2026-12-06 | `scripts/capture-fixtures.sh ~/.local/bin/ai-dev` → "Captured ai-dev v0.5.2 into …/fixtures/ai-dev/v0.5.2", exit 0. `README.md`, `README.es.md`, `version/` and ten `workflow-state/<case>/`, each with exactly `argv`, `stdout`, `stderr`, `exit`; exits: the seven states 0, `feature-unknown` and `state-invalid` 1, `usage-whitespace-id` 2; no `neo-fixtures.*` directory left in `$TMPDIR`. `--keep-project` built a sample whose `workflow state` answers match the fixtures |
| T028, T029 | 2026-12-06 | `fixtures/fake-ai-dev/ai-dev` and READMEs; synthetic `version-too-old`, `version-devel` (from the real T027 `version` output), `not-json`, `state-exit-mismatch`, with READMEs labeling them hand-written |
| T030–T039 | 2026-12-06 | Package tests written first; `swift test` then failed to build (`cannot find 'WorkflowState' in scope`, and the other new types) |
| T040–T048 | 2026-12-06 | NEOCore: `WorkflowState`, `SemanticVersion`, `AIDevReports`, `PlainText`, `Observation` (`ObservationTarget`, `ObservationResult`), `StateEngine`. AIDevClient: `ProcessRunner`, `AIDevLocator`, `AIDevClient`. 75 package tests pass |
| T049–T054 | 2026-12-06 | App tests written first; `xcodebuild test` then failed to build (`cannot find 'ObservationSettings'`, `'StatusText'`, `'StatusMenu' in scope`) |
| T055–T059 | 2026-12-06 | `ObservationSettings`, `StatusText`, `Localizable.xcstrings`, `StatusRefresher`, `StatusMenu`, wiring. Smoke run: `defaults write io.github.germanmunozs.neo observation.projectPath <--keep-project sample>`, `… observation.featureID implemented`; unified log: 14:53:15.557 "Placed NEO (notchWing) on display 1", 14:53:15.607 "Status awaitingReview for <private>" |
| T062–T064 | 2026-12-06 | Menu and accessibility tests written first; `xcodebuild test` then failed to build (`NEOHostingView` has no member `show`, `statusText`, `onPress`) |
| T065–T068 | 2026-12-06 | Full menu, `TargetDialogs`, accessibility of `NEOHostingView`, 10 new catalog keys; `xcodebuild test` 39/39 |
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
| G1 | T048, T060 | 2026-12-06 | `swift format lint --strict --recursive macos/` | Pass | exit 0 (after `swift format --in-place`; two `snake_case` decoding members were renamed with `CodingKeys`) |
| G2 | T048, T060 | 2026-12-06 | `swift build --package-path macos/NEOKit` and `… --build-tests` | Pass, 0 warnings | `Build complete!` |
| G3 | T048, T060 | 2026-12-06 | `swift test --package-path macos/NEOKit` | Pass | `Test run with 45 tests in 8 suites passed` (NEOCoreTests) and `Test run with 30 tests in 3 suites passed` (AIDevClientTests); 5 runs in a row before the last test changes, 3 after |
| G4 | T060 | 2026-12-06 | `xcodebuild … build` | Pass, 0 warnings | `** BUILD SUCCEEDED **`; result bundle: `warningCount 0`, `errorCount 0` |
| G5, G6 | T060 | 2026-12-06 | the three `grep` commands of plan.md | Pass | no matches. A first run matched `#!/bin/sh` scripts that ProcessRunner and locator tests wrote; the tests were rewritten without shell scripts (see *Deviations*) |
| G7 | T060 | 2026-12-06 | `xcodebuild … test` | Pass, 0 warnings | `** TEST SUCCEEDED **`; 32 passed, 0 failed (result bundle); `warningCount 0`, `errorCount 0`; run 3 times |
| G1, G2, G3 | T069 | 2026-12-06 | `swift format lint --strict …`, `swift build`, `swift test` | Pass, 0 warnings | lint exit 0; `Build complete!`; 45 + 30 tests pass |
| G4 | T069 | 2026-12-06 | `xcodebuild … build` | Pass, 0 warnings | `** BUILD SUCCEEDED **`; `warningCount 0`, `errorCount 0` |
| G5, G6 | T069 | 2026-12-06 | the three `grep` commands of plan.md | Pass | no matches |
| G7 | T069 | 2026-12-06 | `xcodebuild … test` | Pass, 0 warnings | `** TEST SUCCEEDED **`; 39 passed, 0 failed; `warningCount 0`, `errorCount 0`; run twice |
| G1–G7 | T070 | 2026-12-06 | every gate on the final tree (HEAD `cb51e5f`): lint; `swift build` and `--build-tests`; `swift test`; `xcodebuild … clean build`; the three `grep` commands; `xcodebuild … test` | Pass, 0 warnings | lint exit 0; `Build complete!`, 0 warnings; 45 + 30 package tests pass; `** BUILD SUCCEEDED **` with `warningCount 0`, `errorCount 0`; no `grep` match; `** TEST SUCCEEDED **`, 39 passed, 0 failed, 0 skipped, `warningCount 0` |
| FR-023 / IV | T071 | 2026-12-06 | `codesign -d --entitlements - --verbose=2`, `plutil -p Info.plist`, `grep -rnE 'URLSession\|NWConnection\|import Network' macos/` | Pass for Release; see note | **Release** build (`-configuration Release`): `flags=0x10002(adhoc,runtime)` (hardened runtime on), `Signature=adhoc`, no team, one entitlement `com.apple.security.get-task-allow = true` (development signing), no App Sandbox entitlement. **Debug** build: `flags=0x2(adhoc)` (no runtime flag) and Xcode's test-manager entitlements (`get-task-allow`, temporary exceptions for `testmanagerd`). Both: `LSUIElement = true`, 0 `…UsageDescription` keys. Network `grep`: no match. `get-task-allow` must be false for notarization (ANP-29) |
| G1–G7 | T074 | 2026-12-06 | every gate after the review fixes: `swift format --in-place` then lint; `swift build --build-tests`; `swift test`; `xcodebuild … clean build`; the three `grep` commands; `xcodebuild … test` | Pass, 0 warnings | lint exit 0; `Build complete!`; 45 + 31 package tests pass (new `removedWhileRunning`); `** BUILD SUCCEEDED **`, `warningCount 0`, `errorCount 0`; no `grep` match; `** TEST SUCCEEDED **`, 39 passed, 0 failed, 0 skipped, `warningCount 0` |
| G1–G7 | T083 | 2026-12-06 | `scripts/ci-gates.sh` on branch `bugfix/001-feature-id-separator` after T078–T082 | Pass, 0 warnings | exit 0: lint clean; `Build complete!`; 46 + 32 package tests pass (new `realOptionLikeID`, `optionLikeID`; `realCasesPresent` checks `--` in every real argv); `** BUILD SUCCEEDED **`, `warningCount 0`; no `grep` match; `** TEST SUCCEEDED **`, `warningCount 0`. Before T081–T082 the package tests failed as expected: 3 failures (`queryArgv`, `optionLikeID`, `exitCodeAndStandardError`) |

## Manual checks

| Check | Task | Date | Steps run | Expected | Observed | Result | Screenshot |
|---|---|---|---|---|---|---|---|
| M1 | T019 | 2026-12-05 | MacBookPro18,3 alone: started NEO; visited 3 Spaces; opened 2 apps in full screen; turned "Automatically hide and show the menu bar" on and off | quickstart M1 | NEO placed 0.15 s after `open -n` (22:01:21.137 → log "Placed NEO (notchWing) on display 1" at 22:01:21.284); black wing right of the notch, merged with it, *Unknown* face; nothing left of or below the notch; visible on every Space, over both full-screen apps and with the menu bar hidden and shown (owner: "OK" for each step) | Pass | [m1-notch-wing-unknown.png](evidence/m1-notch-wing-unknown.png) |
| M2 | T024 | 2026-12-06 | The ten changes of the M2 table given to the owner (connect the external display; make it main; close and open the lid; "More Space" on the external display; "More Space" on the MacBook and back; MacBook main again; move the external display in the arrangement; disconnect), about 14:24–14:26 | quickstart M2 | Owner: "Las 10 pruebas estan OK": NEO fully visible after every change, notch wing on the built-in display and a pill on the external display with the lid closed. Unified log, category `layout`: 6 bursts of `NSApplicationDidChangeScreenParametersNotification`, each followed by exactly one placement 0.22–0.53 s after the burst's first notification (14:24:42.277 → 42.752 wing on 1; 14:25:07.627 → 08.148 **pill on 3**; 14:25:16.826 → 17.150 wing on 1; 14:25:22.130 → 22.349 wing on 1; 14:25:46.518 → 47.043 wing on 1; 14:25:57.596 → 58.118 wing on 1); no "No placement" entry. The log has 6 bursts for 10 changes, so it cannot be matched step by step: some changes were coalesced or produced no separate notification. One more placement at 14:23:27.430 has no logged notification before it; cause unknown, harmless. External display model not recorded. No coordinate correction needed (R3 unchanged) | Pass | no screenshot |
| M3 | T019 | 2026-12-05 | 20 clicks on menu bar items, status items and windows around NEO, plus clicks on NEO; checked Dock and Command-Tab | quickstart M3 | Every click reached its target; clicks on NEO did not change the active app; no Dock icon, not in Command-Tab (owner: "OK") | Pass | — |
| M4 | T061 | 2026-12-06 | Samples built with `scripts/capture-fixtures.sh --keep-project` (`m4a`, `m4b`, `m4c`), NEO pointed with `defaults write`. (a) Owner ran `ai-dev workflow approve --approver fixtures@example.invalid --reason "M4 test" implemented approved` in `m4a` and waited. (b) Same in `m4b` with "Refresh Now", repeated in `m4c` because the first try was caught by the 30 s cycle | quickstart M4 | (a) approve 14:58:51 → log "Status idle" 14:58:52.450 (30 s cycle; 1.5 s). (b, `m4b`) approve 14:59:47 → idle at 14:59:54.451 by the 30 s cycle, before the click; the clicks refreshed at 15:00:10.060 and 15:00:14.756 (off cycle). (b, `m4c`) approve 15:02:05 → idle at 15:02:10.395, off the :26/:56 cycle, i.e. by "Refresh Now"; owner: the face changed "al instante". The click instant is not logged, so "within 2 s of the click" rests on the owner's observation; every logged refresh ended in under 1 s | Pass | [m7-1](evidence/m7-1-awaiting-review-menu-es.png) shows the menu |
| M5 | T061 | 2026-12-06 | Owner moved `~/.local/bin/ai-dev` to `ai-dev.off` (no ai-dev in `/opt/homebrew/bin` or `/usr/local/bin`); NEO restarted with `open -n` at 15:02:44; owner moved it back at 15:03:15 | quickstart M5 | 15:02:44.964 `aidev` "ai-dev was not found", 15:02:44.975 "Status unknown" (under 1 s). Back to the real state ("Status idle") at 15:03:16.553, 1.5 s after restoring | Pass | — |
| M6 | T061 | 2026-12-06 | `cp -Rp m4a m4a-copy` before M4; `diff -r m4a-copy m4a` after the session (NEO queried `m4a` for several minutes) | quickstart M6 | Only `specs/implemented/workflow-state.json` differs: `state` implemented → approved and one human gate (`implemented → approved`, `decided_at` 2026-12-06T17:58:51Z = 14:58:51 local, reason "M4 test"), i.e. the owner's own approval | Pass | — |
| M7 | T061 | 2026-12-06 | Owner took screenshots of the three faces (feature `implemented`, `draft`, `999-no-existe` of sample `m7`); the faces were cropped without the menu text, converted to gray with `sips --matchTo` (Generic Gray profile), shuffled and sent to the owner as A, B, C | quickstart M7 | Owner: "A Reposo, B Desconocida, C Esperando revisión" — all three correct (A idle, B unknown, C awaiting review). The full screenshots also show the Spanish menu: "implemented espera tu revisión", "draft está en draft: nada que hacer", "999-no-existe no existe en este proyecto", "Actualizar ahora" | Pass (3 of 3) | [A](evidence/m7-face-A-gray.png), [B](evidence/m7-face-B-gray.png), [C](evidence/m7-face-C-gray.png), [1](evidence/m7-1-awaiting-review-menu-es.png), [2](evidence/m7-2-idle-menu-es.png), [3](evidence/m7-3-unknown-menu-es.png) |
| M8 | T069 | 2026-12-06 | With NEO in Spanish (the Mac's language) and sample `m8`: (1) Choose Project… → `m8`; (2) Feature… → `implemented`, OK, and Cancel; (3) Quit NEO, then reopen; (4) VoiceOver (Cmd+F5), try to reach NEO; (5) read every menu item and dialog | quickstart M8 | (1, 2) owner: "OK": the path shows in the menu, the status changes at once, focus returns to the previous app after each dialog, Cancel keeps the id. (3) no NEO process after "Salir de NEO"; preferences hold `m8` and `implemented`; reopened at 15:26:09.887, "Status awaitingReview" at 15:26:09.927. (4) owner: "VoiceOver no llega a neo, se quedo en la app de claude": VoiceOver cannot reach NEO's non-activating panel of an agent app. (5) owner: "los textos estan OK" | Pass with limitation: VoiceOver does not reach NEO (plan.md *Risks* fallback applied, see *Deviations*) | — |
| M9 | T019, T061 | 2026-12-05 | Second-launch step only (T019): `open -n -W NEO.app` while NEO ran | quickstart M9 | The second instance quit by itself (`open -W` returned, exit 0; one NEO process, pid 23833); log category `app`: "Another NEO is already running; this instance quits". Wake step (T061, 2026-12-06): owner put the Mac to sleep; `pmset -g log`: sleep 15:10:19, full wake 15:10:31; NEO log: 15:10:31.561 `layout` "Received NSWorkspaceDidWakeNotification", 15:10:31.562 `app` "Refreshing after wake", 15:10:31.599 "Status unknown" (feature `999-no-existe`), not at the next 30 s cycle; NEO re-placed after the wake's screen changes. Appearance and wallpaper steps (T073, 2026-12-06): NEO restarted at 15:45:36 from the build with the review fixes; the owner switched Dark → Light → Dark in System Settings > Appearance and set a light and a dark wallpaper; owner: "Todo negro, OK" (NEO's area stayed black in every case) | Pass | — |

## Traceability (T072)

| Requirement | Proved by |
|---|---|
| FR-001 | `NotchLayoutTests` (wing invariants); M1 |
| FR-002 | `PillLayoutTests` (pill size, top, centering, fallback height); M2 (lid closed) |
| FR-003 | `PillLayoutTests` (display choice cases); M2 |
| FR-004 | M1 (Spaces, full-screen apps, hidden menu bar) |
| FR-005 | `PillLayoutTests` (invariants table: never off-screen); M2 (every relayout within 0.53 s) |
| FR-006 | M3 (clicks pass through, NEO never active); M8 (focus returns after each dialog) |
| FR-007 | M3 (no Dock icon, not in Command-Tab); T071 (`LSUIElement = true`) |
| FR-008 | Code review (public AppKit/SwiftUI/Foundation/CoreGraphics only); T071 |
| FR-009 | `SingleInstanceTests`; M9 second-launch step |
| FR-010 | `AIDevClientTests.queryArgv` (exact argv); `AIDevClientTests.realCases`; G5/G6 |
| FR-011 | `ProcessRunnerTests.argvExact`, `argvNewline`; G5 |
| FR-012 | `AIDevLocatorTests`; `AIDevClientTests.notFoundThenFound`; M5 |
| FR-013 | `SemanticVersionTests`; `AIDevReportsTests` (version cases); `AIDevClientTests.versions`, `versionCached` |
| FR-014 | `AIDevReportsTests`; `StateEngineTests`; `AIDevClientTests.realCases`, `idMismatch`, `unreadableQueries` |
| FR-015 | `StatusRefresherTests`; M4 (30 s cycle and "Refresh Now"); M9 wake step |
| FR-016 | `ProcessRunnerTests.timeout`, `killAfterGrace`; `AIDevClientTests.queryTimeout` |
| FR-017 | G5 third `grep`; `AIDevClientTests.queryArgv`; M6 |
| FR-018 | `PlaceholderFace` (three drawings); M7 (3 of 3) |
| FR-019 | `StatusMenuTests`, `AccessibilityTests`; M8. **VoiceOver part not met**: VoiceOver does not reach the panel (plan fallback, *Deviations*) |
| FR-020 | `PlainTextTests`; `StatusTextTests.plainText`; `StatusMenuTests.sanitized`, `projectLine` |
| FR-021 | `StatusMenuTests` (full menu, both languages, actions); M8 |
| FR-022 | `ObservationSettingsTests`; `StatusRefresherTests.updateTarget`; M8 (choose, quit, restart) |
| FR-023 | T071 (no sandbox, no usage keys, no network API); G5 |
| FR-024 | `StatusTextTests`, `StatusMenuTests`, `LocalizationCatalogTests`; M7/M8 screenshots and owner's Spanish pass |
| SC-001 | M1 (placed 0.15 s after launch; every check visible) |
| SC-002 | M2 (10 changes, 6 logged bursts, each relayout 0.22–0.53 s) |
| SC-003 | M3 |
| SC-004 | `StateEngineTests.endToEnd` (9 real cases); `AIDevClientTests.realCases` through the fake replaying real outputs; M4/M7 against the live ai-dev |
| SC-005 | M4 (1.5 s by the cycle; "Refresh Now" observed instant by the owner) |
| SC-006 | M5 (under 1 s); `AIDevClientTests.versions` (too old → *Unknown* reason) |
| SC-007 | M6 (`diff -r`); `AIDevClientTests.projectUnchanged`; `ProcessRunnerTests.noFileCreated`; G5 |
| SC-008 | M7 (3 of 3) |

## Code review (T074)

`/code-review` at high effort on the branch `feature/001-notch-prototype` against `dev`, 2026-12-06.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | important | `ProcessRunner`: after a stream passed the 1 MiB cap its bytes were still appended until the run ended, so a grandchild holding the pipe could grow NEO's memory without bound for up to `drainGrace` | Fixed: `Buffers` keeps at most `limit + 1` bytes per stream and drops the rest; the `ProcessRunnerTests` overflow cases still pass |
| 2 | nit | `AIDevClient`: when ai-dev was removed while NEO ran, the next refresh said "Could not read the ai-dev version" (or "exit code -1"), and "not found" came only 30 s later | Fixed: the Locate step forgets a remembered path that is no longer a regular executable and searches again in the same refresh. Test first: `AIDevClientTests.removedWhileRunning` failed before the fix and passes after |
| 3 | nit | `NEOHostingView.showMenuBelow` anchored the menu at `bounds.minY - 4`, the top edge in the flipped `NSHostingView` | Fixed: uses `bounds.maxY + 4` when flipped. Not checkable by hand yet (VoiceOver cannot reach NEO, M8) |
| 4 | nit | A feature id starting with `-` (for example `--help`) is read by ai-dev as an option, not as an id; NEO stays read-only and shows *Unknown* with a misleading reason | **Fixed on 2026-12-06** (owner: "Hagamos el bugfix del `--` antes del id"; spec 001 amended, tasks T078–T085, branch `bugfix/001-feature-id-separator`): NEO now runs `workflow state --format json -- <id>`; M-check T084 with the real ai-dev passes. Original note: ai-dev v0.5.2 accepts `--` (`workflow state --format json -- --help` → `feature_unknown`, exit 1), but adding it changes the argv contract (FR-010, contracts/ai-dev-consumption.md, the fixtures' `argv`, the fake) and v0.4.0 support is unverified |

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
| T078 | 2026-12-06 | `scripts/capture-fixtures.sh` captures `workflow state --format json -- <id>` and the new case `option-like-id` (id `--help`). Ran with ai-dev v0.5.2 (`~/.local/bin/ai-dev`): `diff -r` against the previous capture shows only a `--` line added to each `workflow-state/*/argv` and the new directory; every `stdout`, `stderr`, `exit` and both READMEs are byte-identical. `option-like-id`: `{"feature_id":"--help","outcome":"feature_unknown"}`, exit 1, empty stderr |
| T079 | 2026-12-06 | `Fixtures.swift` `realCasesPresent` requires `workflow state --format json --` before the id in every real case, `option-like-id` included; `AIDevReportsTests.realOptionLikeID` |
| T080 | 2026-12-06 | `AIDevClientTests.queryArgv` and `ProcessRunnerTests` expect `--`; new `AIDevClientTests.optionLikeID`. Before T081–T082: 3 failures (see G1–G7 row T083) |
| T081 | 2026-12-06 | `fixtures/fake-ai-dev/ai-dev` accepts exactly 6 arguments ending in `-- <id>`; the old form gets the usage line, exit 2 (checked by hand: `workflow state --format json draft` → exit 2; `… -- draft` → the `draft` case, exit 0) |
| T082 | 2026-12-06 | `AIDevClient.observe` runs `["workflow", "state", "--format", "json", "--", featureID]`; doc comment in `AIDevReports.swift` |
| T084 | 2026-12-06 | Built `NEO.app` (Debug) from the branch and restarted it at 16:36:20 on sample `m8`. The owner chose Feature… → `--help` → OK in NEO's menu. Unified log: `Status unknown` at 16:37:24.184 with **no** `aidev` failure entry, i.e. ai-dev returned a valid report (failures are logged, R19); preferences now hold `observation.featureID = --help`. Owner, reading the menu's first line: "No existe en proyecto" (the `featureUnknown` reason, "--help no existe en este proyecto") |

## Deviations

| Date | Task | What changed and why | Document updated |
|---|---|---|---|
| 2026-12-05 | T004 | `Package.swift` declares no test targets yet: SwiftPM warns about a target without sources and G2 allows no warning. `NEOCoreTests` is declared by T011 and `AIDevClientTests` by T036, together with their first test file | tasks.md T004, T011, T036 |
| 2026-12-05 | T007 | Xcode disables the Hardened Runtime when it signs ad hoc (build note "Disabling hardened runtime with ad-hoc codesigning"): the setting is on, but the local signature has no runtime flag until ANP-29 gives a signing identity. T071 expects the flag; open for the owner to decide before T071. **Resolved by T071 (2026-12-06)**: only Debug builds lack the flag; the Release build carries it (`flags=0x10002(adhoc,runtime)`). Its `get-task-allow = true` entitlement goes with ANP-29 | research.md R1 *Outcome* and *Outcome (T071)*, plan.md *Constraints* |
| 2026-12-05 | T011, T012 | Rectangles in `NEOCore` are a `LayoutRect` of `Double`s, not `CGRect`: with only `import Foundation` (CLAUDE.md §6) `CGRect` has no `Equatable` conformance, which lives in CoreGraphics. The app converts `CGRect` ↔ `LayoutRect` in `ScreenReader.swift` | data-model.md *ScreenDescriptor and Placement* (T073) |
| 2026-12-05 | T011, T012 | The notch's edges are `frame.minX + auxiliaryTopLeft.width` and `frame.maxX − auxiliaryTopRight.width`: only the auxiliary areas' widths are used, so the result does not depend on the coordinate space `NSScreen` reports them in. Pinned by a test; still checked on hardware in M1/M2 | research.md R3 *Amended* |
| 2026-12-05 | T018 | The first G5 `grep` searched `macos/NEOKit/.build` (SwiftPM build products, git-ignored), which matched `zsh`/`-c` in generated build manifests. It now excludes `.build` | plan.md G5 command |
| 2026-12-05 | T021 | The pill's bottom corners use `cornerRadius = h / 2` (a half-stadium hanging from the top edge); the documents fix the wing's radius (`h / 3`) but not the pill's | data-model.md, research.md R4 (T073) |
| 2026-12-06 | T034, T044 | data-model's *Observation* is the Swift type `ObservationResult`: a type named `Observation` in `NEOCore` hides Swift's `Observation` module, and the `@Observable` macro in the app then fails to expand (`'Observable' is not a member type of enum 'NEOCore.Observation'`) | data-model.md *Observation* (T073; the concept keeps its name) |
| 2026-12-06 | T036 | Tests that need a child that ends on a foreign signal or ignores SIGTERM use `/bin/sleep` (signalled by the test, or stopped with SIGSTOP so SIGTERM stays pending and only SIGKILL ends it) instead of `#!/bin/sh` scripts, which the G5 `grep` flags | this row |
| 2026-12-06 | T052, T058 | `StatusMenu.makeMenu(for:projectPath:bundle:onRefresh:)` takes the "Refresh Now" action as a closure (default: nothing), so tests can trigger it. T062–T069 added the other actions the same way | research.md R6 (T073) |
| 2026-12-06 | T057 | Each published status is logged in category `app` (state public; feature id and reason `.private`), so M4/M9 timings come from the log | research.md R19 (T073) |
| 2026-12-06 | T069 | M8 showed that VoiceOver cannot reach NEO (a non-activating panel of an agent app; VoiceOver stayed in the frontmost app). plan.md *Risks* fallback applied: the status is exposed through the menu (its first, disabled line), which needs no code change. NEO's accessibility attributes (role button, label "NEO", value = status, press opens the menu) stay and are tested, but no VoiceOver user can reach them yet, so US4 acceptance scenario 3 and FR-019's VoiceOver part are **not met** in this prototype. A reachable design (for example a menu bar status item, or a global way to focus NEO) needs a decision and belongs to ANP-32 | research.md R6 *Outcome*; plan.md *Risks* (T073) |

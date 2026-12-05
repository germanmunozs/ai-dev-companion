# Quickstart: validating NEO Notch Prototype (feature 001)

How to prove each success criterion of [spec.md](spec.md). Automated checks first, then the manual
checks that need real hardware. Record each manual result, with date, Mac model, macOS version and a
screenshot where useful, in `specs/001-notch-prototype/evidence.md`.

## Prerequisites

- macOS 14 or later; Xcode 27 (Swift 6.4 toolchain).
- For the hardware checks: a MacBook with a notch, and an external display without one.
- ai-dev **v0.5.2** installed in `~/.local/bin` from the release, verified by ai-dev's own installer.
  The owner runs or approves this step (it downloads from GitHub):

  ```bash
  sh ~/Developer/ai-dev/scripts/install.sh --version v0.5.2
  ```

  ```bash
  ~/.local/bin/ai-dev version --format json
  ```

  Expected: `"schema_version":"ai-dev.version/v1"` and `"version":"v0.5.2"`.

## 1. Automated gates

```bash
swift format lint --strict --recursive macos/
swift build --package-path macos/NEOKit
swift test --package-path macos/NEOKit
xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' build
xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' test
```

Expected: no lint output; every test passes; `** BUILD SUCCEEDED **` with no compiler warnings and
`** TEST SUCCEEDED **`. The static checks of [plan.md](plan.md#quality-gates) (no shell, no ai-dev file
names, no state-changing command in app code) print nothing.

These cover SC-004 (every fixture case maps to the expected state), SC-006 (missing and too-old ai-dev)
and SC-007's "no shell, no project writes" through the fake ai-dev
([contracts/fixtures-and-fake.md](contracts/fixtures-and-fake.md)).

## 2. Capture or refresh the real fixtures

```bash
scripts/capture-fixtures.sh ~/.local/bin/ai-dev
```

Expected: `fixtures/ai-dev/v0.5.2/` with one directory per case and a `README.md` and `README.es.md` stating the version;
the temporary project is gone. Rerun `swift test` afterwards.

## 3. Run NEO

```bash
open "$(xcodebuild -project macos/NEO.xcodeproj -scheme NEO -showBuildSettings 2>/dev/null | awk -F' = ' '/ BUILT_PRODUCTS_DIR /{print $2}')/NEO.app"
```

Launch it from Finder at least once as well, to check that ai-dev is found without the shell's `PATH`.

## 4. Manual checks

| # | Criterion | Steps | Expected |
|---|---|---|---|
| M1 | SC-001 | On the MacBook alone: start NEO; visit 3 Spaces; open 2 apps in full screen; turn "Automatically hide and show the menu bar" on and off | Within 2 s of starting, NEO sits in a black wing right of the notch; visible in every case |
| M2 | SC-002 | Connect an external display; set it as main; close and open the lid; change scaling ("More Space"/"Larger Text"); disconnect — 10 changes in all | After each change, within 2 s, NEO is fully visible: notch wing on the built-in display when active, else a centered pill on the main display |
| M3 | SC-003 | Click 20 times on menu bar items, status items and windows around NEO | Every click reaches its target; NEO never becomes the active app; no Dock icon, not in Command-Tab |
| M4 | SC-005 | Create a sample project (below); point NEO at a feature in `implemented`; run `ai-dev workflow approve` to `approved` in that project; wait, then repeat using "Refresh Now" while no query is running | *Waiting for review* → *Idle* within 30 s; within 2 s with "Refresh Now" (a query already running is waited for first, up to 10 s) |
| M5 | SC-006 | Move `~/.local/bin/ai-dev` away temporarily; start NEO; move it back | *Unknown* "ai-dev was not found" within 5 s; back to the real state within 30 s of restoring it |
| M6 | SC-007 | Before M4, copy the sample project; after the session, compare (`diff -r`) | Only the change made by your own `workflow approve` differs |
| M7 | SC-008 | Take grayscale screenshots of the three faces; have the owner name them | 3 of 3 named correctly |
| M8 | US4, FR-024 | Use every menu item; quit and restart; turn VoiceOver on and reach NEO; repeat the menu and one *Unknown* reason with NEO in Spanish (`open -n <NEO.app> --args -AppleLanguages '(es)'`, or NEO's language in System Settings > General > Language & Region) | The status changes right after a project or feature is saved; choice persists across restarts; VoiceOver reads "NEO" and the status text; focus returns to the previous app after each dialog; in Spanish every menu item, dialog and status text reads naturally to the owner, and feature ids and state names stay verbatim |
| M9 | FR-009, FR-015, edge cases | Launch NEO a second time (`open -n` on the built app); put the Mac to sleep and wake it; switch between Light and Dark appearance and change the wallpaper | No second NEO appears; the status is refreshed right after waking (log category `app`), not at the next 30-second cycle; NEO's area stays black |

### Sample project for M4 and M6

`scripts/capture-fixtures.sh --keep-project DIR` builds the same throw-away project it uses for
capture (one feature per workflow state, approver `fixtures@example.invalid`) in `DIR` and keeps it.
Point NEO at `DIR` and type the feature id `implemented`.

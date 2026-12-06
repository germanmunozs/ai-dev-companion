# Research: NEO Notch Prototype (macOS)

**Feature**: [spec.md](spec.md) · **Plan**: [plan.md](plan.md) · **Date**: 2026-12-04

Each entry records a decision, why it was taken, and what else was considered. Entries marked
**verify on hardware** cannot be settled without a MacBook with a notch and an external display; the
quickstart lists the checks.

## Owner decisions taken during planning (2026-12-04)

Declared, unauthenticated assertions, recorded with the owner's words:

- **Bundle identifier `io.github.germanmunozs.neo`** ("io.github.germanmunozs.neo"). It is also the
  preferences domain and the logging subsystem.
- **Display name `NEO`** ("NEO").
- **Fixtures are captured from the ai-dev v0.5.2 release** ("Release v0.5.2"). Installing it is a step
  the owner approves before it runs.
- **FR-006 covers dialogs opened from NEO's menu** ("Sí, a los diálogos"); written into the spec.

## Owner decisions taken after `/speckit-analyze` (2026-12-05)

The owner approved the analysis remediation ("Sí, aplícalas"); declared, unauthenticated assertion.
Amended entries: R1 (test bundle), R4 (primary display wording), R7 (signals, reading after exit),
R8 (process `PATH` only), R11 (testable refresher), R14 (injectable defaults), R15 (Spanish now),
R18 (app-target tests).

A second analysis pass the same day, also approved ("Sí, aplícalas"), amended R5 (testable single-instance
rule with a tie rule), R6 (menu built by a testable function, accessibility attributes tested), R16 and
R17 (Spanish copies of the fixture READMEs) and R18.

## R1. Xcode project without a generator

- **Decision**: Hand-write a minimal `macos/NEO.xcodeproj` (one app target, one shared scheme) that uses
  a file-system synchronized group for `macos/NEO/` and a local package reference to `macos/NEOKit`.
  Build settings carry everything Info.plist needs (`GENERATE_INFOPLIST_FILE = YES`). *Amended
  2026-12-05*: the project also has a unit-test bundle `NEOTests` hosted by NEO.app (synchronized
  folder `macos/NEOTests/`, Swift Testing) in the scheme's test action; known regions `en` and `es`.
- **Rationale**: The owner chose "Swift package + Xcode app". Synchronized groups (Xcode 16+) add new
  source files without editing `project.pbxproj`, so the file stays small and rarely conflicts; this
  removes the main reason for XcodeGen. No new dependency.
- **Alternatives considered**: XcodeGen (rejected by the owner, adds a tool); a SwiftPM-only app
  assembled by a script (not a real Xcode target, harder to sign and notarize later); creating the
  project in Xcode's UI (fallback if the hand-written file fails `xcodebuild -list`).
- **Outcome (T007, 2026-12-05)**: Xcode 27.2 accepted the hand-written project: `xcodebuild -list` shows
  targets `NEO` and `NEOTests` (plus schemes `AIDevClient` and `NEOCore`, which Xcode generates for the
  local package's products), and `build` and `build-for-testing` succeed with 0 warnings. The fallback
  was not needed. Xcode disables the Hardened Runtime when it signs ad hoc (build note "Disabling
  hardened runtime with ad-hoc codesigning"): `ENABLE_HARDENED_RUNTIME = YES` is set, but the local
  build's signature has no runtime flag until a signing identity exists (ANP-29). This affects T071 and
  is open for the owner to decide before T071 runs.
- **Outcome (T071, 2026-12-06)**: the note above holds only for the **Debug** configuration. A Release
  build signed ad hoc carries the runtime flag (`codesign -dv`: `flags=0x10002(adhoc,runtime)`), no App
  Sandbox, and a single entitlement, `com.apple.security.get-task-allow = true`, which Xcode adds to
  locally signed builds; ANP-29 (Developer ID, notarization) removes it. Debug builds keep no runtime flag
  plus Xcode's test-manager entitlements. Evidence: `evidence.md`, T071.

## R2. Window: type, level and behavior

- **Decision**: A borderless `NSPanel` with `.nonactivatingPanel`, not key or main by default,
  `level = .statusBar`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary,
  .ignoresCycle]`, `hidesOnDeactivate = false`, transparent background, no shadow. The content is a
  SwiftUI view hosted in an `NSHostingView`.
- **Rationale**: `.statusBar` sits above the menu bar (`.mainMenu`) but below menus that the menu bar
  opens, so NEO never covers an open menu. The behaviors keep it on every Space and over full-screen
  apps (FR-004), out of Mission Control's window cycling, and the non-activating panel lets a click on
  NEO open its menu without activating the app (FR-006). Clicks on fully transparent pixels of a
  non-opaque window pass through to what is underneath.
- **Alternatives considered**: `.mainMenu + 1..3` (equivalent in practice, less self-explanatory);
  `.popUpMenu` or higher (would cover menus and alerts); a status item (`NSStatusItem`) alone (cannot
  merge with the notch). **Verify on hardware**: visibility over full-screen apps and with the menu
  bar set to hide (SC-001); the level is the one value expected to need tuning.

## R3. Notch detection and geometry

- **Decision**: A display has a notch when `NSScreen.safeAreaInsets.top > 0` and both
  `auxiliaryTopLeftArea` and `auxiliaryTopRightArea` are present. The notch is the gap between them,
  with height `safeAreaInsets.top`. NEO's window spans the notch plus a wing on its right whose width is
  `1.25 × notch height`, with rounded bottom corners (radius `notch height / 3`). The built-in display is
  identified with `CGDisplayIsBuiltin` on the `NSScreenNumber` of `deviceDescription`.
  The geometry is computed by a pure function in `NEOCore` (`NotchLayout`) from plain values that the
  app reads from `NSScreen`, so every case is unit-tested without hardware.
- **Rationale**: All public AppKit and CoreGraphics API (FR-008), available since macOS 12. Drawing
  black over the notch area itself is harmless (it has no pixels) and makes the wing merge with it.
- **Alternatives considered**: hard-coded notch sizes per Mac model (breaks with new models and with
  "More Space" scaling); private CoreGraphics calls (forbidden). **Verify on hardware**: the coordinate
  space of the auxiliary areas (the code converts them relative to `NSScreen.frame`; a unit test pins
  the conversion, and the quickstart checks alignment on a real notch).
- *Amended 2026-12-05 (T012)*: the code does not convert the auxiliary areas' origins at all. The notch's
  left edge is `frame.minX + auxiliaryTopLeft.width` and its right edge `frame.maxX −
  auxiliaryTopRight.width`; only the widths are used, so the result is the same whether `NSScreen`
  reports the areas relative to the screen or in the global space. `NotchLayoutTests` pins this; M1/M2
  still check the alignment on a real notch.

## R4. Choosing the display and following display changes

- **Decision**: `NotchLayout` chooses the active built-in display when it has a notch; otherwise the
  primary display (`NSScreen.screens.first`, the one set as main in System Settings > Displays; with
  "Displays have separate Spaces" every display shows a menu bar, so "the one with the menu bar" was
  ambiguous and FR-003 now says "primary"), as FR-003 states. On a display
  without a notch NEO is a pill centered at the top, `2.2 × h` wide and `h` high, where `h` is the menu
  bar height (`frame.maxY − visibleFrame.maxY`, or `NSStatusBar.system.thickness` when the menu bar is
  hidden); its bottom corners use radius `h / 2` (*amended 2026-12-05*, T021). The app recomputes the layout on `NSApplication.didChangeScreenParametersNotification` and on
  `NSWorkspace.didWakeNotification`, coalescing bursts with a 0.2 s delay, well inside FR-005's 2 s.
- **Rationale**: The notification covers connect, disconnect, arrangement, resolution and scaling
  changes; a closed lid removes the built-in display from `NSScreen.screens`, so the same rule moves
  NEO to the external display. A pure layout function makes "never off-screen" a unit-testable
  property: the result is always inside the chosen screen's frame.
- **Alternatives considered**: one NEO per display (the spec asks for exactly one); following the
  display with the mouse (unpredictable). **Verify on hardware**: SC-002's ten changes.

## R5. Agent app, single instance

- **Decision**: `INFOPLIST_KEY_LSUIElement = YES` (no Dock icon, not in the app switcher, FR-007). At
  launch, if `NSRunningApplication.runningApplications(withBundleIdentifier:)` lists another NEO that was
  launched earlier, the new one terminates immediately (FR-009). *Amended 2026-12-05*: the decision is a
  pure function of this instance's and the others' launch dates and process identifiers, tested in
  `NEOTests`: an instance quits when another one launched earlier, or at the same instant with a lower
  process identifier; a missing launch date counts as the latest.
- **Rationale**: Standard, public mechanisms; "earlier launch wins" with the process-identifier tie rule
  guarantees that exactly one of two instances started at the same moment survives.
- **Alternatives considered**: a lock file (needs cleanup after crashes); a distributed notification
  handshake (more code for the same result).

## R6. Menu, dialogs and focus

- **Decision**: A secondary click (or Control-click) on NEO pops up an `NSMenu` as a context menu,
  rebuilt each time from the current status (FR-021). "Choose Project…" shows an `NSOpenPanel` limited
  to one directory; "Feature…" shows an `NSAlert` with a text field. Before showing a dialog the app
  remembers `NSWorkspace.shared.frontmostApplication`, activates itself, and reactivates that app when
  the dialog closes (FR-006 as amended). VoiceOver: the hosting view is an accessibility element with
  role button, label "NEO" and value equal to the status text (FR-019); its menu is its press action.
  *Amended 2026-12-05*: `StatusMenu` builds the menu with a function that returns it without showing it
  (items, order, titles, enabled state), and the hosting view exposes its accessibility attributes from
  the status it shows, so `NEOTests` checks both; menu actions are closures passed to that function
  (*amended 2026-12-06*, T052/T058), so tests can trigger them; opening the menu by a click, the dialogs, focus and
  VoiceOver speech stay manual checks (M8).
- **Rationale**: Native controls are accessible and localizable for free; menu item titles are plain
  strings, so project text cannot inject formatting (FR-020).
- **Alternatives considered**: a text field embedded in the menu (fragile keyboard focus in menus);
  a preferences window (more UI than the prototype needs; arrives with ANP-20). **Verify on hardware**:
  VoiceOver can reach a non-activating panel of an agent app (US4 scenario 3).
- *Outcome 2026-12-06 (M8)*: VoiceOver does **not** reach the panel; it stays in the frontmost app.
  The plan's fallback applies: the status is available through the menu only. The accessibility
  attributes stay (tested in `NEOTests`) for a future reachable design, to be decided in ANP-32.

## R7. Running ai-dev without a shell

- **Decision**: `AIDevClient.ProcessRunner` (an actor) runs `Foundation.Process` with
  `executableURL` = the absolute ai-dev path, `arguments` = the exact argv, `currentDirectoryURL` = the
  project folder, standard input = `/dev/null`, the inherited environment, and pipes for standard output
  and error read concurrently (to avoid pipe-buffer deadlock), each capped at 1 MiB. A run that exceeds
  10 s is sent SIGTERM, then SIGKILL after 1 s, and reported as timed out (FR-016). The result is a
  value: exit code plus captured bytes, or a typed failure (`launchFailed`, `timedOut`,
  `outputTooLarge`). Async/await wrapper over `terminationHandler`, no blocking waits. *Amended
  2026-12-05*: a child ended by a signal the runner did not send is reported as `completed` with exit
  code `128 + signal number` (which the client treats as an unexpected exit code, so *Unknown* ·
  `unreadableOutput`); once the child has exited, reading its pipes stops after at most 1 s even if a
  grandchild still holds them open, so the runner can never hang on an inherited pipe.
- **Rationale**: Constitution IV and CLAUDE.md rule 2: no shell, exact argv; the feature id is one
  element of `arguments`, placed after `--` (*amended 2026-12-06*) so an id that starts with `-` is not
  read as an option. `workflow state` resolves `specs/<id>` from the working directory, so the
  project folder is the working directory. Typed failures map one to one to *Unknown* reasons.
- **Alternatives considered**: `posix_spawn` directly (more code, same result); `/bin/sh -c`
  (forbidden). The "no shell" rule governs NEO at run time; the repository's developer scripts
  (fixture capture, fake ai-dev) are POSIX shell scripts and are never launched by NEO.

## R8. Finding ai-dev

- **Decision**: Search, in order, each directory of the process `PATH`, then `~/.local/bin`,
  `/opt/homebrew/bin`, `/usr/local/bin`; the first regular, executable file named `ai-dev` wins and is
  kept as an absolute path. When the last result was "not found" or a launch failed, the search runs
  again on the next refresh, so installing ai-dev while NEO runs is noticed within 30 s. Empty and
  relative `PATH` entries are skipped (they would resolve against NEO's own working directory); a
  symbolic link to an executable file is accepted (Homebrew installs links).
- **Rationale**: Apps opened from Finder get a minimal `PATH`; ai-dev's own installers default to
  `~/.local/bin` (`scripts/install.sh`, `scripts/install-dev.sh`). The order honors a user's `PATH` when
  NEO is started from a terminal (FR-012). *Amended 2026-12-05*: FR-012 now says "NEO's own process
  `PATH`"; a directory that only the user's shell adds (for example `~/go/bin`) is not found when NEO is
  opened from Finder, and is covered by the manual path of ANP-15.
- **Alternatives considered**: running a login shell to read the user's `PATH` (a shell, forbidden);
  a manual path setting (ANP-15, later).

## R9. Version check

- **Decision**: Run `ai-dev version --format json`; require exit code 0, `schema_version` equal to
  `ai-dev.version/v1` and a `version` that parses as `vMAJOR.MINOR.PATCH[-pre][+build]`. Compare with
  Semantic Versioning precedence: a pre-release sorts before its release, so `v0.4.0-dev+abc` is
  rejected and `v0.5.3-dev+abc` is accepted. `unknown`, `(devel)` or any unparseable value is treated as
  unreadable. The result is cached per executable path, file size and modification date, so the
  version is read again only when the binary changes.
- **Rationale**: Fails closed (FR-013, constitution II) at the cost of one extra launch per binary,
  not per refresh.
- **Alternatives considered**: probing `ai-dev watch --help` (the documented support probe for watch;
  not needed until ANP-18); checking on every refresh (doubles the launches).

## R10. Interpreting `workflow state`

- **Decision**: Decode standard output as one JSON object of `ai-dev workflow state` (contract in
  `~/Developer/ai-dev/specs/004-workflow-state/contracts/workflow-state.md`). Accept it only when exit
  code and outcome agree (0 ⇔ `state_reported`; 1 ⇔ `feature_unknown` or `state_invalid`) and
  `feature_id` equals the requested id; `state` must be one of the seven canonical states. Unknown
  members are ignored. Exit code 2, any other combination or undecodable output → *Unknown*. The
  mapping to NEO's states is in [contracts/ai-dev-consumption.md](contracts/ai-dev-consumption.md).
- **Rationale**: Cross-checking exit code and outcome catches a partial write or a future change in
  meaning instead of trusting either alone (fail closed).
- **Alternatives considered**: trusting the exit code only (loses the reason); parsing the text format
  (meant for humans).

## R11. Refresh scheduling

- **Decision**: A main-actor `StatusRefresher` owns one refresh loop: it refreshes at launch, every
  30 s, on wake, when the project or feature changes, and on "Refresh Now". Requests that arrive while a
  query runs set a "pending" flag and trigger exactly one more query when it ends, so two queries never
  overlap (FR-015). *Amended 2026-12-05*: the refresher receives the observing function and the
  settings reader as parameters, and its timer and notifications are started separately, so
  `NEOTests` can drive `requestRefresh()` with a controllable observer and prove the single-flight rule.
  The menu's choices go through `updateTarget(projectPath:featureID:)`, which writes the settings and
  requests one refresh, so the "after the project or feature changes" trigger is tested too.
  A "Refresh Now" that arrives while a query runs waits for it (up to the 10 s timeout); SC-005's 2 s
  are measured with no query in flight.
- **Rationale**: Single-flight plus coalescing is the simplest correct scheme; 30 s matches ANP-18's
  polling fallback.
- **Alternatives considered**: `ai-dev watch` (ANP-18, later); a `Timer` per trigger (overlaps).

## R12. Placeholder faces

- **Decision**: A `NEOFaceRenderer` protocol with one implementation, `PlaceholderFace`, drawn with
  SwiftUI `Canvas` in white on black: *Idle* has round open eyes and a soft smile; *Waiting for review*
  has eyes looking up-right and a small exclamation mark beside the face; *Unknown* has a question mark
  for one eye and a flat mouth. Static drawings, no animation. Sized to the notch or pill height.
- **Rationale**: Shapes, not colors, tell the states apart (FR-018, SC-008); the protocol lets the final
  art (ANP-11, ANP-12) replace it without touching the state engine.
- **Alternatives considered**: SF Symbols (no fitting robot face, symbols vary across OS versions);
  bitmap assets (need the design first).

## R13. Plain-text display of untrusted text

- **Decision**: A pure `PlainText.singleLine(_:)` in `NEOCore` replaces control characters (Unicode
  `Cc`), bidirectional controls (U+202A–U+202E, U+2066–U+2069) and line or paragraph separators with a
  space, collapses runs of whitespace, and offers `truncated(to:)` with "…" for menu titles (60
  characters). VoiceOver gets the untruncated single-line text.
- **Rationale**: FR-020; bidirectional controls can make a feature id read differently from what it
  is. Menu items and accessibility values are plain strings, so no markup is ever interpreted.
- **Alternatives considered**: percent-escaping (unreadable); rejecting such ids (ai-dev already
  answers `feature_unknown` for unsafe ids; NEO only needs to show them safely).

## R14. Preferences

- **Decision**: `UserDefaults.standard` in the `io.github.germanmunozs.neo` domain, keys
  `observation.projectPath` (absolute path string) and `observation.featureID` (string). A missing or
  empty value means "nothing chosen". *Amended 2026-12-05*: `ObservationSettings` takes the
  `UserDefaults` instance as a parameter (default `.standard`) so tests use an isolated suite.
- **Rationale**: FR-022 and CLAUDE.md rule 7; no sandbox, so a plain path suffices (a security-scoped
  bookmark only matters under App Sandbox).
- **Alternatives considered**: bookmarks to follow a moved folder (the spec asks to report a missing
  folder instead).

## R15. Localization

- **Decision**: One String Catalog (`Localizable.xcstrings`) in the app target, with English (development
  language) and Spanish for every string of this feature (*amended 2026-12-05*; the first version
  deferred Spanish to ANP-33, against constitution V). NEO follows the user's language preferences
  (system or per-app language). `NEOCore` returns enums (state, reason) and the app turns them into
  localized text; values from ai-dev (feature ids, state names) are inserted verbatim, never translated.
  The Spanish texts follow ai-dev's own Spanish documentation ("la feature"). `StatusText` takes the
  bundle to read from (default `.main`), so tests can render both languages.
- **Rationale**: FR-024 and constitution V; keeps `NEOCore` free of UI text. About 25 strings: adding
  Spanish now costs little and avoids an exception to the constitution.
- **Alternatives considered**: strings in `NEOCore` (mixes UI text into the domain); an owner-approved
  exception deferring Spanish to ANP-33 (rejected by the owner on 2026-12-05).

## R16. Real fixtures

- **Decision**: `scripts/capture-fixtures.sh` (POSIX sh, developer tool) takes the path of an installed
  ai-dev, creates a throw-away project in a temporary directory, builds one feature per workflow state
  with ai-dev's own commands (`workflow approve` and `workflow abandon` with the fixture approver
  `fixtures@example.invalid`), adds a `state_invalid` case by writing a malformed record into that
  temporary project, and stores each command's argv, standard output, standard error and exit code under
  `fixtures/ai-dev/v0.5.2/`, with a `README.md` and its Spanish copy `README.es.md` recording version, platform, date and command. The
  temporary project is deleted afterwards.
- **Rationale**: Constitution VII requires real outputs. The Human Gate records it creates are synthetic
  test data in a disposable directory, never approvals of real work (constitution III); the approver
  address uses the reserved `.invalid` domain to make that obvious.
- **Alternatives considered**: hand-writing fixtures from the contract (not "real"); capturing from a
  real project (would expose real data and history).

## R17. Fake ai-dev

- **Decision**: `fixtures/fake-ai-dev/ai-dev`, a POSIX sh script that replays a fixture case chosen from
  its arguments: `version` replays `$FAKE_AIDEV_VERSION_CASE`; `workflow state --format json -- <id>` replays the case
  directory named `<id>` under `$FAKE_AIDEV_CASES`, or `feature-unknown` when there is none. Optional
  `FAKE_AIDEV_DELAY` sleeps before answering (timeout tests) and `FAKE_AIDEV_ARGV_LOG` appends the exact
  argv, one argument per line, so tests can assert what NEO passed. Synthetic cases that a real ai-dev
  cannot produce on demand (non-JSON output, a too-old version) live apart in
  `fixtures/fake-ai-dev/synthetic/` and say so in its `README.md` and `README.es.md`.
- **Rationale**: One fake shared with the future Python client (ANP-17); argv logging proves FR-011.
- **Alternatives considered**: a Swift executable target (not reusable from Python).

## R18. Test strategy

- **Decision**: Swift Testing in `macos/NEOKit`: unit tests for `NEOCore` (state engine against every
  fixture, version parsing and comparison, plain text, notch layout and display choice) and integration
  tests for `AIDevClient` that run the fake ai-dev through the real `ProcessRunner` (argv exactness,
  working directory, timeout, output cap, missing binary, no file created in the project). Tests locate
  `fixtures/` from `#filePath`. *Amended 2026-12-05*: the app's unit-test bundle `NEOTests` (Swift
  Testing, hosted by NEO.app, run by `xcodebuild … test`) covers the app-target logic that needs no
  hardware: every status text in English and Spanish, the String Catalog's completeness, preferences,
  the refresh single-flight of FR-015, the menu's contents (FR-021), the accessibility attributes
  (FR-019) and the single-instance rule (FR-009). When NEO.app runs as the test host it skips the
  single-instance check and shows no window. Window, menu, Spaces and VoiceOver behavior is checked by
  hand with recorded evidence (constitution VII).
- **Rationale**: Everything that decides *what* NEO shows is testable without hardware; only *where*
  and *how* it appears needs a real Mac. Constitution VII requires an automated test for every
  requirement that does not need hardware.
- **Alternatives considered**: XCUITest for the panel (cannot drive Spaces, full-screen apps or the
  notch); moving the refresher and texts into a third package module (an extra module, constitution VI).

## R19. Logging

- **Decision**: `os.Logger` with subsystem `io.github.germanmunozs.neo` and categories `aidev`,
  `layout`, `app`. Paths and feature ids are logged with `.private`; ai-dev's standard error is logged
  only on failure, truncated to 512 bytes, `.private`. *Amended 2026-12-06* (T057): each published
  status is logged in category `app` (state public; feature id and reason `.private`), so manual
  checks can be timed from the log.
- **Rationale**: Diagnosable without leaking project contents (constitution IV).
- **Alternatives considered**: `print` (not filtered or redacted).

## R20. Formatting configuration

- **Decision**: Pin the toolchain's `swift format` defaults in a committed `.swift-format` file
  (generated with `swift format dump-configuration`), so lint results do not change with the toolchain.
- **Rationale**: Constitution VI (no SwiftLint or SwiftFormat dependency) and reproducible gates.
- **Alternatives considered**: relying on implicit defaults (can drift between toolchains).

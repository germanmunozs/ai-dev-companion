# Evidence: Bubble and Panel (macOS)

## Consistency analysis (2026-12-21)

`/speckit-analyze` ran after the owner approved the tasks. No critical finding, no constitution conflict, and
every requirement has a task. The owner approved the ten fixes ("Sí, aplícalos"):

| ID | Fix |
|---|---|
| I1 | A change of feature always requests one read (research P3). |
| I2 | M26 starts from a `tasked` feature: `planned` needs two approvals. |
| I3 | T002 accepts the differences the fixtures README lists as varying. |
| I4 | `CLAUDE.md` rule 8 changes in T042, before the function is used. |
| U1 | "Refresh Now" reads the guide again while the Now tab is shown. |
| U2 | The shortcut does nothing while one of NEO's dialogs is open. |
| U3 | A secondary click opens the menu and leaves the panel open. |
| C1 | T025 and T030 cover display changes with the panel open. |
| C2 | M26 is repeated with the Features tab open (T036). |
| C3 | T025 tests that no update opens the panel or takes the keyboard. |

## T001: keyboard hand-over (M24), first run (2026-12-21), not conclusive

A throw-away app outside the repository, macOS 27.3. The owner reported "Teclado sí, VoiceOver no".

What the app's log shows:
- 4 openings. The panel became the key window each time, and the front app stayed the same.
- 3 closings: one by the pill and two by a click outside. None by Escape.
- 0 key presses received in the three closed openings; the fourth was not counted, an omission of the test app.
- VoiceOver was off at each opening. The app did not log a later change.

So the keys reaching the panel, Escape, and VoiceOver are not proven. The first version also gave VoiceOver no
focused element to read. A second version logs what was missing, has a focused element, and adds variant B, the
fallback of research P6 (NEO becomes active and then reactivates the previous app).

## T001: second run (2026-12-21), keyboard confirmed, two points open

Same Mac, one external display without a notch. The owner reported "Todo bien en A y B". Openings in the log:

| Variant | Openings | Key presses received | Closed by | Front app after closing |
|---|---|---|---|---|
| A, the plan's design | 5 | 26, 19, 0, 0, 5 | outside ×4, Escape ×1 | the one from before, 5 of 5 |
| B, the fallback | 1 | 5 | Escape | the one from before |

- **Confirmed for A**: the panel receives the keys, Escape and a click outside close it, and the front app never
  changes. By the owner's report, typing continues there without a click.
- **Not confirmed**: a full-screen app (the log cannot tell, and the owner did not mention it) and VoiceOver,
  which was off at all six openings and was never seen turning on.

The plan's design (A) stays. T001 stays open until those two points are checked, before T030.

## T001: last two points (2026-12-21), passed

Same app and Mac. The owner reported "VoiceOver leyó el panel con A, pantalla completa bien".

- VoiceOver: on at 21:38:18; panel A opened at 21:38:39 with VoiceOver on, closed with Escape, and the front app
  did not change.
- Full screen: opening 9 received 12 key presses, closed with Escape, and the text editor stayed in front. That
  the editor was in full screen is the owner's report; the log cannot tell.

**Result**: the plan's design (A) works for the keyboard, full screen and VoiceOver. The fallback of research P6
is not needed. The panel's highlighted row must be a real focused element for VoiceOver: the first version of the
test, which had none, was not read. Not checked: a display with a notch (M24 on the real panel, T033).

## Phase 1: fixtures and fake (T002–T004, 2026-12-21)

- **T002**: `scripts/capture-fixtures.sh "$HOME/.local/bin/ai-dev"` with v0.7.0, exit 0. New cases
  `project-snapshot` (9 features), `project-empty` (0) and `project-approval-live` (snapshot, state change with
  `human_gate`, next step, stopped). The six existing watch cases that changed are equal to the committed ones
  once times and the temporary folder's name are removed. No other command's case changed. No home path, user
  or host name in the folder.
- **T003**: 8 synthetic whole-project cases, plus `workflow-guide/hostile-text`.
- **T004**: the replay test failed first with 11 issues, one per case, because the fake refused both forms. With
  the forms added: 177 and 100 package tests pass.
- `scripts/ci-gates.sh`: exit 0, G1–G8 passed, 0 warnings, app tests succeeded.

## Phase 2: NEO knows the whole project (T005–T015, 2026-12-21)

- **Order**: the code of T010 to T015 was written before its tests, against the order of tasks.md. To show that
  the tests can fail, 13 deliberate faults were put one at a time in a copy of `NEOKit`: naming, `others`, the
  moment of a missing feature, the order of two rules, the next step's state, byte order, repeated ids, the
  first `seq`, an approval without a gate, an unknown feature, the exit code of `setup`, the `--once` argument
  and the approval update. The package tests caught all 13. The app's tests had no such check.
- **SC-001**: 196,800 combinations (every project of up to three features in 9 states, with the environment, the
  chosen feature, the approval and the agent run varied) agree with a second implementation in the test.
- **Differences from the design**, now in data-model.md and contracts/ui-surface.md: `projectUnreadable` is a case
  of its own, `RecordedApproval` is a type, and the menu says "stopped for this project".
- `AIDevClientNextDoctorTests.swift` is removed: the app no longer runs `workflow next` or `doctor` on its own.
  Their decoders and decoder tests stay.
- `other-feature` now shows a protocol failure: it changes a feature its snapshot does not have.
- The first gate run failed at G5: a new test wrote a shell script. It now uses the fake, with a new
  `FAKE_AIDEV_ONCE_DELAY`.
- `scripts/ci-gates.sh`: exit 0, G1–G8 passed, 0 warnings, 178 and 92 package tests, app tests succeeded.

## T016: NEO on the sample project (2026-12-21), passed

Debug build, ai-dev v0.7.0, project and feature given as launch arguments, so the owner's preferences did not
change. Chosen feature: `planned`.

- Live: one child process, `ai-dev watch --format json`. First Esperando revisión (`implemented`). With that
  feature's folder moved out of the project, Desconocida (`state-invalid`); with that one moved out too,
  Sugerente. From the log, which has the state and not the text.
- M26 live: the owner ran `ai-dev workflow approve … tasked implemented` (`transition_applied`, prompt back at
  22:22:07). NEO's log shows Esperando revisión at 22:22:07.110, within the 2 s of SC-002. The owner has not
  reported the text.
- M26 polling, with the wrapper of research P11 and a second sample project: the owner ran the same approval
  (prompt back at 22:23:15); the log shows Esperando revisión at 22:23:21.321, within the 30 s of SC-002.
- Not confirmed on screen: that the text names `tasked`. The log hides ids and the owner did not report it; the
  engine and text tests cover it. To be read when M26 is repeated with the panel (T036).
- NEO was closed with SIGTERM between the two runs, which skips its own cleanup: `ai-dev watch` outlived it for a
  short time and then ended by itself, as spec 002 research W10 says.

## Phase 3: the bubble (T017–T021, 2026-12-21)

- The layout, bubble and window tests were written before the code; the package tests were seen failing (types
  missing). The first full app run failed two window tests: the bubble's window was offered to VoiceOver, now
  fixed, and a comparison between two number types in the test itself.
- Decided while building, now in contracts/ui-surface.md: any click on NEO hides the bubble until the pointer
  enters again, so it is never under the menu; a text too long is cut in the middle, not at the end.
- `scripts/ci-gates.sh`: exit 0, G1–G8 passed, 0 warnings, 186 and 92 package tests, app tests succeeded.
- The bubble was drawn to images with a temporary test, now removed, in light and dark, short and long.

## T022: M25 (2026-12-22), partly checked, open

- The owner first reported seeing no bubble. The cause was not found and no code changed. The bubble's window
  already had its size and the text "tasked espera tu revisión", so it had been shown at least once.
- Second try, external display without a notch, same build and same NEO process: the owner saw the bubble. A
  temporary script outside the repository read the window list about every 20 ms. Of 12 visits of the pointer, 11
  rested on NEO: the bubble showed in all 11, 0.20 to 0.27 s after the pointer entered, and was gone within 0.03 s
  of it leaving. The other was a quick pass of 0.11 s, and the bubble did not show, as designed.
- The other app keeps the keyboard: confirmed by the owner, typing while the bubble showed.
- Still open: the rest of the 20 visits, and the display with a notch.

## Phase 4: the panel with Now (T023–T032, 2026-12-22)

- Tests were written before the code. The package tests were seen failing (no `multiline`). The app tests were not
  run before the code existed; instead, 13 deliberate faults in a temporary copy of the app (late answers, reading
  while hidden, the keyboard taken on a move, raw text, and so on) were all caught.
- `scripts/ci-gates.sh`: exit 0, G1–G8 passed, 0 warnings, 187 and 95 package tests, app tests succeeded (172).
- The panel was drawn to images with a temporary test, in light and dark, with a normal and a hostile guide and
  without a project.
- Features, Agents and Environment say "This tab is not ready yet" until T035 and T038. The keys other than Escape
  come with T043.
- Decided while building: NEO's menu for VoiceOver moved to its "show menu" action, since the press opens the
  panel; `ObservationTracking.swift` moved from `Views/` to `Model/`, because the guide reader uses it too.
- The tests of the panel's window never take the keyboard or watch the clicks of whoever runs them. That part is
  only checked by hand (M24).

## T033: Now against the real ai-dev (2026-12-22), passed

- A temporary test ran the app's client, guide reader and rows on the sample project with ai-dev v0.7.0, and
  compared them with the direct output of `ai-dev workflow guide`: 0 values missing for the 7 features (states
  `draft`, `specified`, `planned`, `implemented`, `approved`, `abandoned`, and one with missing artifacts) and for
  the id `--help`. No feature of the sample is in `tasked`; the fixtures cover it.
- **Found, not a defect of the panel**: ai-dev looks for the agents and Spec Kit in the `PATH` it receives, and
  NEO passes on its own. With the `PATH` of an app opened from Finder (`/usr/bin:/bin:/usr/sbin:/sbin`), ai-dev
  answers that `claude-code` is unavailable, leaves out the "run" template, and `doctor` also fails "Spec Kit" and
  "Coding agent", on a Mac that has them. So NEO can show Indispuesta wrongly. It is older than this spec. Awaiting
  the owner's decision.
- M24 on the real panel: see the last section.

## T055: the PATH ai-dev receives (FR-026, 2026-12-22), passed

- Owner's decision: "Sí, añádelas". The four new tests were seen failing first. `scripts/ci-gates.sh`: exit 0,
  0 warnings, 187 and 99 package tests, app tests succeeded.
- NEO opened with the `PATH` of an app opened from Finder: its `ai-dev watch` process has that `PATH` plus the three
  folders. With exactly that `PATH`, `workflow guide` gives `claude-code` as available, with its four templates, and
  `doctor` no longer fails "Spec Kit" or "Coding agent". The checks that still fail are the sample's own: it is not
  a Git repository with Spec Kit.
- Not covered, as decided: agents installed in other folders, such as those of `nvm`.

## T033: M24 on the real panel (2026-12-22), passed by the owner's report

- The owner was asked to open the panel by click and from the menu, close it with Escape, with a click on NEO and
  with a click outside, keep typing in the editor, paste a copied command, and repeat over a full-screen app. The
  answer was "Sí, todo bien". NEO's log does not record the panel, so this rests on that report.
- Not reported: the number of tries (M24 asks for 10). Not checked: a display with a notch, still open with T022.

## Phase 5: the Features tab (T034–T035, 2026-12-22)

- The tests were written first and did not compile without the code. With it, all pass. Eight deliberate faults in
  temporary copies (chosen or unreadable not marked, raw text, choosing a cleaned id, the highlight not following its
  feature, and so on) were all caught.
- `scripts/ci-gates.sh`: exit 0, 0 warnings, 187 and 99 package tests, app tests succeeded (181).
- The tab was drawn to images in light and dark, with a long id, missing artifacts and an unreadable feature.
- Compared with the direct output of `workflow state` and `workflow next` (ai-dev v0.7.0) on a sample project with 8
  features, one unreadable: one row each, no state, next step or missing artifact absent.
- The highlight is kept by the ViewModel but not drawn yet: that comes with the keyboard (T043).

## T036: Features in the app, and M26 with it open (2026-12-22), passed

- Prepared: a sample project with a feature in `tasked`, and NEO built with the identifier
  `io.github.germanmunozs.neo.sample`, so that choosing features does not change the owner's preferences.
- Restart: the owner chose `specified` in the tab, quit NEO and opened it again. It was stored, and the owner saw it
  marked as chosen.
- M26 live: the owner ran `ai-dev workflow approve … tasked implemented` with the tab open. NEO's log has the change
  0.25 s after ai-dev wrote it, and Esperando revisión with it (limit: 2 s). The owner saw the row change without
  touching anything ("Sí, las vi").
- M26 polling, with the wrapper of research P11 and another sample project: the owner ran the same approval with the
  tab open. ai-dev wrote it at 12:16:27 and NEO's log has Esperando revisión at 12:16:44, 17 s later (limit: 30 s).
  The owner saw the row change ("Sí, lo vi").
- The face and the times come from NEO's log; what the panel showed comes from the owner's report.

## Phase 6: Agents and Environment (T037–T038, 2026-12-22)

- `EnvironmentReport` did not keep a check's area, explanation and remediation. ai-dev's contract requires them, so they
  are now read as required strings. Every fixture has them.
- The tests were written first and did not compile without the code. They show every value of every `setup show` and
  `doctor` fixture, and of the hostile project, in both languages. Eight deliberate faults in temporary copies were
  all caught.
- `scripts/ci-gates.sh`: exit 0, 0 warnings, 188 and 99 package tests, app tests succeeded.
- The temporary text "This tab is not ready yet" is gone.

## T039: M27, the whole panel (2026-12-22), one part open

- Drawn to images from a temporary test: Agents and Environment with real data in light and dark, a hostile
  environment, and 200 features. **Found and fixed**: in English the selected tab "Environment" took two lines; every
  tab was drawn again in both languages.
- Opening time (SC-003), measured by a temporary test with the real window and a project of 200 features read from
  ai-dev, from the click's intent to the window drawn: 20 of 20 below 0.3 s, the slowest 67 ms, typical 10 ms. The
  first change to Features took at most 63 ms. The time macOS takes to deliver the click is not included.
- At an edge and moving with NEO when the display changes: `PanelLayoutTests` (`edges`) and `PanelWindowTests`
  (`panelFollows`).
- In the app, by the owner's report ("Sí, todo bien"): the four tabs, scrolling to the end, light and dark.
- **Open: a real display change with the panel.** NEO logs its placement on every display change, and its log has none
  after this build was opened, so it was not exercised. To be done with T022, which needs the MacBook's own display.

## Phase 7: keyboard and shortcut (T040–T045, 2026-12-22)

- The tests were written first. The four new gate cases failed and the package did not compile without the code.
- `scripts/ci-gates.sh`: exit 0, G1–G8 passed (A4 with the new names, and the new A6), 0 warnings, 192 and 99 package
  tests, app tests succeeded (200). Ten deliberate faults in temporary copies were all caught.
- The real hot key, with a temporary test and combinations of F18 and F19 with every modifier: exclusive, a refused one
  keeps the previous one, the old one is released after the new one, and a press sent to the app as a system event
  arrives once, and never after it is removed. A press on a real keyboard is part of T046.
- Drawn while sending keys: the highlight, a row of 30 lines gone through without skipping one, and 200 features from
  the first to the last.
- `CLAUDE.md` rule 8 has the exception the owner approved on 2026-12-21.

## T046: M28, M29 and M30, by the owner (2026-12-22), passed

- Set: the owner pressed ⌥⇧N, and exactly that was stored. While NEO ran, another program could not register it.
- Removed from the menu: the stored value is gone and the combination is free.
- At launch: NEO started with a stored ⌥⇧N registers it; it is free again after NEO quits. This was checked without the
  owner, because their restart did not show it: two NEOs were open, since the sample build's identifier is not the one
  the single-instance rule looks for. The second one could not register the shortcut, as designed.
- By the owner's report ("Sí, las tres bien"): ⌃⌥K, held by a small helper program, was refused and the previous
  shortcut kept; the keys inside the panel, with the border always visible and the keyboard back in the editor after
  Escape; VoiceOver in Spanish and English, each row read once and whole, and the selected tab announced.
- Whether *Keyboard navigation* was off in System Settings (M28) was not asked. The keys do not depend on it: the
  window handles them before any control does (`PanelWindowTests`, `panelKeys`).

## T051: idle use (SC-007, 2026-12-22), met

`scripts/measure-idle.sh`'s method, 300 s after a 60 s warm-up, every 10 s, on ai-dev's own repository (20 features),
Release builds, ai-dev v0.7.0, MacBookPro18,3 (M1 Pro), macOS 27.3. The three runs were made at the same time, with a
copy of the script that takes the process to measure. CPU is the average and memory the largest footprint, for NEO
and its ai-dev together.

| Run | CPU | Memory | Largest CPU in one interval, NEO alone |
|---|---|---|---|
| Live | 0.039 % | 28.0 MB | 0.1 % |
| Polling, with the wrapper of research P11 | 0.040 % | 17.0 MB | 0.2 % |
| Live, after opening and closing the panel 20 times | 0.039 % | 34.0 MB | 0.1 % |

- Limits of the measurement: in polling, the ai-dev processes that start and end between two samples are not counted,
  so that CPU is a lower bound. The build of the third run opened the panel by itself, without taking the keyboard.
- It was made before the fixes of T053. They change nothing that runs while the panel is closed, except what happens
  after a failed read; the measurement was not repeated.

## T053: code review (2026-12-22)

`/code-review high` on the whole branch, uncommitted files included. The tests were written with the fixes; then each
fix was undone in a temporary copy, and a test failed every time.

| Finding | Resolution |
|---|---|
| A click could choose another feature if the list changed just before it | Fixed: the click carries the row that was drawn (`clickOnDrawnRow`) |
| The first feature was not followed when another came before it, so Return chose the wrong one | Fixed, also when the list arrives after the tab opens (`firstRowHighlight`) |
| Return ignored the row VoiceOver's cursor was on | Fixed: the highlight follows the cursor (`voiceOverCursor`). With VoiceOver itself, passed on 2026-12-22: the owner moved its cursor to `003-agent-role-selection` and pressed Return ("Pasó a Ahora con 003"); NEO stored that feature and logged Sugerente at 13:23:23. A first report did not count, because NEO had stored nothing |
| While live, a failed read after choosing a feature left Desconocida until the next event | Fixed: live updates restart, as before spec 006 (`failedReadAfterFeatureChange`). Other failed reads keep spec 002's rule |
| Home or End did not scroll back after scrolling with the pointer | Fixed (`scrollRequests`); in the real view, 1500 points away, Home returned to the top |
| Each key built every row once per visible row: 80 to 93 ms with 200 features | Fixed: rows are built once per change. Same probe, Debug: 3 to 7 ms per key, End 29 ms, opening the tab 34 ms |
| ⌘C did nothing on Russian, Greek and other keyboard layouts | Fixed (`panelKeys`). Of macOS's 264 layouts, that key gives C alone on 134 and with Command on 258 |

## T049: gates on the final tree (2026-12-22)

`scripts/ci-gates.sh` after the fixes: exit 0, G1–G8 passed, 0 warnings, 192 and 99 package tests, app tests succeeded.

## T052: requirements against the evidence (2026-12-22)

| Criterion | Evidence | Result |
|---|---|---|
| SC-001 | 196,800 combinations agree (`StateEngineTests/exhaustive`, Phase 2) | Met |
| SC-002 | M26: live 0.25 s, on NEO and in the open tab; without live updates, 17 s of the 30 s FR-003 allows | Met |
| SC-003 | Panel 20 of 20, slowest 67 ms, from the intent (T039). Bubble 11 of 11, 0.20 to 0.27 s (T022); 13 more showings on the notch display, not timed | Met |
| SC-004 | Every value of every fixture, in both languages (`PanelRowsTests`: `everyValue`, `projectFixtures`, `everySetupAndCheck`; T033) | Met |
| SC-005 | M28 by the owner. The number of tries with the final panel was not reported; 6 closings of T001 gave the keyboard back | Tasks met; 10 of 10 not counted |
| SC-006 | M31: one hour, 80 changes, by the owner's report | Met |
| SC-007 | T051 | Met |
| SC-008 | Hostile fixtures and tests for the bubble and the four tabs (`BubbleViewModelTests/hostile`, `PanelRowsTests`: `hostile`, `hostileFeature`) | Met |

| Requirement | Evidence |
|---|---|
| FR-001 | `WatchEventTests`, `ProjectSessionTests`, `AIDevClientTests` |
| FR-002 | `LiveUpdaterTests`, `StatusRefresherTests`; one child process seen in T016; M26 |
| FR-003 | `StatusRefresherTests`: `noPollWhileLive`, `oneObserveEach`, `featureChange`; M26 without live updates |
| FR-004, FR-005 | `StateEngineTests`; SC-001 |
| FR-006 | `StateEngineTests/celebrating`, `StatusRefresherTests`, `ProjectSessionTests`; M32 |
| FR-007 | `StateEngineTests`, `StatusTextTests/idleProject`, `PanelRowsTests/noFeature` |
| FR-008, FR-009 | `BubbleViewModelTests`, `PanelWindowTests`, `StatusTextTests`; T022 |
| FR-010, FR-011 | `PanelViewModelTests`, `PanelWindowTests`, `PanelLayoutTests`, `MenuViewModelTests`; T033, M27. The notch display: T022. A real display change with the panel open is not checked |
| FR-012 | `GuideReaderTests`, `PanelRowsTests`; T033 |
| FR-013 | `PanelRowsTests/featureRows`, `PanelViewModelTests/chooseFeature`; T036 |
| FR-014, FR-015 | `PanelRowsTests`: `configuredAgents`, `otherSetups`, `environmentRows`, `everySetupAndCheck` |
| FR-016 | `PanelRowsTests`: `noProject`, `reading`, `failedProject`, `guideStates`; `StatusRefresherTests/snapshotProject` |
| FR-017 | `PanelViewModelTests/readOnly`; gate G5 |
| FR-018 | `PanelViewModelTests` (keys, `scrollRequests`), `PanelWindowTests/panelKeys`; M28 |
| FR-019, FR-020 | `PanelShortcutTests`, `ShortcutViewModelTests`; M29 |
| FR-021 | `PanelWindowTests/panelFollows`, `PanelViewModelTests/neverOpensItself`; M24, M31 |
| FR-022 | `PlainTextTests`; SC-008 |
| FR-023 | `LocalizationCatalogTests`, `PanelRowsTests/accessibilityLabels`; M30 |
| FR-024 | `PanelRowsTests/marks`; the highlight is a border |
| FR-025 | Gates G5 and G6, `AIDevClientTests`, `LiveUpdaterTests` |
| FR-026 | `AIDevLocatorTests`: `childPathAdded`, `childPathMissing`, `childOtherVariables`, `clientEnvironment` |

Every requirement has evidence. Open, with the owner: a real display change with the panel open (T039). M31, M32,
VoiceOver's cursor (T053) and the notch display (T022) passed later (below).

## T050: M32, first try (2026-12-22), not valid

The owner approved a feature of a sample project and NEO went from Esperando revisión to Reposo without celebrating.
The cause was the sample: preparing it by replacing a name had also changed two states in the feature's earlier
approvals. ai-dev does not accept such a history, so it sent the change with `human_gate: null`, and NEO must not
celebrate then (`CLAUDE.md` §3 rule 4). Replaying the same change with ai-dev v0.7.0 gave null with the wrong history
and an `approval` with the right one. NEO's code did not change. To be repeated with a correct sample.

## T050: M32, second try (2026-12-22), passed in NEO's log

With no chosen feature, the owner ran `ai-dev workflow approve … 901-ejemplo approved` on a correct sample. ai-dev
recorded it at 13:19:54 and NEO's log has Celebración at 13:19:54.329 and Reposo at 13:20:04.675, 10.3 s later. The log
hides the feature's name; the owner has not reported what they saw.

## T050: M31 (2026-12-22), passed

From 13:25 to 14:25 the owner worked with NEO open and the panel closed, while a script outside the repository changed
the sample project 80 times, once every 45 s: a feature waiting for review added and removed, and artifacts changed.

- The owner was asked whether they had been typing with the panel closed and the keys always arrived where they typed:
  "Sí, siempre". This is what decides SC-006.
- The app in front was read about every 2 s: 1763 samples, never NEO. This alone cannot show a window that takes the
  keyboard without activating its app.
- NEO and its ai-dev process ran the whole hour. Its log, which macOS kept only from 13:53, alternates between
  Esperando revisión and Sugerente.

## T022 and T039: the MacBook's own display (2026-12-26)

The owner reported "Sí, las tres bien" for the bubble, the panel by the notch and the display change. NEO's log and
macOS's window log of that process, from 20:23 to 20:26:

- **T022, passed**: NEO in the wing of the notch (`notchWing`, 20:23:34). The bubble's window was shown 13 times from
  20:25:00 to 20:25:46 and hidden each time. How long it took to appear was not measured on this display.
- **The panel by the notch**: opened at 20:25:23 and at 20:25:46, 19 and 3 s. The owner reports it is right.
- **T039, still open**: the only display change logged is the one at 20:23:34, when the Mac woke, before the panel was
  opened. None came while it was open, so the panel moving with NEO is covered by `PanelWindowTests/panelFollows` only.

A second try the same day (panel open from 20:27:24 to 20:27:46) had no display change either: macOS saw only the
MacBook's display. **Deferred by the owner**, who has no access to the monitor now: "dejemos la prueba para después".
T039 stays open for that one point.

## T054: pull request and Jira (2026-12-26)

- PR https://github.com/germanmunozs/ai-dev-companion/pull/19 into `dev`, one commit (`20c48b7`). CI passed. The owner
  merged it the same day (`33ecd8a`).
- Jira: ANP-22 has the evidence (comment 10074) and is Done, at the owner's request. Comments on ANP-13 (10075) and
  ANP-20 (10076) say what this feature covers and what stays open there.
- The sprint of ANP-22, Sprint 6, has not started and still has ANP-23 to do, so it stays as it is.
- **Still open: T039**, a real display change with the panel open, until the owner has the external monitor.

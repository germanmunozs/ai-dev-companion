# Evidence: Approve and Abandon from the Panel (macOS)

## Analysis before implementing (2026-12-27)

`/speckit-analyze` ran after the owner approved the tasks. No critical finding, no constitution conflict, and every
requirement has a task. The owner approved the seven fixes ("Sí, aplícalos y empieza"):

| Finding | Fix |
|---|---|
| U1: the dialog over an app in full screen | It opens in the user's space (H1, T020, T030, M46). |
| I1: `CLAUDE.md` asks for "clicking Confirm" | T003: the button or ⌘Return, never Return alone. |
| I2: where the keyboard goes when the dialog closes | The panel returns; the keyboard goes back after the panel (H1, contract, T020, T030, M46). |
| U2: no text when NEO does not know which ai-dev to use | Confirm is not available and says it (contract, data model, T033). |
| U3: who prepares features in several states | Claude writes the records of the throw-away project; it never approves (quickstart, T029). |
| G1: nothing checked SC-005 | M40 counts the actions. |
| U4: the state in the result could be old | It follows the current observation until Close (H5, data model, T035). |

## Phase 1: gates (T001–T003, 2026-12-27)

- **T001**: with the four new cases, `scripts/test-architecture-gate.sh` failed on exactly those four ("expected exit 1,
  got 0") and exited 1.
- **T002**: after the change, the self-test passes and `scripts/check-architecture.sh` finds nothing in the real tree.
- **T002, G5**: its searches ran on temporary copies with one deliberate line each. The untouched copy passes.

| Line added | G5 |
|---|---|
| `"approve"` in `AIDevClient.swift`; `"abandon"` in `MenuViewModel.swift` | fails |
| `"approve"` in `NEOCore/GateCommand.swift` | passes |
| `"approve"` in another file called `GateCommand.swift` | fails |
| `"agent"` in `NEOCore/GateCommand.swift` | fails |
| `.confirm()` in `MenuViewModel.swift` | fails |
| `.confirm()` in `Views/DecisionView.swift` | passes |
| `"git"` in `StatusRefresher.swift`; a path to git in `AIDevClient.swift` | fails |
| `"git"` in `AIDevClient/GitIdentity.swift` | passes |
| `/usr/bin/git` in `AIDevClient/GitIdentity.swift` | fails |

- **T003**: `CLAUDE.md` §3 rule 3, §4 and §8.
- **Checkpoint**: every gate of `scripts/ci-gates.sh` passes, run as two halves at the same time (G1, G2, G3, G5, G6, G8;
  and G4, G7): 214 and 99 package tests, the app tests, 0 warnings. No Swift file changed.

## Phase 2: pure rules (T004–T011, 2026-12-27)

- **T004–T007**: written first. The build failed because `ApprovalLog` did not exist; the compiler stopped there.
- **T008–T011**: `WorkflowState.next`, `GateCommand` with `GateText`, `GateRun` and `ApprovalLog`.
- The arguments equal the ten valid captured `argv`. The one valid case left out is `target-unsupported`: NEO never asks
  for a state ai-dev does not have.
- **How the command is shown**: as a POSIX shell would need it written. With a character that cannot be seen it uses the
  `$'…'` form and codes such as `\u202E`, so it is told apart from the same code written as plain text.
- **Typed text**: characters that cannot be seen are removed, except the two joiners that some scripts and emoji need. If
  one is left, the shown command has its code.
- **Deliberate faults**: twelve, one at a time in temporary copies (no `--`, no reason to abandon, relative path, text not
  cleaned, hidden direction codes, quote not escaped, wrong target, launch failure as unknown, any report as applied,
  any step celebrated, every approval counted, names compared as text). The tests caught all twelve.
- **Checkpoint**: every gate passes: 236 and 99 package tests, the app tests, 0 warnings. Nothing in the app uses these
  rules yet.

## Phase 3: the approver (T012–T015, 2026-12-27)

- **T012**: `fixtures/fake-git/git` and `GitIdentityTests`, written first: the build failed because `GitIdentity` did not
  exist. **T013**: `ApproverSettingsTests` was written before its code, but not run until both existed.
- **T014**: `GitIdentity`. Besides `/usr/bin`, it skips links to Apple's launcher and other ways of writing that folder.
- **T015**: `ApproverSettings` and `ApproverSource`. A damaged entry counts as none and does not lose the other projects'.
- **Real git**: with this Mac's git, a throw-away repository with a made-up address gave that address, also from a
  subfolder. The git chosen was not Apple's launcher.
- **Deliberate faults**: nine, one at a time in temporary copies (launcher allowed, `GIT_…` variables kept, exit code
  ignored, two values accepted, value not cleaned, a 10 s limit, git before the saved one, other projects lost on save,
  stored value not cleaned). The tests caught all nine.
- **Gate G5** failed once on a test that wrote a file starting with a shell's path. The test was changed, not the gate.
- **Checkpoint**: every gate passes: 236 and 109 package tests, the app tests, 0 warnings. Nothing is visible yet.

## Phase 4: approve (T016–T029, 2026-12-27)

- **T016–T021**: written first. The package tests did not build because `AIDevClient.run` did not exist. The app tests were
  compiled only once the code existed.
- **T022–T028**: `AIDevClient.run`, `StatusRefresher` with `ApprovalLog`, `DecisionService`, `DecisionViewModel`, the panel's
  row, the texts and the window. Connected in `AppDelegate`.
- **Found by the tests**: Escape did nothing while a text field had the keyboard. The window now handles it, except
  while a text is being composed. A test that pressed ⌘Return before macOS had drawn the button failed at times; it now
  waits. It then passed 12 times in a row with the processor loaded.
- **Changed tests**: the guide's rows expect the new Approve row; a second celebration needs another feature (FR-015).
- **Texts added to the contract**: "Confirm saves it for this project", and the states of a refusal.
- **Seen in images** made from the dialog's view: editing and result in Spanish, and unavailable in English.
- **Deliberate faults**: twelve, one at a time in temporary copies (Return confirms, confirms twice, state change ignored,
  git replaces typed text, approver always saved, closes while running, one flag for two dialogs, row before the
  status, no newer reading, approval not reported, not in full screen, open for another feature). The tests caught all
  twelve.
- **Checkpoint**: every gate passes: 236 and 113 package tests, the app tests, 0 warnings.
- **T029**: a NEO with its own identifier and a throw-away project with four features are ready. No decision has been run.
- **T030 (2026-12-28)**, with the test NEO:
  - **Keyboard of the window**, also over an app in full screen: asked about it, the owner answered "si".
  - **M40, first round**: `001-camino`, five approvals from `draft` to `approved`. No celebration could be seen: the
    throw-away project had no Spec Kit setup, and Unwell comes before Celebrating. The setup was then completed.
  - **M40, second round**: `005-celebrar`, five approvals. The owner: "repeti la prueba y celebro". NEO's log has Celebrating
    only after the fifth, for 10 s.
  - In both rounds ai-dev recorded one approval per step, with the approver git gave, and its states match. The other
    three features did not change.

## Phase 5: abandon (T031–T032, 2026-12-28)

- **T031**: written first. Three tests failed, those that expect the new row and its texts. The dialog's tests passed at
  once, because `DecisionViewModel` and `GateCommand` already covered both decisions.
- **T032**: the Abandon row, right after Approve, and its texts. The dialog needed no change; its image in Spanish was
  reviewed.
- **Deliberate faults**: five, one at a time in temporary copies (abandon without a reason, reason kept for the next
  dialog, a row for final features, no notice that it is final, the row approves). The tests caught all five.
- **Checkpoint**: every gate passes: 236 and 113 package tests, 358 app tests, 0 warnings. M42 is pending, the owner's.

## Phase 6: nothing that is not proven (T033–T036, 2026-12-28)

- **T033 to T035**: most tests passed at once, because phases 2 and 4 already treated unclear answers so. They now cover each
  case: exit code 2 after a committed decision, twelve unreadable answers, too much output, an end by a signal, and every
  change of what NEO reads while the dialog is open.
- **Found while writing them**: closing a result and confirming the same command again before the first reading ended
  let that reading count as the second one's. NEO could then show the old state as "State now". A test failed first; T036
  tells each confirmation apart.
- **T036** also removed the field's title from inside the empty field, where macOS showed it twice.
- **Deliberate faults**: five, one at a time in temporary copies (old state shown, unknown shown as applied, a missing
  feature ignored, warnings lost, no reading on opening). The tests caught all five.
- **Checkpoint**: every gate passes: 236 and 117 package tests, 363 app tests, 0 warnings.
- **T037 (2026-12-29)**: with the test NEO, the owner did M41 to M44 and answered "Sí, todo bien". ai-dev's records agree:
  - **M41**: nothing was recorded by cancelling.
  - **M42**: `003-abandonar` is `abandoned`, with one decision, its reason and git's approver. No celebration in the log.
  - **M43**: ai-dev refused `002-sin-plan` with exit code 1 and recorded nothing. Its state was then changed from a
    terminal with the dialog open.
  - **M44**: `004-$(touch x)` went from `draft` to `specified`, with its name intact. There is no file `x` in the project.
  - The log has three decisions run, one per Confirm.

## Phase 7: the approver in the menu (T038–T039, 2026-12-29)

- **T038**: written before the code; not run until both existed. The menu's older tests count one more item.
- **T039**: `ApproverViewModel`, `ApproverView` and the menu's "Approver…". The decision's window now serves both dialogs,
  through `DialogModel`. Its image in Spanish was reviewed.
- **Decided while writing it**: "Use Git's Value" only shows the value, and Save forgets the saved one, so Cancel always
  leaves everything as it was. Recorded in contracts/ui-surface.md.
- **Deliberate faults**: seven, one at a time in temporary copies (saved while typing, an empty one saved, git's button
  forgets at once, git's value saved as the user's, item without a project, open for another project, panel not
  hidden). The tests caught all seven.
- **Checkpoint**: every gate passes: 236 and 117 package tests, 375 app tests, 0 warnings.
- **T040 (2026-12-29)**: with the test NEO, the owner did the five cases of M45 and answered "Sí, los cinco bien": the
  project's value, one saved in the menu, back to git's, the global value and no value. The app's preferences agree on the
  saved one: it was there after a restart and gone after going back to git's.

## Phase 8: documents and review (T041–T044, 2026-12-29)

- **T041, T042**: `CLAUDE.md` §6, and the README and the changelog in both languages. The README no longer says that NEO
  never changes a feature's state, nor that the panel is read-only.
- **T043**: every gate passes on the final tree: 237 and 117 package tests, 378 app tests, 0 warnings.
- **Deliberate faults**: fifteen in the feature's files, one at a time in temporary copies. The tests caught fourteen. The
  other one, celebrating a report that is not of an approval, cannot happen: the report is refused before. A test now
  covers it too, and catches it. Four more faults, in the fixes below, were caught.
- **Found while reading the code for T043**: in the approver's dialog, git's value changed and then written again was not
  saved: the old saved approver stayed. A test failed first; Save now forgets the saved one.
- **T044, `/code-review`** (high), two findings to fix, both about the keyboard and both fixed with tests:
  - A click on a notification while one of the new dialogs was open left NEO in front with the keyboard and, once the dialog
    closed, without a window. Now the last window to close gives the keyboard back.
  - After cancelling a menu dialog, such as "Feature…", on top of the decision's one, this one stayed in front without the
    keyboard. Now it takes it again, as the panel already did.
  - The tests use a simulated Mac. With the real one the owner checked both, in T045.
- **T044, `/security-review`**: no finding of high or medium severity. It checked the arguments, git in a hostile
  project, ways to decide without Confirm, texts that hide the command, false claims and the approver's privacy.

## T046: idle use (SC-008, 2026-12-29), met

The method of spec 007 T038: 300 s after a 60 s warm-up, every 10 s, on ai-dev's own repository, Release builds, ai-dev
v0.7.0, MacBookPro18,3 (M1 Pro), macOS 27.3, both runs at the same time. Notifications were off.

| Run | CPU | Memory | Largest CPU in one interval, NEO alone |
|---|---|---|---|
| Live, NEO and its ai-dev | 0.039 % | 31.0 MB | 0.1 % |
| Polling, NEO | 0.036 % | 20.0 MB | 0.2 % |

In polling, the ai-dev processes that start and end between two samples are not counted.

## T047: every requirement against its evidence (2026-12-29)

| Success criterion | Evidence | Result |
|---|---|---|
| SC-001 | M40: `001-camino` and `005-celebrar`, from `draft` to `approved`; ai-dev's records match | Met |
| SC-002 | M41 by the owner; `DecisionViewModelTests`: `nothingRuns`, `confirms`; `DialogWindowTests`: `confirmKeys`, `closing`; `PanelViewModelTests/openingDecidesNothing` | Met |
| SC-003 | M44; `GateCommandTests`; `AIDevClientTests`: `decision`, `hostileDecision`; `DecisionViewModelTests/confirms` | Met |
| SC-004 | `GateRunTests`, `AIDevClientTests` (decisions), `DecisionViewModelTests/verdicts`, on every captured and synthetic case; M43 | Met |
| SC-005 | Approve, Confirm and Close are the only steps, seen in M40. The owner was not asked to count them | Met by design |
| SC-006 | T040: project, global, saved and no value. No git: `GitIdentityTests/noGit` | Met |
| SC-007 | M46 by the owner (T045) | Met |
| SC-008 | T046 | Met |

| Requirement | Evidence |
|---|---|
| FR-001, FR-003 | `PanelRowsTests`: `approveRow`, `abandonRow`, `noApproveRow`; `GateCommandTests/finalStates` |
| FR-002 | Gate G5; `PanelViewModelTests/openingDecidesNothing`; the security review |
| FR-004, FR-008 | `StatusTextTests` (the dialog's texts), `DecisionViewModelTests/nothingRuns`; M40, M42 |
| FR-005 | `GateCommandTests`: `display`, `fixtureArguments`; `DecisionViewModelTests/confirms` |
| FR-006 | `GateCommandTests/reason`, `DecisionViewModelTests/abandonNeedsReason`; M42 |
| FR-007 | `DialogWindowTests`: `confirmKeys`, `closing`; M41 |
| FR-009 | `DecisionViewModelTests`: `lateChange`, `followsReadings`; M43 |
| FR-010 | `AIDevClientTests`: `decision`, `decisionFailures`; gate G5 |
| FR-011 | `DecisionViewModelTests/confirms`, `PanelViewModelTests/refusedDecision` |
| FR-012 | `StatusTextTests` (every result), `AIDevClientTests/decisionWarnings`; M43 |
| FR-013, FR-014 | `GateRunTests`, `AIDevClientTests`: `committedThenExit2`, `unreadableDecision`, `tooMuchDecisionOutput`, `killedDecision` |
| FR-015 | `StatusRefresherTests/readsAgain`, `DecisionViewModelTests/readsAfter` |
| FR-016 | `ApprovalLogTests`, `StatusRefresherTests`: `ownApproval`, `oneCelebration`; M40 |
| FR-017 | Gate G6; `GitIdentityTests/invocation` leaves the project's folder empty |
| FR-018 to FR-020 | `GitIdentityTests`; gate G5; T040. That macOS offers no installation is by never using its launcher (`launcher`, `linkedLauncher`) |
| FR-021 | `ApproverViewModelTests`, `DecisionViewModelTests/savesApprover`; T040 |
| FR-022 | `ApproverSettingsTests`; the log lines of the decision have fixed texts and exit codes only |
| FR-023 | `GateCommandTests`: `quoted`, `invisible`; `PanelRowsTests/hostileApproveRow`; M44 |
| FR-024 | `DialogWindowTests`; the keyboard in T030. the keyboard again and VoiceOver in T045 |
| FR-025 | `LocalizationCatalogTests/decisionKeys` |
| FR-026 | Gates G5 and G8, with their deliberate violations (T001, T002) |

Every requirement has evidence.

## T045: M46 on the final build (2026-12-30), by the owner

Build `neo-prueba-008d`, ai-dev v0.7.0, in the throw-away project. The owner's words on the five points: "Sí, los cinco bien".
ai-dev's records and NEO's log show the decisions; what was seen, typed or heard is the owner's report.

| Point | Seen by the owner | In the records |
|---|---|---|
| Approval with the keyboard, over TextEdit in full screen | TextEdit stayed in view | `006-teclado`: `tasked` to `implemented`, exit 0 |
| Click on the notification with the result still open | The dialog stayed; after closing it and the panel with Escape, the text went to TextEdit | `009-aviso`: `implemented`; the click went to the running NEO |
| "Feature…" cancelled on top of the abandon dialog | The reason went into the dialog without a click | `008-dejar`: `abandoned`, with its reason |
| Approval with VoiceOver | It read the data, the command, the buttons and the result | `007-voz`: `implemented`, exit 0 |
| Both dialogs in English | They read well, with no Spanish text | NEO ran with `-AppleLanguages (en)` |

- The pointer was used only where the check asks for it: the notification and NEO's menu.
- **The notification was tested twice.** The first click opened an older test build, because four test builds shared one bundle
  identifier and macOS chose another copy. The older ones were taken out of macOS's register and the check was repeated with
  a new feature, `009-aviso`. It was a fault of the test setup, not of NEO: each test build needs its own identifier.
- M40 was not repeated whole. The review changed only where the dialog's keyboard goes, not the run, and three approvals
  and one abandonment went through the final build here.

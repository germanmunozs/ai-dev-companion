---

description: "Task list for feature 007: Notifications"
---

# Tasks: Notifications (macOS)

**Input**: design documents from `specs/007-notifications/`:
- [spec.md](spec.md) and [plan.md](plan.md), approved 2026-12-26;
- [research.md](research.md), with decisions N1–N10;
- [data-model.md](data-model.md);
- [contracts/ui-surface.md](contracts/ui-surface.md);
- [quickstart.md](quickstart.md).

The work is governed by `.specify/memory/constitution.md` v1.0.0 and
[ADR-007](../../docs/architecture/adr-007-mvvm-app-architecture.md).

**Jira**: ANP-23 (macOS).

**Status**: Approved by the owner on 2026-12-26 ("Sí, apruebo"; declared, unauthenticated assertion).

**Tests**: constitution VII asks for tests.
- In each phase the test tasks come first. Each MUST fail for the expected reason, or fail to compile because the type
  does not exist yet, before the task that makes it pass.
- No test starts the real `ai-dev`, asks for a permission or touches the real Notification Center.

**Evidence**: a task is marked `[X]` only with evidence in `evidence.md`: the command and its result, or the check and
what was observed.

**Hard limits for every task**:
- No notification has a button or a text field, and nothing approves, abandons or runs an agent (FR-009).
- `import UserNotifications` only in `macos/NEO/Views/SystemNotifications.swift`.
- macOS is asked for the permission only from "Turn On Notifications" (FR-015).
- No new ai-dev command, no network, no file of ai-dev read (FR-020).
- Text from ai-dev or the project goes through `PlainText` (FR-011).
- Every new text is added in English and Spanish in the same task (FR-021).

**Git**: no commit, push or merge unless the owner asks. **Jira**: any update is told to the owner.
**⚠️ OWNER**: the task needs the owner at the Mac or their answer first.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task).
- **[Story]**: US1–US4 from spec.md.

---

## Phase 1: Setup

**Purpose**: record the proof the design rests on, and close the door to buttons before the framework is used.

- [X] T001 Record in `specs/007-notifications/evidence.md` the hardware check of 2026-12-26 (research N1–N3): what the
  owner did, the log's facts and the refusal in the temporary folder.
- [X] T002 In `scripts/test-architecture-gate.sh`, add the failing cases: `import UserNotifications` in another file of
  `Views/` and in `App/` (A7), and `NotificationSettings` named in `Views/` (A4). Run it and see them fail.
- [X] T003 In `scripts/check-architecture.sh`, add A7 (only `Views/SystemNotifications.swift` imports
  `UserNotifications`) and the names `NotificationSettings` and `NotificationPreferences` to A4. In
  `scripts/ci-gates.sh`, add to G5 a search of `macos/NEO` and `macos/NEOKit/Sources` for
  `UNNotificationAction|UNNotificationCategory|UNTextInput|setNotificationCategories|categoryIdentifier`. Prove that search on a violation in a temporary copy.
  Update `CLAUDE.md` §3 rule 9 (the one permission NEO asks for, and when) and §8 (A7 and the new search of G5).

---

## Phase 2: Foundational (pure rules)

**Purpose**: what every story needs, without macOS.

- [X] T004 [P] Tests in `macos/NEOKit/Tests/NEOCoreTests/ReviewWatchTests.swift`: each row of data-model.md, *ReviewWatch*;
  ids that differ only in how an accent is written; the order of several; and random sequences of readings compared with
  a second, simple implementation in the test (SC-002).
- [X] T005 [P] Tests in `macos/NEOKit/Tests/NEOCoreTests/AgentRunWatchTests.swift`: one notice for `failed` and one for
  `executionFailed`; none for `none`, `running` and `succeeded`, nor for the same run seen twice; two failed runs in a
  row give two (FR-005).
- [X] T006 [P] Tests in `macos/NEOKit/Tests/NEOCoreTests/NotificationSubjectTests.swift`: a subject survives encoding and
  decoding, hostile ids included; anything incomplete or of another type gives nil, and `reviews` without ids too.
- [X] T007 [P] Create `macos/NEOKit/Sources/NEOCore/ReviewWatch.swift`. It remembers `waiting`, `notWaiting` or
  `neverReadable` for each id, compared by bytes.
- [X] T008 [P] Create `macos/NEOKit/Sources/NEOCore/AgentRunWatch.swift` (research N10).
- [X] T009 [P] Create `macos/NEOKit/Sources/NEOCore/NotificationSubject.swift`: `reviews` (project path, at least one id) and
  `agentRunFailed` (project path), to and from a dictionary of plain values.

**Checkpoint**: `swift test --package-path macos/NEOKit` passes.

---

## Phase 3: User Story 1 - Know that a feature waits for a review (P1) 🎯 MVP

**Goal**: one notification for each new wait, and none for anything else.

**Independent Test**: with the setting stored as on and a fake notification center, each scenario of US1.

### Tests

- [X] T010 [US1] In `macos/NEOTests/Fakes.swift`, add a fake `NotificationCenterPort` that records calls in order and
  can answer late, and fake `NotificationPreferences`. Tests in `macos/NEOTests/NotificationsViewModelTests.swift`:
  - nothing at launch, after a failed reading, after choosing another project or for a feature that still waits
    (FR-001 to FR-003); one after a failure that hid the change;
  - one for several, naming the first and how many more (FR-004); nothing for the other states (FR-006);
  - removal when none of its features waits, when another project is chosen, of any kind, and on the first reading after a restart,
    always after the sending it follows (FR-007);
  - sending does not open the panel, change the status or choose a feature (FR-013);
  - an agent run that fails gives its notification through the ViewModel's own entry, which the app does not call.
- [X] T011 [P] [US1] Tests in `macos/NEOTests/StatusTextTests.swift` and `macos/NEOTests/LocalizationCatalogTests.swift`: the
  titles and bodies of contracts/ui-surface.md in both languages; hostile and very long ids stay on one line, cut in
  the middle (FR-008, FR-011).

### Implementation

- [X] T012 [P] [US1] Create `macos/NEO/Model/NotificationSettings.swift`: `NotificationPreferences` and its
  `UserDefaults` form, with `notifications.enabled`, false when missing. Its tests go in
  `macos/NEOTests/NotificationSettingsTests.swift`, first.
- [X] T013 [P] [US1] Add the texts to `macos/NEO/ViewModels/StatusText.swift` and `macos/NEO/Localizable.xcstrings`.
- [X] T014 [US1] Add `NotificationCenterPort` to `macos/NEO/ViewModels/Ports.swift` and create
  `macos/NEO/ViewModels/NotificationsViewModel.swift`: it observes the service's snapshot, applies `ReviewWatch` always and
  sends only when wanted, with its requests one after another (research N5).
- [X] T015 [US1] Create `macos/NEO/Views/SystemNotifications.swift`, the port on `UNUserNotificationCenter`: alerts only, no
  sound and ordinary importance (FR-012), shown also when NEO is active, project text as plain content (research N8). Its delegate methods are
  `nonisolated` and take only plain values to the main actor.

**Checkpoint**: the app builds and its tests pass. Nothing is connected yet.

---

## Phase 4: User Story 2 - Turn notifications on and off (P1)

**Goal**: off at first; the permission is asked only on request; the menu tells the truth.

**Independent Test**: M33 and M38 on a NEO that never asked.

### Tests

- [X] T016 [US2] Tests in `macos/NEOTests/NotificationsViewModelTests.swift`: only `turnOn` asks for the permission, and only
  if it was never asked; turning on does not notify old waits (FR-002); denied, withdrawn and later allowed; a
  request that ends in an error counts as denied; off when
  nothing is stored (FR-014); the choice survives a restart (FR-019); while off, macOS is not asked for the current permission either (research N6).
- [X] T017 [P] [US2] Tests in `macos/NEOTests/MenuViewModelTests.swift` and `macos/NEOTests/StatusMenuTests.swift`: the entries
  of contracts/ui-surface.md, *Menu*, except the silenced ones; their place after the feature; and a menu that is
  updated while open when the permission changes (FR-016).

### Implementation

- [X] T018 [US2] Add `turnOn`, `turnOff` and `menuWillOpen` to `macos/NEO/ViewModels/NotificationsViewModel.swift`.
- [X] T019 [US2] Add the group to `macos/NEO/ViewModels/MenuViewModel.swift`, with its texts in both languages, and the update
  of an open menu to `macos/NEO/Views/StatusMenu.swift` and `macos/NEO/Views/NEOHostingView.swift`.
- [X] T020 [US2] Connect everything in `macos/NEO/App/AppDelegate.swift`, with the delegate set in
  `applicationWillFinishLaunching` (research N3).
- [X] T021 ⚠️ OWNER [US2] Check M33, M38 and the live part of M34 on the real app, built with its own identifier and outside
  any temporary folder. Record it in `specs/007-notifications/evidence.md`.

**Checkpoint**: NEO notifies. Stop and try it.

---

## Phase 5: User Story 3 - Go from the notification to the feature (P2)

**Goal**: a click shows what to review, and the keyboard goes back afterwards.

**Independent Test**: M36.

### Tests

- [X] T022 [P] [US3] Tests in `macos/NEOTests/PanelViewModelTests.swift`: `show(tab)` opens on that tab, changes the tab of an open
  panel, and returns false with a dialog open or without a place on screen; `open()` stays as it was.
- [X] T023 [US3] Tests in `macos/NEOTests/NotificationsViewModelTests.swift`: each row of data-model.md, *Click*; a click before
  the first reading opens the panel at once, and chooses the feature when the reading has it, but not if the panel was
  closed meanwhile, the reading fails or another click came later (FR-010).
- [X] T024 [P] [US3] Tests in `macos/NEOTests/PanelWindowTests.swift`: after a click, closing the panel gives the keyboard back
  only if NEO is active; not when the user closed it by going to another app, nor when the panel was opened in another
  way; the previous app gone uses the fallback of research N2; and
  a panel opened by a click does not take the keyboard again when NEO stops being active (FR-013). The effects are closures, so no test activates an app.

### Implementation

- [X] T025 [US3] Add `show(tab)` to `macos/NEO/ViewModels/PanelViewModel.swift` and `PanelCommands`.
- [X] T026 [US3] Add the click to `macos/NEO/ViewModels/NotificationsViewModel.swift` and
  `macos/NEO/Views/SystemNotifications.swift`. Nothing changes the chosen feature unless the panel can open.
- [X] T027 [US3] Remember the front app on the click and give the keyboard back, in
  `macos/NEO/Views/KeyboardReturn.swift`, `macos/NEO/Views/SystemNotifications.swift`,
  `macos/NEO/Views/PanelWindowController.swift` and
  `macos/NEO/Views/PanelWindow.swift` (research N2). Connect it in
  `macos/NEO/App/AppDelegate.swift`.
- [X] T028 ⚠️ OWNER [US3] Check M36 and record it. If the keyboard does not go back, apply the fallback before going on.

**Checkpoint**: user stories 1 to 3 work together.

---

## Phase 6: User Story 4 - Silence for one hour (P2)

**Goal**: one quiet hour that ends alone.

**Independent Test**: M37.

### Tests

- [X] T029 [P] [US4] Tests in `macos/NEOKit/Tests/NEOCoreTests/SilenceTests.swift`: "nil unless `now < until <= now + 1 h`", at both
  limits, with a clock that goes back and with a damaged value.
- [X] T030 [US4] Tests in `macos/NEOTests/NotificationsViewModelTests.swift`, `macos/NEOTests/NotificationSettingsTests.swift` and
  `macos/NEOTests/MenuViewModelTests.swift`: nothing is sent while silenced, and what started then is not sent later
  (FR-018); the end survives a restart (FR-019); resume; turning off ends it; the menu's silenced entries, with the time in both
  languages (FR-017).

### Implementation

- [X] T031 [P] [US4] Create `macos/NEOKit/Sources/NEOCore/Silence.swift`.
- [X] T032 [US4] Add `notifications.silencedUntil` to `macos/NEO/Model/NotificationSettings.swift`, `silence` and `resume` to
  `macos/NEO/ViewModels/NotificationsViewModel.swift`, with an injected clock and no timer (research N7), and the entries to
  `macos/NEO/ViewModels/MenuViewModel.swift` with their texts in both languages.

**Checkpoint**: every user story is complete.

---

## Phase 7: Polish and Close

- [X] T033 [P] Update `CLAUDE.md` §6 (the new types and the adapter).
- [X] T034 [P] Update `README.md`, `README.es.md`, `CHANGELOG.md` and `CHANGELOG.es.md`.
- [X] T035 Run `scripts/ci-gates.sh` on the final tree. Put deliberate faults, one at a time, in a temporary copy of the new
  files and check that a test catches each one. Record both.
- [X] T036 Run `/code-review` on the branch. Record each finding and its resolution, and repeat T035's gates after the
  fixes.
- [X] T037 ⚠️ OWNER Check the rest of M34, M35, M37 (one hour) and M39, and record them.
- [X] T038 Measure idle use (SC-008) as quickstart.md §4 says and record it.
- [X] T039 Check SC-001 to SC-008 and FR-001 to FR-021 against `specs/007-notifications/evidence.md`.
- [ ] T040 ⚠️ OWNER With the owner's go-ahead: commit, push `feature/007-notifications` and open a pull request into `dev`. After
  the merge, comment on ANP-23. Its Linux part needs a ticket of its own, which the owner decides, before it is Done.
  Then close Sprint 6 if all its tickets are Done, telling the owner. Comment on ANP-24 that the failed-run rule is
  ready to be connected.

---

## Dependencies and Execution Order

- **Phase 1**: T001 is independent. T002 before T003, and T003 before T015.
- **Phase 2**: T004–T006 in parallel, then T007–T009 in parallel.
- **US1**: follows Phase 2. T010 and T011 before T012–T015; T014 follows T012 and T013; T015 follows T014.
- **US2**: follows US1.
- **US3**: follows US2. T022 and T024 can be written at any time after Phase 2.
- **US4**: follows US2. It edits the same files as US3, so they go one after the other.
- **Polish**: T033 and T034 after US4; T035 to T040 in order. T037's hour cannot run during T038's measurement.

## Parallel Opportunities

- T004 to T006; T007 to T009; T012 and T013; T022 and T024; T029 with US3; T033 and T034.

## Implementation Strategy

1. **MVP**: Phases 1 to 4. NEO notifies and can be turned on and off. Stop and try it.
2. **Add US3**, with its one risk, the keyboard, checked at once.
3. **Add US4**, then polish, measure, review and open the pull request.

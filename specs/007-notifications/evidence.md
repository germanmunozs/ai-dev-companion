# Evidence: Notifications (macOS)

## Consistency analysis (2026-12-26)

`/speckit-analyze` ran after the owner approved the tasks. No critical finding, no constitution conflict, and every
requirement has a task. The owner approved the seven fixes ("Sí, aplícalas"):

| ID | Fix |
|---|---|
| U1 | A click with NEO closed opens the panel at once; the feature is chosen when the first reading has it. |
| U2 | A panel opened by a click never takes the keyboard a second time. |
| U3 | A permission that macOS refuses without asking is shown as blocked. |
| I1 | `CLAUDE.md` rule 9 changes in Phase 1, before the framework is used. |
| I2 | `/code-review` goes before the owner's last checks and the measurement. |
| C1 | M34 has ten waits with live updates and ten without them. |
| A1 | Choosing another project removes every notification of the previous one. |

## T001: notifications from a locally signed app (2026-12-26), passed

A throw-away app outside the repository, macOS 27.3, signed ad hoc as NEO's builds are. The owner opened it, allowed the
notifications, clicked both and closed the panel each time. The facts below are from the app's log and macOS's.

- **First try, in `/private/tmp`**: refused without asking, "Notifications are not allowed for this application". The
  notification service logged that it could not find an app with that identifier. Copies in `~/Library/Caches` and in
  Xcode's DerivedData, with the same signature, were accepted.
- **Second try, in DerivedData**: macOS asked, and the permission was granted. The first notification was shown and
  clicked with the app running; the second, with the app closed: macOS opened it and gave it the click.
- **The keyboard**: at the first click the app was not active and the user's app was in front. The panel received 9 key
  presses. When it closed, the test app was active and in front, also one second later, so the keyboard had not gone
  back. At the second click it did go back. NEO must do it itself (research N2).
- The owner did not report the result in words; the log shows each step.

## T002–T003: the gates (2026-12-26), passed

- **Before the rules existed**, `scripts/test-architecture-gate.sh` failed exactly the three new cases, "expected exit 1,
  got 0": `NotificationSettings` in a view, and `UserNotifications` imported in another view and in `App/`.
- **After**: all its cases pass. `import UserNotifications` in `Views/SystemNotifications.swift` is accepted.
- **The new search of G5**, run with the gate's own lines on a temporary copy: the clean copy passes; a button, a text
  field, `setNotificationCategories` with an unnamed category and `categoryIdentifier` each fail it; the constant of an
  ordinary click, `UNNotificationDefaultActionIdentifier`, passes.
- `scripts/ci-gates.sh`: every gate passed, 0 warnings; 192 and 99 package tests, and the app's tests.
- `CLAUDE.md` rule 9 and §8 are updated.

## T004–T009: the pure rules (2026-12-26), passed

- **Before the types existed**, the new tests did not compile: "cannot find 'NotificationSubject' in scope". The compiler
  stopped there, so the message for the other two types was not seen.
- **After**: `swift test --package-path macos/NEOKit` passes with 212 and 99 tests; 20 of them are new.
- **SC-002**: 200 random projects of 40 readings each give the same as a second implementation that looks back through
  the whole history. A failure names its seed.
- Format, the searches of G5 and G6, and G8 pass. The app's tests pass, with nothing in the app changed.

## T010–T015: one notification for each new wait (2026-12-26), passed with fakes

- **Before the types existed**, the app's tests did not compile: "cannot find 'NotificationSettings' in scope". The
  compiler stopped there, so the messages for the other types were not seen.
- **After**: `xcodebuild … test` succeeds with 226 tests (206 before), 0 warnings; the package's 212 and 99 tests, format,
  the searches of G5 and G6, and G8 pass.
- `import UserNotifications` is only in `Views/SystemNotifications.swift`.
- **Not verified yet**: the adapter with the real Notification Center. No test touches it and nothing in the app uses it
  until T020; T021 checks it on the owner's Mac, with a feature whose name has a `%`, because Apple's documentation gives
  that sign a special meaning in a notification's body.

## T016–T020: turn on, turn off and the menu (2026-12-26), passed

- **Before the code existed**, the app's tests did not compile: "extra argument 'notifications' in call".
- **First run after it**: 232 of 233 passed. The other, `ShortcutViewModelTests/menu()`, counted the menu's items from the
  top and the new item moved them by one; its index was corrected.
- **After**: `xcodebuild … test` succeeds with 233 tests, 0 warnings; the package's 212 and 99 tests, format, the searches of
  G5 and G6, and G8 pass.
- `NSMenu` is not `Sendable`, so an object of its own, `OpenMenu`, follows the permission while the menu is open.

## T021: the real app (2026-12-26), M33 and the live part of M34 passed; M38 open

NEO built with the identifier `io.github.germanmunozs.neo.m33`, in Xcode's DerivedData, with an invented project of 11
features. A helper moved them to `implemented` and wrote the time; macOS's log gives the rest.

- **A first "todo bien" was not counted**: the log showed that this NEO had not been opened yet.
- **M33**: with notifications off, a feature started waiting and macOS logged no request and no notification. Turning them
  on made one request for alerts, which the owner allowed. The feature that already waited was not notified.
- **M34, live**: ten features, one at a time, gave ten notifications, each shown about 0.5 s after the change (limit: 3 s).
  The part without live updates is still to do (T037).
- **Restart**: the owner opened NEO again with 11 features waiting. No notification, no new request, and the choice was
  still on.
- **The `%` sign**: the owner reports that the notification says `002-cien%listo` whole. The log does not have the text.
- **M38**: the owner reports that the menu was right with notifications blocked and allowed again. macOS's log has no
  change of the permission since the first answer, so this is not confirmed. To be repeated with T028.

## T022–T027: a click opens the panel (2026-12-26), passed with fakes

- **Before the code existed**, the app's tests did not compile: "cannot find type 'KeyboardReturn' in scope".
- **After**: `xcodebuild … test` succeeds with 247 tests (233 before), 0 warnings; the package's 212 and 99 tests, format, the
  searches of G5 and G6, and G8 pass.
- Giving the keyboard back is an object of its own, `Views/KeyboardReturn.swift`, shared by the notifications' adapter,
  which knows of the click, and the panel's window, which knows of the closing.
- A click outside the panel does not give the keyboard back: the user is going to another app, which may not be active
  yet when the panel closes.

## T028 and the rest of T021: M36 and M38 (2026-12-27), passed

NEO with the identifier `io.github.germanmunozs.neo.m36`, outside any temporary folder. A helper made one feature wait
after each click and noted, four times per second, the app in front and NEO's chosen feature. The rest comes from macOS's
log and from the owner, who confirmed what was on screen ("Sí, los tres").

- **M36, ten clicks**: in 10 of 10 NEO chose the notification's feature (SC-005), and in 10 of 10 the app used before was
  in front again after closing the panel, with Escape or with a click elsewhere. The owner kept typing without clicking,
  also in full screen. An eleventh click did the same.
- **M36, NEO closed**: at 00:09:33 macOS found no NEO running, opened it for the click, and the panel appeared with the
  feature (owner). The feature was already the chosen one, so this click does not show that a feature is chosen after the
  first reading; the tests of T023 do.
- **M38**: the permission was withdrawn at 00:10:37 and given back at 00:11:23, both in macOS's log. In between, three new
  waits were not shown; the next one after it was, with nothing done in NEO. The menu said that macOS was blocking the
  notifications, and stopped saying it (owner). This closes what T021 left open.

## T029–T032: silence for one hour (2026-12-27), passed with a fake clock

- **Before the code existed**, neither target's tests compiled: "cannot find 'Silence' in scope", "value of type
  'NotificationSettings' has no member 'notificationsSilencedUntil'".
- **After**: 257 app tests (247 before), the package's 214 and 99, format, the searches of G5 and G6, and G8 pass, 0
  warnings.
- **Found by a test**: `Date.FormatStyle` writes "9:00" for the United Kingdom, where `DateFormatter` writes "09:00". The
  menu uses `DateFormatter`.
- In Spanish the line reads "Notificaciones silenciadas (fin: 9:00)": "hasta las" would be wrong at one o'clock.
- The real hour, with a restart in the middle, is still to be checked (M35 and M37, phase 7).

## T033–T034: documentation (2026-12-27), done

`CLAUDE.md` §6, `README.md`, `CHANGELOG.md` and their Spanish versions.

## T035: gates and deliberate faults (2026-12-27), passed

- `scripts/ci-gates.sh` on the final tree, after the fixes of T036: exit 0, 0 warnings, 214 and 99 package tests, and
  the app's 259.
- 28 deliberate faults, one at a time, in temporary copies: 2 in `Silence`, 26 in the app (sending, silence, clicks,
  removal, preferences, menu time, keyboard). A test fails with each one.
- **Two were not caught at first**: a second click that did not stop the check after a click outside, and a click outside
  that gave the keyboard back at once. Their tests waited a fixed time, which was too short on a busy Mac. Now the test
  decides when that time is over, and both are caught.

## T036: `/code-review` (2026-12-27), 2 findings fixed

| Finding | Resolution |
|---|---|
| After a click on a notification, a click on the menu bar, the Dock or another notification closed the panel and left the keyboard with NEO, which had no window | Fixed: half a second after such a click, NEO gives the keyboard back if it is still active (research N2). Test `keyboardClickOnNoApp` |
| After a click on a notification and ⌘Tab to another app, the panel came back from one of NEO's dialogs without the keyboard | Fixed: the pending return ends when NEO stops being active. Test `keyboardAfterLeaving` |

Both change what M36 checked on 2026-12-27, so T037 repeats it on the final build.

## T039: requirements and success criteria (2026-12-27)

Tests without a file name are in `NotificationsViewModelTests`.

| Requirement | Evidence |
|---|---|
| FR-001, FR-003 | `ReviewWatchTests`, `newWait`, `failure`, `bytes`; T021 |
| FR-002 | `firstReading`, `anotherProject`, `off`; T021 (restart, and turning on with a feature waiting) |
| FR-004 | `several`, `StatusTextTests/notifications`; M35 |
| FR-005 | `AgentRunWatchTests`, `agentRun`, `agentRunOff`. Nothing calls it in the app |
| FR-006 | `otherStates`, `ReviewWatchTests` |
| FR-007 | `removal`, `unreadable`, `projectChange`, `restart`, `order`, `silencedRemoval`; M35 |
| FR-008, FR-011 | `StatusTextTests`: `notifications`, `hostileNotifications`; T021 (`%`) |
| FR-009 | Gate G5; `MenuViewModelTests` (the list of intents) |
| FR-010 | `clickOne`, `clickSeveral`, `clickOther`, `clickBytes`, `clickIgnored`, `clickAtLaunch`, `clickAtLaunchDropped`, `lastClick`, `PanelViewModelTests/show`; M36 |
| FR-012 | `SystemNotifications` asks only for alerts and sets no sound; macOS's log says `hasSound: false` |
| FR-013 | `onlySends`; T021 |
| FR-014, FR-016 | `NotificationSettingsTests`, `blocked`, `MenuViewModelTests/notificationSituations`, `StatusMenuTests/followsThePermission`; M33, M38 |
| FR-015 | `asks`, `launch`; M33 |
| FR-017, FR-018 | `SilenceTests`, `silence`, `resume`, `silencedWhileWaiting`, `MenuViewModelTests/silencedMenu`; M37 |
| FR-019 | `NotificationSettingsTests`, `launch`, `silenceAtLaunch`; T021 (the choice), M37 (the silence) |
| FR-020 | `onlySends`; gates G5 and G6; only local requests, without a trigger |
| FR-021 | `LocalizationCatalogTests/notificationKeys`, `MenuViewModelTests`; M39 |

| Criterion | Result |
|---|---|
| SC-001 | Live: 10 of 10, about 0.5 s (T021). Without live updates: 10 of 10, at most 27.2 s (T037). Met |
| SC-002 | Met: 200 random projects of 40 readings (`ReviewWatchTests`), and the sequences above |
| SC-003 | Met: M33 |
| SC-004 | Met: T037 |
| SC-005 | Met: 10 of 10 (T028); 5 of 5 more on the final build (T037) |
| SC-006 | Met: gate G5 finds no way to add a button or a text field |
| SC-007 | Met: `hostileNotifications`, `NotificationSubjectTests`; `%` on the owner's Mac |
| SC-008 | Met: T038 |

## T038: idle use (SC-008, 2026-12-27), met

The method of spec 006 T051: 300 s after a 60 s warm-up, every 10 s, on ai-dev's own repository, Release builds, ai-dev
v0.7.0, MacBookPro18,3 (M1 Pro), macOS 27.3, notifications on, both runs at the same time.

| Run | CPU | Memory | Largest CPU in one interval, NEO alone |
|---|---|---|---|
| Live, NEO and its ai-dev | 0.036 % | 28.0 MB | 0.1 % |
| Polling, NEO | 0.033 % | 16.0 MB | 0.1 % |

- In polling, the ai-dev processes that start and end between two samples are not counted.
- macOS had never been asked for permission for these two builds, and no feature started waiting while they were
  measured.

## T037: the last checks with the owner (2026-12-27), passed

The final build, with the identifier `io.github.germanmunozs.neo.m37` and an ai-dev wrapper that makes live updates
unavailable, so NEO polled all the time. The times are from a helper and macOS's log; the owner confirmed what was seen
and heard ("Sí, todo así").

- **M34, without live updates**: ten features, one at a time, gave ten notifications, 2.4 to 27.2 s after the change
  (limit: 35 s). With T021 this meets SC-001.
- **M35, several**: three features in one reading gave one notification. The owner clicked it: the panel opened on
  Features and the chosen feature stayed.
- **M35, removal**: macOS removes a clicked notification by itself, so it was checked with two others that nobody had
  clicked. 10 s after their features stopped waiting, NEO removed both, while silenced.
- **The two fixes of T036**: after a click on the Wi-Fi icon the owner went on typing in the editor without clicking
  it; after ⌘Tab and a dialog, the panel came back and Escape closed it.
- **M39**: VoiceOver read the menu and a notification, both in Spanish and in English.
- **M37**: silenced at 00:43:26. Five features started waiting during the hour, and macOS's log has no notification until
  01:46:06. NEO was opened again at 00:51:58, in English, with the same end, 01:43, which the menu said before and after.
  Another feature started waiting at 01:45:35, after the end, and was notified 31 s later (polling). The five were not
  notified then. This meets SC-004.

## T040: pull request and Jira (2026-12-27)

- PR https://github.com/germanmunozs/ai-dev-companion/pull/21 into `dev`, one commit (`9c3bc97`). CI passed, also on `dev` after
  the owner merged it the same day (`931d571`).
- **ANP-23** has the evidence (comment 10077). At the owner's request ("Sí, hazlo") its Linux part is now ANP-48, in
  Sprint 10. ANP-23 keeps the macOS part, says that ANP-24 connects the notification of failed runs, and is Done
  (comment 10079).
- **ANP-24**: a comment says what is ready and what is left there (comment 10078).
- **Sprint 6** is closed: its two tickets, ANP-22 and ANP-23, are Done. It had not started, so it was started and closed
  the same day.

# Research: Notifications (macOS)

**Date**: 2026-12-26. Facts marked *measured* come from a throw-away app outside the repository, on the owner's Mac
(macOS 27.3), with NEO's kind of signature (ad hoc, no team).

## N1. A locally signed NEO can notify

- **Decision**: use the system's `UserNotifications` framework, local requests only, asking only for alerts.
- **Measured**: macOS asked for the permission, the owner allowed it, and two notifications were shown and clicked.
- **Measured**: the same app in `/private/tmp` was refused without any question ("Notifications are not allowed for this
  application"), because macOS does not find an app there by its identifier. In `~/Library/Caches` and in Xcode's
  DerivedData it was accepted. **NEO builds for manual checks must not run from a temporary folder.**
- **Alternatives**: `NSUserNotification` is deprecated; `osascript` is forbidden (rule 2); a window drawn by NEO would
  ignore Focus and Notification Center.

## N2. A click activates NEO, so the keyboard must be given back

- **Measured**: when the click arrives, NEO is not active yet and the front app is still the user's. Shortly after,
  macOS activates NEO. On closing the panel NEO stayed in front, so typing did not return to the user's app. Spec 006
  never had this problem, because its panel opens without activating NEO.
- **Decision**: on the click, remember the front app. When the panel closes and NEO is still active, activate that app,
  as NEO's dialogs already do (`TargetDialogs.whileActive`). If the user went to another app,
  NEO is no longer active and nothing is done.
- **A click outside the panel** closes it before macOS activates the app that was clicked, so NEO looks again half a
  second later. A click on the menu bar, the Dock or another notification activates no app: NEO is still active then,
  and gives the keyboard back (found by the code review, T036).
- `PanelWindow.takeKeyboard` takes the keyboard once more when NEO stops being active, because after one of NEO's dialogs
  that is expected. After a click on a notification it must not: NEO stops being active when the user goes to another
  app, for example with ⌘Tab, and the panel would take the keyboard from it.
- **Fallback**: if the previous app is gone, hide NEO (`NSApplication.hide`), which lets macOS choose, and show its
  windows again without activating it.

## N3. A click when NEO is closed

- **Measured**: macOS opens NEO and delivers the click about 5 ms after launch, if the delegate is set in
  `applicationWillFinishLaunching`, where NEO's composition root already is.
- **Decision**: the panel opens at once, with "Reading…", so the keyboard is taken only at the click and never seconds
  later. Before the first reading NEO cannot know whether the feature exists, so it chooses it when that reading
  arrives, only if the panel is still open. Only the last click counts.

## N4. Deciding what is new

- **Decision**: a pure value in `NEOCore`, `ReviewWatch`, that remembers for each feature *waiting*, *not waiting* or
  *never readable*. It takes one successful reading and gives the features that start waiting.
- **Why not the watch events**: `workflow_state_changed` is not sent when NEO polls, after a restart or after a gap.
  Comparing readings is one rule for every mode, and repeated readings give nothing new (FR-003).
- **Failed readings** are not passed to it, so it compares with the last thing NEO knew (spec, *Edge Cases*).
- **Coalescing**: NEO's observation loop may join changes made in the same turn. Only the latest matters: a wait that
  started and ended in between needs nobody.
- It is not stored. After a restart the first reading is a new starting point (owner's decision).

## N5. Where the logic lives

- **Decision**: `NotificationsViewModel` observes the service's snapshot, applies `ReviewWatch`, the setting and the
  silence, and talks to the system through a protocol, `NotificationCenterPort`. The adapter is in `Views/`, with the
  other adapters of system effects.
- Requests to the system are asynchronous. The ViewModel sends them one after another, so a removal can never overtake
  the notification it must remove.
- **Alternative**: inside `StatusRefresher`. Rejected: it would mix reading with presentation (ADR-007).

## N6. The permission

- **Decision**: NEO stores only what the user wants. Whether macOS allows it is read, never stored: at launch, after
  asking, and each time the menu opens. If the user allows it later in System Settings, it works without another step.
- The answer takes a few milliseconds (*measured*: 2 ms) but is asynchronous, so the menu opens with the last known
  answer and is updated while open if it changed.
- **Measured**: macOS can refuse without asking, with an error, and the permission stays *not asked* (N1). NEO treats an
  error of the request as *denied*, so the menu says that macOS is blocking the notifications instead of waiting forever.
- `requestAuthorization` is called only from "Turn On Notifications" (FR-015). The setting is read only if the user has
  turned them on.

## N7. The silence

- **Decision**: store the end time. It counts only if it is later than now and at most one hour away; otherwise there
  is no silence. So a wrong clock or a damaged value never silences for longer.
- No timer: the end is checked when something would be sent and when the menu opens.

## N8. Text

- **Decision**: a fixed title, "Waiting for your review", and the feature's id in the body. What is expected is then
  always whole, however long the id is (FR-011).
- The id passes through `PlainText.singleLine` and is cut in the middle, as in the bubble. It is given as plain content,
  never as a format or a localized key.

## N9. Safety that a gate can check

- **Decision**: rule A7 of gate G8 allows `import UserNotifications` only in `Views/SystemNotifications.swift`, and a new
  search in G5 finds any `UNNotificationAction`, `UNNotificationCategory`, `UNTextInput…`, `setNotificationCategories` or
  `categoryIdentifier`. Buttons are only
  possible through them, so FR-009 is checked on every pull request.

## N10. Agent runs

- **Decision**: a pure rule, `AgentRunWatch`, gives one notice when a run becomes *ended* with `agent_failed` or
  `execution_failed`. It uses spec 004's `AgentRunStatus`. The ViewModel has the text and the sending, with tests, but
  the composition root feeds it nothing until ANP-24.

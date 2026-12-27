# Feature Specification: Notifications (macOS)

**Feature Branch**: `feature/007-notifications`

**Feature ID**: `007`

**Jira**: ANP-23 (system notifications with a temporary silence; RF-09), in epic ANP-4 (read-only MVP). Only macOS
is in scope.

**Created**: 2026-12-26

**Status**: Approved for planning on 2026-12-26 ("Sí, apruebo")

**Input**: After spec 006 was merged and closed, the owner chose ANP-23 ("Ya fusioné el #20, empieza con ANP-23",
2026-12-26). This is a declared, unauthenticated assertion.

## Clarifications

### Session 2026-12-26

All the owner's answers below are declared, unauthenticated assertions.

- **Agent failures.** ANP-23 asks to notify them, but NEO launches no agent before ANP-24, and `ai-dev watch` reports
  no agent run, so NEO cannot know of one. The owner chose "Regla lista, sin conectar": the rule and its text are
  written and tested now, and ANP-24 connects them, as spec 004 did with Preocupada. Option rejected: moving the
  criterion to ANP-24.
- **What was already waiting.** The owner chose "Solo cambios nuevos": NEO notifies only what starts waiting for review
  while it is open. What was waiting before is on its face, bubble and panel. Options rejected: a summary at launch,
  and remembering what happened while NEO was closed.
- **Click.** The owner chose "Panel con esa feature": a click opens the panel on Now with that feature, which becomes
  the chosen one. Options rejected: the Features tab without changing the chosen feature, and no action.
- **Permission.** macOS requires the user's permission to show notifications. The owner chose "Al activarlas en el
  menú": notifications are off at first, and the permission is asked only when the user turns them on in NEO's menu.
  Options rejected: at the first notification, and at the first launch.
- **Approval.** The owner approved this specification as written on 2026-12-26 ("Sí, apruebo"), answering whether to
  approve spec 007 and go on to the plan.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Know that a feature waits for a review (Priority: P1)

A developer works in another window, or in full screen, and does not look at NEO. A feature becomes ready for review.
A system notification says which one.

**Why this priority**: it is the reason for the ticket. NEO's face only helps someone who looks at it.

**Independent Test**: turn notifications on, move a feature to `implemented` in a terminal, and read the notification.

**Acceptance Scenarios**:

1. **Given** notifications are on, **When** a feature of the project becomes `implemented`, **Then** one notification
   says that it waits for the user's review, whether or not it is the chosen feature.
2. **Given** features that already wait for review, **When** NEO opens, the user chooses another project or turns
   notifications on, **Then** no notification appears for them.
3. **Given** a feature already notified, **When** NEO reads the project again and it still waits, **Then** it is not
   notified again.
4. **Given** several features start waiting in the same reading, **When** NEO notifies, **Then** one notification
   says how many they are and names the first.
5. **Given** a notification still in Notification Center, **When** none of its features waits for review any more,
   **Then** NEO removes it.

---

### User Story 2 - Turn notifications on and off (Priority: P1)

The user decides whether NEO may interrupt. NEO asks macOS for the permission only then.

**Why this priority**: without the permission there are no notifications, and asking for it uninvited would break
NEO's promise to be quiet.

**Independent Test**: on a Mac where NEO has never asked, open NEO, then turn notifications on from its menu.

**Acceptance Scenarios**:

1. **Given** NEO is opened for the first time, **When** a feature starts waiting for review, **Then** there is no
   notification and no permission question.
2. **Given** notifications are off, **When** the user turns them on in the menu, **Then** macOS asks for its permission
   if it has not asked before, and the menu shows them on once it is granted.
3. **Given** macOS denies the permission or it is withdrawn later, **When** the user opens the menu, **Then** it says
   that macOS is blocking NEO's notifications and where to allow them. It never shows them as working.
4. **Given** notifications are on, **When** the user turns them off, **Then** no more appear, also after NEO restarts.

---

### User Story 3 - Go from the notification to the feature (Priority: P2)

The user clicks the notification and sees what to review.

**Why this priority**: it saves a search, but the notification is already useful without it.

**Independent Test**: with another feature chosen, click a notification.

**Acceptance Scenarios**:

1. **Given** a notification about one feature, **When** the user clicks it, **Then** that feature becomes the chosen
   one and the panel opens on Now with its guide.
2. **Given** a notification about several features, **When** the user clicks it, **Then** the panel opens on Features
   and the chosen feature does not change.
3. **Given** the feature no longer exists or the current project is another one, **When** the user clicks an old
   notification, **Then** the panel opens and the chosen feature does not change.
4. **Given** any notification, **When** the user looks at its options, **Then** none approves, abandons, runs an agent
   or changes any state.

---

### User Story 4 - Silence for one hour (Priority: P2)

The user needs to concentrate. A right click on NEO silences the notifications for one hour, and they come back alone.

**Why this priority**: ANP-23 asks for it, and it avoids turning notifications off and forgetting them.

**Independent Test**: silence, move a feature to `implemented`, and check that nothing appears; resume and repeat.

**Acceptance Scenarios**:

1. **Given** notifications are on, **When** the user chooses to silence them for one hour, **Then** none appears during
   that hour, and the menu says until what time.
2. **Given** they are silenced, **When** a feature starts waiting for review, **Then** NEO's face, bubble and panel show
   it as always.
3. **Given** they are silenced, **When** the hour ends or the user resumes them, **Then** later changes are notified,
   and the ones that happened during the silence are not.
4. **Given** they are silenced, **When** NEO restarts within the hour, **Then** the silence keeps its end time.

### Edge Cases

- **Reading fails and recovers, or the Mac sleeps.** NEO compares with the last thing it knew of the same project, so a
  feature that started waiting meanwhile is notified once.
- **A feature appears already waiting**, for example after changing branch: it is notified. A feature whose state
  was never readable and turns out to be waiting is not: NEO cannot tell whether that is new.
- **A feature stops waiting and starts again.** It is notified again.
- **Back to the same project** after choosing another one: what waits then counts as already waiting.
- **The clock changes, or a stored end time is wrong.** A silence never lasts more than one hour from the moment NEO
  reads it.
- **Focus or Do Not Disturb.** macOS decides whether to show the notification; NEO never asks to get past it.
- **One of NEO's dialogs is open** when a notification is clicked: the panel does not open, as with the shortcut
  (spec 006), and the chosen feature does not change.
- **Hostile text** in a feature's name: line breaks, control and direction characters, very long names, text that looks
  like a link or formatting.
- **NEO is closed** and one of its notifications is clicked: macOS opens NEO and the panel opens at once, still reading.
  The feature is chosen when the first reading has it, if the panel is still open.

## Requirements *(mandatory)*

### Functional Requirements

#### What is notified

- **FR-001**: With notifications on and not silenced, NEO MUST send one notification when a feature of the current
  project starts waiting for review: it is `implemented` now and, the last time NEO knew it, it was not or it did not
  exist.
- **FR-002**: The first reading of a project after NEO opens or the project is chosen MUST NOT notify. Turning
  notifications on MUST NOT notify what already waits.
- **FR-003**: The same wait MUST NOT be notified twice, whatever number of readings, restarts of the live updates or
  switches between live updates and periodic reading happen.
- **FR-004**: Features that start waiting in the same reading MUST share one notification, which names the first in
  ai-dev's order and says how many others there are.
- **FR-005**: NEO MUST have a rule that gives one notification for each failed agent run (`agent_failed` or
  `execution_failed`), and none for one that ends well. No part of the app feeds it before ANP-24, so it sends nothing yet.
- **FR-006**: Nothing else MUST be notified: no suggestions, environment problems, celebrations or unreadable states.
- **FR-007**: NEO MUST remove a review notification when none of its features waits any more, and every notification of
  a project, of any kind, when another one is chosen.

#### The notification

- **FR-008**: It MUST say which feature and what is expected, with the same meaning as the bubble. It MUST NOT say or
  suggest that anything was approved.
- **FR-009**: It MUST have no buttons or text fields, and no way to approve, abandon, run an agent or change any state.
- **FR-010**: Clicking it MUST open the panel: on Now with its feature chosen when it is about one feature that still
  exists in the current project; on Features when it is about several; and otherwise without changing the chosen
  feature.
- **FR-011**: Text from the project or ai-dev MUST be shown as plain text, on one line, shortened if needed so that
  what is expected stays visible.
- **FR-012**: It MUST appear without sound, and MUST respect the system's own settings for NEO and Focus.
- **FR-013**: Sending a notification MUST NOT take the keyboard, open the panel or change NEO's face.

#### Turning on, off and silencing

- **FR-014**: Notifications MUST be off until the user turns them on in NEO's menu, and the menu MUST show whether they
  are on.
- **FR-015**: NEO MUST ask for the system's permission only when the user turns them on.
- **FR-016**: When the system does not allow them, the menu MUST say so and where to allow them, and MUST show the
  current situation each time it opens.
- **FR-017**: While they are on, the menu MUST offer to silence them for one hour. While silenced, it MUST say until
  what time and offer to resume them.
- **FR-018**: Silence MUST affect only notifications. What starts waiting during it MUST NOT be notified later.
- **FR-019**: The choice and the end of the silence MUST be kept in NEO's own preferences and survive a restart.

#### Safety and languages

- **FR-020**: NEO MUST learn of changes only from the readings of spec 006, with no additional ai-dev command. It MUST
  NOT use the network, and notifications MUST be local.
- **FR-021**: NEO's own texts MUST exist in English and Spanish, and the menu items MUST be readable by the screen
  reader.

### Key Entities

- **What NEO knew**: for the current project, the last known state of each feature. It is not kept when NEO closes.
- **Notification**: what it is about (one feature, several, or an agent run), its project, and its text.
- **Notification setting**: on or off, as the user chose it.
- **System permission**: not asked, allowed or denied. macOS owns it.
- **Silence**: none, or the time it ends.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A feature that starts waiting is notified within 3 seconds of ai-dev's event with live updates, and within
  35 seconds without them, in 10 of 10 tries.
- **SC-002**: In every tested sequence of readings, with failures, repeated readings and changes of project, each new
  wait gives exactly one notification, and everything else gives none.
- **SC-003**: Someone who never turns notifications on sees no notification and no permission question.
- **SC-004**: During one hour of silence with at least 5 features that start waiting, no notification appears, and the
  first change after it is notified.
- **SC-005**: After a click on a notification about one feature, the panel shows that feature in 10 of 10 tries.
- **SC-006**: No notification has a button or an action that changes state.
- **SC-007**: The hostile texts of *Edge Cases* are shown as plain text (0 interpreted).
- **SC-008**: Idle use stays within ANP-10's budget (CPU below 1 %, memory below 150 MB) with notifications on.

## Assumptions

- **Scope.** Out of scope: Linux (ANP-23 also names it; the Linux work is ANP-8 and later), several projects (ANP-20,
  ANP-27), launching agents (ANP-24), actions (ANP-25), other silence lengths, and choosing which events notify.
- **ANP-23 in Jira.** Its Linux criterion needs a ticket of its own before ANP-23 can be Done, as was done for ANP-16
  and ANP-17. The owner decides that at the end.
- **No sound**, because NEO must be quiet (constitution, principle V). The user cannot change it in NEO.
- **Nothing is sent when the silence ends.** NEO's face already shows what waits.
- **Notifications of a closed NEO** stay in Notification Center until macOS or the user removes them. They may be out of
  date until NEO opens again.
- **Permission.** Notifications are a permission NEO needs for this feature, and principle IV allows those. CLAUDE.md
  rule 9 will name it, as asked only when the user turns them on.
- **Local builds.** NEO is still signed only to run locally. The plan must first prove on the owner's Mac that macOS
  shows notifications from such a build.
- **Specifications changed by this one.** Spec 006 FR-021 lets the panel take the keyboard only when the user opens it:
  a click on a notification counts as opening it.

# Data Model: Notifications (macOS)

## NEOCore (pure)

### ReviewWatch

| Member | Meaning |
|---|---|
| `known` | nil before the first reading; then, for each id (compared by bytes), `waiting`, `notWaiting` or `neverReadable` |
| `waiting` | the ids that wait now, in ai-dev's order |
| `observe(ProjectSnapshot) -> [String]` | the ids that start waiting, in ai-dev's order |

| Before | The reading says | Result |
|---|---|---|
| no reading yet | anything | becomes the starting point; nothing starts |
| `notWaiting`, or the feature did not exist | `implemented` | **starts waiting** |
| `waiting` | `implemented` | nothing |
| `neverReadable` | `implemented` | `waiting`, without a notice |
| any | another state | `notWaiting` |
| `waiting` or `notWaiting` | unreadable | keeps what it was |
| did not exist | unreadable | `neverReadable` |
| any | the feature is gone | forgotten |

### AgentRunWatch

`observe(AgentRunStatus) -> Bool`: true once for each run that becomes `ended` with `failed` or `executionFailed`.
Two runs differ by the instant they ended.

### Silence

`Silence(until:now:)` is nil unless `now < until <= now + 1 h`.

### NotificationSubject

What a notification is about. It travels with the notification and comes back with the click.

| Case | Content |
|---|---|
| `reviews` | the project's path and the ids, at least one, in ai-dev's order |
| `agentRunFailed` | the project's path |

Decoding returns nil for anything incomplete or of another type; such a click only opens the panel.

## App: Model

### NotificationPreferences (protocol), NotificationSettings

| Key | Value |
|---|---|
| `notifications.enabled` | the user wants them; false when missing |
| `notifications.silencedUntil` | a date, or missing |

## App: ViewModels

### NotificationCenterPort (protocol)

`permission()` (`notAsked`, `allowed`, `denied`), `requestPermission()` (an error counts as `denied`), `send(id, title, body, subject)`,
`delivered()` (id and subject of each one still in Notification Center) and `remove(ids)`. It also delivers clicks.

### NotificationsViewModel

| State | Meaning |
|---|---|
| `isWanted` | stored choice |
| `permission` | last known answer of macOS |
| `silence` | computed from the stored date and the clock |
| `pendingFeature` | the feature of a click made before the project's first reading |

Intents: `turnOn`, `turnOff`, `silence`, `resume`, `menuWillOpen`, `clicked(subject)`.

On each published reading of the current project:

1. `ReviewWatch` observes it, always, also when notifications are off or silenced. So turning them on or resuming never
   notifies old waits (FR-002, FR-018).
2. If something starts waiting, and notifications are wanted and not silenced, one notification is sent.
3. If what waits changed, or it is the first reading, the delivered notifications of another project, of any kind,
   and the review ones none of whose features waits, are removed.

Another project resets `ReviewWatch`.

### Click

| Situation | Result |
|---|---|
| A dialog of NEO is open, or NEO has no place on screen | nothing |
| No reading of the current project yet | the panel opens at once: on Features for several features, otherwise on Now. A single feature is chosen when the first reading has it, only if the panel is still open |
| One feature, of the current project, that exists | it becomes the chosen one; panel on Now |
| Several features of the current project | panel on Features |
| Anything else | panel on Now; the chosen feature stays |

### PanelViewModel

New `show(tab) -> Bool`: opens the panel on that tab, or changes the tab if it is already open; false when it cannot.

# Data Model: Bubble and Panel (macOS)

New and changed types. Everything in `NEOCore` is `Sendable`, `Equatable` and pure.

## NEOCore: what NEO knows

### ProjectFeature (replaces `WatchFeature`)

| Field | Type | Rule |
|---|---|---|
| `id` | String | ai-dev's id, verbatim |
| `state` | `FeatureState` | as today |
| `next` | `NextStepReport` | as today |
| `artifacts` | `[ArtifactStatus]` | `name` and `status`, verbatim; size and time are not read |

`isUnreadable`: `state` is `stateInvalid` or `featureUnknown`.

### ProjectSnapshot

| Field | Type | Rule |
|---|---|---|
| `features` | `[ProjectFeature]` | ai-dev's order; ids are unique, a repeated one rejects the line |
| `setup` | `SetupReport` | validated by spec 005's rules, without the exit code |
| `environment` | `EnvironmentReport` | as today; each check also has `area`, `explanation` and `remediation`, which ai-dev's contract requires: without them the line is rejected |

`feature(id)` gives the feature, or nil.

### WatchEvent (changed)

- `snapshot(ProjectSnapshot)`; `featureAdded(ProjectFeature)`.
- New: `artifactsChanged(feature, [ArtifactStatus])` and `agentsConfigChanged(SetupReport)`. Both were
  `other` before.

### ProjectSession (replaces `LiveSession`)

The same sequence rules, phases and endings as `LiveSession`. It holds one `ProjectSnapshot` and applies
each event to it.

| Event | Effect |
|---|---|
| `snapshot` | replaces everything |
| `feature_added` | inserts by UTF-8 bytes; replaces a feature with the same id |
| `feature_removed` | removes |
| `workflow_state_changed`, `next_step_changed`, `artifacts_changed` | change that feature; an unknown id is a protocol error, since the state NEO holds is not ai-dev's |
| `agents_config_changed`, `environment_changed` | replace that part |

Its step is `changed(ProjectSnapshot, approvedFeature: String?)`, `nothing`, `ended` or `protocolError`.
`approvedFeature` follows CLAUDE.md §3 rule 4, for any feature.

### ObservationTarget and ObservationResult (changed)

- `chosenProject`: the project path, or nil when missing or empty. A missing feature no longer stops the
  observation.
- `ObservationResult.queried` is replaced by `project(ProjectSnapshot)`, `projectUnreadable(detail: String?)`
  (ai-dev answered that it cannot read the project) and `projectFailed(ReadFailure)` (no valid answer). The Target, Locate and Version cases stay. `nothingChosen` now means no project.
- `FeatureReads` is removed.

### EngineInputs (changed)

| Field | Type |
|---|---|
| `observation` | `ObservationResult` |
| `chosenFeature` | `String?` |
| `approval` | `RecordedApproval?` (`feature`, `at`), the last one |
| `agentRun`, `now` | as today |

### NEOStatus (changed)

- `featureID`: the feature the status is about; nil for the project's own states.
- `others`: how many more features share the state; 0 except for Esperando revisión and an unreadable
  feature.
- `UnknownReason`: `nextStepUnreadable` and `environmentUnreadable` are removed;
  `projectUnreadable(detail: String?)` is added.

The rules are in [contracts/state-map.md](contracts/state-map.md).

### PanelLayout, Placement

`Placement` gains `visibleFrame`. `PanelLayout.panel(for:)` and `PanelLayout.bubble(for:width:height:)` return a
`LayoutRect` (research P7).

### PanelShortcut

| Field | Type | Rule |
|---|---|---|
| `keyCode` | UInt32 | hardware key code |
| `modifiers` | option set: command, control, option, shift | at least one of the first three |
| `keyLabel` | String | one plain line of 1 to 20 characters; shown as recorded |

## AIDevClient

- `observe(_:)`: Target → Locate → Version → one `watch --once` read.
- `guide(project:featureID:)` → `ReadResult<GuideReport>`.
- `LiveUpdater.setProject(_:)`. `LiveUpdate.observation` and `recordedApproval(feature:)` carry the project
  path they belong to.

## App: Model

### ObservationSnapshot (changed)

Adds `project: ProjectSnapshot?`: what the last observation gave, nil when it failed. The tabs read it, so a
failed read clears them (FR-016). `isObserved` is false at launch and after choosing another project, until its
first observation: the tabs then say "Reading…", not the old project's status.

### GuideReader

`content`: `nothing`, `loading(feature)`, `loaded(feature, GuideReport, updating: Bool)` or `failed(feature,
ReadFailure)`. Requests: `show()`, `hide()`, `refresh()` ("Refresh Now"; nothing while hidden). After `hide()` nothing is read and the content is `nothing`.

### Preferences

`ObservationPreferences` stays. A new protocol, `ShortcutPreferences`, stores the shortcut under
`panel.shortcut` in NEO's own domain. A stored value that breaks a rule above counts as none.

## App: ViewModels

### PanelViewModel

| State | Meaning |
|---|---|
| `isOpen`, `isDialogOpen` | the window is on screen (`isVisible`) when open, with NEO placed and none of its dialogs open |
| `tab` | `now`, `features`, `agents`, `environment`; `now` on each opening |
| `rows` | the rows of the selected tab, as plain strings and roles |
| `highlighted` | index of the row with the focus. In Features it follows its feature when others come and go, from the first one on |
| `scrollRequests` | grows with each key that moves through the rows, so the view scrolls back to the highlight even if it does not move |

Intents: `toggle`, `open`, `close`, `select(tab)`, `key(PanelKey)`, `activate(row, at:)`,
`voiceOverMoved(to:)`, `refreshGuide` and `perform(action)`: `chooseProject`, `showFeatures` or `copy(text)`. None of them changes ai-dev's state.

Transitions: closed → open (Now, first row) → closed. Opening shows the guide reader; leaving Now or closing
hides it.

### BubbleViewModel

`text`, and `isVisible`: the pointer has rested on NEO for 200 ms, the panel is closed and NEO is placed.

### ShortcutViewModel

`current: PanelShortcut?`, `isWorking: Bool`. Intents: `restore()` at launch, `set(_:)`, `remove()` and
`change()`, which shows the dialog with the panel hidden.

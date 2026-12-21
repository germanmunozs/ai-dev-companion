# Data Model: Live Updates with `ai-dev watch` and a Manual ai-dev Path (macOS)

Adds to spec 001's [data-model.md](../001-notch-prototype/data-model.md); its entities are unchanged
unless named here. `NEOCore` types are pure (Foundation only, no I/O); `AIDevClient` types do I/O.

## NEOCore

### WatchEvent

One accepted line of `ai-dev watch --format json` ([contract](contracts/ai-dev-watch-consumption.md)).

| Field | Type | Rule |
|---|---|---|
| `seq` | `Int` | ≥ 1 |
| `kind` | `WatchEvent.Kind` | see below |

`Kind`:

- `snapshot(features: [String: FeatureState])` — keyed by `feature`; only features whose `state` object
  validates for their own id are kept, an invalid one rejects the line;
- `workflowStateChanged(feature: String, state: FeatureState)`;
- `featureAdded(feature: String, state: FeatureState)`;
- `featureRemoved(feature: String)`;
- `resyncRequired`;
- `watchStopped(reason: StopReason, detail: String?, remedy: String?)`, where `StopReason` is `signal`,
  `projectGone`, `watchUnavailable`, `internalError` or `other(String)`;
- `heartbeat`;
- `other(type: String)` — any other type, ignored.

`FeatureState` is spec 001's `WorkflowStateReport.Outcome` (`stateReported(WorkflowState)`,
`featureUnknown`, `stateInvalid`), validated with the exit code implied by the outcome.

`static func decode(line: Data) -> WatchEvent?` — nil for a line the contract rejects.

### LiveSession

The pure state machine of research W4, for one observed feature id.

| Field | Type | Meaning |
|---|---|---|
| `featureID` | `String` | the observed id |
| `lastSeq` | `Int?` | nil before the first event |
| `phase` | `.awaitingFirst`, `.live`, `.awaitingSnapshot`, `.ended` | |

`mutating func apply(_ event: WatchEvent) -> LiveStep`:

| `LiveStep` | When |
|---|---|
| `.state(FeatureState)` | a snapshot, or a change/add/remove of the observed id, in sequence |
| `.nothing` | heartbeat, other types, other features, events ignored while awaiting a snapshot, and `resync_required` (which only changes `phase`) |
| `.ended(StopReason, detail, remedy)` | `watch_stopped` |
| `.protocolError` | the first event is neither `snapshot` nor `watch_stopped` with `seq` 1; a gap or repeat other than a `snapshot` with a greater `seq` (applied as `.state`); any event after `.ended` |

Transitions: `awaitingFirst` → `live` (snapshot seq 1) or `ended` (watch_stopped seq 1); `live` →
`awaitingSnapshot` (resync) → `live` (snapshot with greater seq); `live` → `ended` (gap or repeat other than
a newer snapshot); any → `ended` (`watch_stopped`).

### Backoff

| Field | Type | Rule |
|---|---|---|
| `initial` | `Duration` | 1 s |
| `maximum` | `Duration` | 300 s |
| `resetAfter` | `Duration` | 60 s |
| `failures` | `Int` | consecutive failures |

`mutating func nextDelay(ranFor: Duration) -> Duration` — if `ranFor ≥ resetAfter`, `failures = 0`;
returns `min(initial × 2^failures, maximum)` and increments `failures`.

### UpdateMode

`off` · `starting` · `live` · `restarting(attempt: Int)` · `unavailable(detail: String?, remedy: String?)`
· `unsupported` · `notRetried(NotRetriedCause)` with `NotRetriedCause` = `projectGone` | `rejected`.

### PlainText (changed)

Gains `truncatedMiddle(_:to:)`: a text over the limit keeps its start and end around one "…", for paths in
the menu (contracts/ui-surface.md). `truncated(_:to:)` is unchanged.

### AIDevSource and AIDevInUse

`AIDevSource` = `automatic` | `manual(path: String)`.
`AIDevInUse` = `path: String`, `version: String?` (verbatim), `source: AIDevSource`, `usable: Bool` (false when
the manual path is set but the file is missing or cannot run; the menu says so).

### Changes to spec 001 entities

- `ObservationResult` gains `manualAIDevUnusable(path: String)` (Locate step, manual path set but not a
  regular executable).
- `UnknownReason` gains `manualAIDevUnusable(path: String)`; `StateEngine` maps one to the other.
- `ObservationResult` gains no live variant: a live `FeatureState` becomes
  `.queried(featureID:, .report(WorkflowStateReport(featureID:, outcome:)))`, so `StateEngine` is reused
  unchanged.

## AIDevClient

### AIDevLocator (changed)

Gains `manualPath: String?`. `func resolve() -> LocateResult`: `found(URL, AIDevSource)`,
`notFound`, or `manualUnusable(path)`. With a manual path set (not empty), only that file is considered; a
relative path is `manualUnusable`, like a missing file.

### AIDevClient (changed)

- `setManualPath(_ path: String?)` — replaces the locator's manual path, forgets the remembered executable,
  the version cache and the probe cache.
- `observe(_:)` unchanged in contract; Locate uses `resolve()`.
- `prepareLive(_ target:) async -> LivePreparation`: `ready(executable: URL, project: URL, featureID:
  String, inUse: AIDevInUse)`, `unsupported(inUse: AIDevInUse)` (probe failed), or `notReady` (an earlier
  step failed; the poll shows why).
- `inUse` — the last `AIDevInUse`, for the menu.

### StreamingProcess

Actor; one run of a long-lived child (research W3).

| Member | Meaning |
|---|---|
| `start(executable:arguments:currentDirectory:environment:) -> AsyncStream<StreamEvent>?` | nil when launch fails |
| `StreamEvent` | `.line(Data)` (without `\n`; an unterminated last line is discarded), `.lineTooLong`, `.exited(Int32)` (always last) |
| `stop()` | SIGTERM, then SIGKILL after 2 s |
| `processIdentifier` | for the registry and tests |

### LiveUpdater

Actor; supervisor of research W5.

| Member | Meaning |
|---|---|
| `updates: AsyncStream<LiveUpdate>` | `.observation(ObservationResult, target: ObservationTarget)` (the target its process was started for; the receiver ignores another target's, see [notes/late-results-of-previous-target.md](notes/late-results-of-previous-target.md)), `.mode(UpdateMode)`, `.inUse(AIDevInUse?)`; `prepareLive` → `unsupported` publishes `.mode(.unsupported)`, `notReady` publishes `.mode(.off)`, neither starts a process |
| `setTarget(_:)` | stop, then prepare and start for the new target |
| `aiDevChanged()` | same, after the manual path changes or a poll finds the ai-dev in use unusable while live, starting or restarting |
| `retryNow()` | after a wake, or a poll that returns a valid report while `off` or `notRetried(projectGone)`: restart now if not live, including `notRetried` |
| `stop()` | stop the process, no restart (quit) |
| timing (init) | stall 45 s, backoff of `Backoff`, kill grace 2 s; tests inject short values |

Generation rule: each started process has a generation; anything from an older one is dropped.

### ChildProcessRegistry

Lock-protected set of every running child process identifier (live processes and `ProcessRunner` children);
`register`, `unregister`, and a synchronous `terminateAll()` (research W10). `ProcessRunner`, `StreamingProcess`
and `LiveUpdater` take the registry as an init parameter, defaulting to `ChildProcessRegistry.shared`; tests
pass their own instance so parallel tests never end each other's processes.

## App target

- `ObservationSettings` gains `manualAIDevPath` (`aidev.manualPath`).
- `StatusRefresher` gains the live stream (through the `LiveUpdating` protocol), `mode`, `inUse`, and the
  rules of research W6: no polls while live, one read at once when leaving live, `retryNow()` after a
  poll that returns a valid report (`.queried(_, .report(_))`) while `off` or `notRetried(projectGone)`, never
  while `notRetried(rejected)`; `aiDevChanged()` after a poll that finds the ai-dev unusable (not found,
  manual path unusable, version unreadable or too old) while `live`, `starting` or `restarting`.
- `StatusRefresher.updateAIDevPath(_:)` saves the manual path, gives it to the client (`applyAIDevPath`),
  calls `aiDevChanged()`, then polls once.
- `StatusText` gains the update-mode line, the ai-dev line and the new reason, in English and Spanish.

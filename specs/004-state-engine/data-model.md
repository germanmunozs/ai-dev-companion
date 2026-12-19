# Data Model: State Engine with the Priority Map

Types live in `NEOCore` unless noted. All are `Sendable` and `Equatable`.

## NEOState (extended)

Nine cases, in priority order, plus Desconocida:

| Priority | Case | Spanish name |
|---|---|---|
| 1 | `worried` | Preocupada |
| 2 | `awaitingReview` | Esperando revisión |
| 3 | `suggesting` | Sugerente |
| 4 | `working` | Trabajando |
| 5 | `unwell` | Indispuesta |
| 6 | `satisfied` | Satisfecha |
| 7 | `celebrating` | Celebración |
| 8 | `idle` | Reposo |
| — | `unknown` | Desconocida |

## NextStepReport

Decoded from `workflow next` (research E1) or from a watch `next` object.

- `featureID: String`: equals the requested id.
- `outcome`: one of
  - `.stepRecommended(state: WorkflowState, activity: String)`;
  - `.workflowTerminal(state: WorkflowState)`;
  - `.artifactsInconsistent(state: WorkflowState, missing: [String])`;
  - `.featureUnknown`;
  - `.stateInvalid`.
- `role` and `missing_artifacts` beyond non-emptiness are not used.
- Validation: the outcome and exit code agree (0 for the first two, 1 for the rest); the contract
  table's required keys are present and its absent keys absent. Anything else is nil (unreadable).

## EnvironmentReport

Decoded from `doctor` (research E3) or from a watch `environment` object.

- `ready: Bool`: `overall`.
- `checks: [Check]`, in ai-dev's order. Each `Check` has `id`, `name` and `failed: Bool`.
- Validation: `overall` is `ready` or `not_ready`; every status is `pass` or `fail`; `ready` holds
  exactly when no check fails; for `doctor`, exit 0 ⇔ `ready` and 1 ⇔ `not_ready`.
- `firstCountingFailure: Check?`: the integration rule (research E4).

## ReadResult<Report>

The result of reading one input: `.report(Report)` or `.failed(ReadFailure)`, where `ReadFailure`
is one of `exit2`, `unreadable`, `timedOut` or `launchFailed`. It mirrors spec 001's `QueryResult`.

## FeatureReads (replaces the payload of `ObservationResult.queried`)

- `state: QueryResult`: unchanged from spec 001.
- `next: ReadResult<NextStepReport>?`: nil when not read, because the state read failed.
- `environment: ReadResult<EnvironmentReport>?`: nil when not read.

`ObservationResult.queried(featureID:, FeatureReads)`. Both a poll and the live path produce it.

## AgentRunStatus (engine only)

`.none` · `.running` · `.ended(outcome: AgentRunOutcome, at: ContinuousClock.Instant)`, where
`AgentRunOutcome` is `succeeded`, `failed` (`agent_failed`) or `executionFailed`. The app always passes
`.none` until ANP-24.

## EngineInputs

- `observation: ObservationResult`
- `approvedAt: ContinuousClock.Instant?`: the last recorded approval for this target. ANP-25 will
  set it to the instant NEO receives a `transition_applied` to `approved` from a `workflow approve` it
  launched; there is no separate input.
- `agentRun: AgentRunStatus`
- `now: ContinuousClock.Instant`

## StateDetail

- `.suggesting(activity: String)`
- `.unwell(checkName: String)`

ai-dev text, shown verbatim through `PlainText`.

## NEOStatus (extended)

- `state`, `featureID`, `workflowState`, `reason: UnknownReason?`: as before.
- `detail: StateDetail?`: set for Sugerente and Indispuesta.
- `changesAt: ContinuousClock.Instant?`: when an active moment ends. It is set whenever a moment is
  active, even if a higher state hides it.

## UnknownReason (extended)

The existing reasons apply to the workflow-state read. New reasons:

- `.nextStepUnreadable`: `workflow next`, or the watch `next`, failed (exit 2, unreadable, timed out,
  not started);
- `.environmentUnreadable`: the same for `doctor` or the watch `environment`.

## Moments

| Moment | Starts | Lasts | Shown as |
|---|---|---|---|
| Celebration | `approvedAt` | 10 s | `celebrating` |
| Satisfaction | `agentRun == .ended(.succeeded, at)` | 10 s | `satisfied` |

Active while `now < start + 10 s`; `changesAt` is the earliest active end.

## LiveUpdate (AIDevClient, extended)

Adds `.recordedApproval(target: ObservationTarget)`, yielded just before the observation of the same
event. `target` is the target the watch process was started for (project and feature), because an
update yielded before a target change can arrive after it (code review, 2026-12-19).

## StatusRefresher (app Model, extended)

- `approvedAt: ContinuousClock.Instant?`. It is set on `.recordedApproval` whose target equals the current one (project and feature),
  and cleared when the target changes.
- `momentWake: Task?`. There is one at a time; it is rescheduled on every publish whose `changesAt`
  is not nil.

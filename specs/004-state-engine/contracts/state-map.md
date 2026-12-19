# Contract: The Priority Map

`StateEngine.status(for: EngineInputs) -> NEOStatus` is a pure function. The rules below are applied
in order; the first one that matches decides.

## 1. Desconocida (fail closed)

- Every `ObservationResult` other than `.queried` keeps its spec 001 and spec 002 reason.
- `.queried` with a state that is not a report keeps its spec 001 reason (`featureUnknown`,
  `stateInvalid`, `aiDevFailed`, `unreadableOutput`, `timedOut`).
- `next` is `.failed` → `.nextStepUnreadable`.
- `environment` is `.failed` → `.environmentUnreadable`.

## 2. The map (state is `.stateReported(s)`)

| Priority | State | Applies when | Detail |
|---|---|---|---|
| 1 | `worried` | `agentRun == .ended(.failed or .executionFailed, _)` | — |
| 2 | `awaitingReview` | `s == implemented` | — |
| 3 | `suggesting` | `next == .stepRecommended(state: s, activity: a)` and `s ∈ {draft, specified, planned, tasked}` | `.suggesting(a)` |
| 4 | `working` | `agentRun == .running` | — |
| 5 | `unwell` | `environment.firstCountingFailure == c` | `.unwell(c.name)` |
| 6 | `satisfied` | `agentRun == .ended(.succeeded, t)` and `now < t + 10 s` | — |
| 7 | `celebrating` | `approvedAt == t` and `now < t + 10 s` | — |
| 8 | `idle` | otherwise | — |

- `changesAt` is the earliest of `t + 10 s` over the active moments (rows 6 and 7), whichever state
  wins.
- `featureID` and `workflowState` are filled as in spec 001.
- A `next` that is nil (not read) or not `stepRecommended` never suggests.
- An `environment` that is nil never makes NEO unwell.

## 3. Faces and texts

| State | Face (placeholder, static) | English label | Spanish label | Status text |
|---|---|---|---|---|
| `suggesting` | raised eyebrow + arrow | Suggesting | Sugerente | "Next step: «activity»" / "Siguiente paso: «activity»" |
| `unwell` | drooping eyes + wavy mouth | Unwell | Indispuesta | "Environment check failing: «name»" / "Falla una comprobación del entorno: «name»" |
| `celebrating` | happy closed eyes + wide smile + sparks | Celebrating | Celebración | "Approved by a person" / "Aprobada por una persona" |
| `awaitingReview`, `idle`, `unknown` | unchanged | unchanged | unchanged | unchanged |
| `worried`, `working`, `satisfied` | none yet (ANP-24) | strings added | strings added | not reachable in the app |

- «activity» and «name» are ai-dev text, made single-line plain text.
- The final wording is set in the String Catalog during implementation. It must keep the meaning and
  include the verbatim value.

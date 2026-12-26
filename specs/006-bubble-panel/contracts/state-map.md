# Contract: The Priority Map for a Whole Project

It replaces spec 004's `contracts/state-map.md` §1 and §2. Its §3 (faces and texts) stays, except the texts
listed in [ui-surface.md](ui-surface.md).

`StateEngine.status(for: EngineInputs) -> NEOStatus` is a pure function. The first rule that matches
decides. `C` is the chosen feature, if any.

| # | State | Applies when | Names | Detail |
|---|---|---|---|---|
| 1 | `unknown` | the observation is not `project` | — | its reason: specs 001 and 002, or `projectUnreadable` |
| 2 | `worried` | `agentRun` ended `failed` or `executionFailed` | C | — |
| 3 | `awaitingReview` | at least one feature is `implemented` | see *Naming* | `others` |
| 4 | `unknown` | at least one feature is unreadable, or C is not in the project | see *Naming* | `stateInvalid(id)` or `featureUnknown(id)`; `others` |
| 5 | `suggesting` | C's next step is `step_recommended` for its own state, and that is `draft`, `specified`, `planned` or `tasked` | C | activity |
| 6 | `working` | `agentRun` is `running` | C | — |
| 7 | `unwell` | a doctor check that counts fails (spec 004 FR-006) | — | check name |
| 8 | `satisfied` | `agentRun` ended `succeeded` less than 10 s ago | C | — |
| 9 | `celebrating` | an approval was recorded less than 10 s ago and its feature is still in the project | that feature | — |
| 10 | `idle` | otherwise | C, with its workflow state | — |

**Naming** (rules 3 and 4): C if it is one of the matching features, otherwise the first in ai-dev's order.
A chosen feature missing from the project counts as matching rule 4. `others` is the number of matching
features minus one.

**Moments**: `changesAt` is the earliest end of an active moment (rules 8 and 9), whichever rule decides, as
in spec 004.

**Without a chosen feature**: rule 5 never applies, and `idle` names no feature.

**An empty project** with a chosen feature gives rule 4. Without one it gives rule 7 or 10.

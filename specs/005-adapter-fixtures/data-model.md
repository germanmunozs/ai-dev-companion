# Data Model: The Rest of the ai-dev Adapter and Its Shared Fixtures (macOS)

All types live in `NEOCore`. They are pure value types (`Sendable`, `Equatable`), import only
Foundation, and hold ai-dev text verbatim (FR-007). Every decoder has the same shape:

```text
<Report>.interpret(exitCode: Int32, standardOutput: Data, <request>) -> ReadResult<<Report>>
ReadResult = .report(<Report>) | .failed(ReadFailure)      (spec 004)
```

`ReadFailure` already exists: `.exit2`, `.unreadable`, `.timedOut` and `.launchFailed`. The decoders
return only `.exit2` or `.unreadable`. The gate result adds `.outcomeUnknown` (see below). The
validation rules are research F8, and the member tables are in
[contracts/adapter-consumption.md](contracts/adapter-consumption.md).

## GuideReport (`workflow guide`)

| Field | Type | Notes |
|---|---|---|
| `featureID` | String | Must equal the requested id |
| `outcome` | `.stepRecommended`, `.workflowTerminal`, `.artifactsInconsistent`, `.featureUnknown`, `.stateInvalid` | Exit 0, 0, 1, 1, 1 |
| `state` | `WorkflowState?` | `current_state`; present as in `workflow next` |
| `activity` | String? | For `step_recommended` only |
| `role` | `Role?` | For `step_recommended` only; one of the five |
| `agentID` | String? | `agent`; for `step_recommended`, absent when availability is `configurationInvalid` |
| `availability` | `.available`, `.unavailable`, `.inconsistent`, `.configurationInvalid`, or nil | For `step_recommended` only |
| `source` | `.builtIn`, `.project`, or nil | For `step_recommended` only (011 A2) |
| `missingArtifacts` | [String] | For `artifacts_inconsistent` only, non-empty |
| `templates` | [GuideTemplate] | Always present, possibly empty |
| `statement` | String | Always present |

**GuideTemplate**: `kind` (String, verbatim), `label`, `command`, `humanSlots` ([String]) and
`optionalFlags` ([String], empty when absent). A template is text to show, never a command to run.

**Request**: the feature id.

## SetupReport (`setup show`)

| Field | Type | Notes |
|---|---|---|
| `outcome` | `.notConfigured` (0), `.configured` (0), `.configurationInvalid` (1) | |
| `source` | `.builtIn`, `.project`, or nil | Absent only for `configuration_invalid` |
| `agents` | [SetupAgent] | In ai-dev's order: `id`, `label`, `availability` (`.available` or `.unavailable`), `chosen` |
| `roles` | [RoleAssignment] | `role` (one of the five, once each) and `agentID`; empty for `configuration_invalid` |
| `warnings` | [String] | Verbatim, for example `chosen_agent_unavailable:factory-droid` |
| `reasons` | [SetupReason] | `code` (String) and `value` (String?), in ai-dev's order (research F3) |

`schema_version` must be `ai-dev.setup/v1` and `command` must be `show`. **Request**: none.

## AgentListing (`agents`)

`agents`: [ListedAgent], with `id`, `displayLabel` and `availability` (`.available` or
`.unavailable`), in ai-dev's order. Exit 0 only. **Request**: none.

## RoleSelection (`agent select`)

| Field | Type | Notes |
|---|---|---|
| `suppliedRole` | String | Must equal the request |
| `requestedRole` | `Role?` | Absent only for `role_unsupported` |
| `outcome` | `.roleSelected` (0), `.agentUnavailable`, `.selectionInconsistent`, `.configurationInvalid`, `.roleUnsupported` (1) | |
| `agentID` | String? | `selected_agent_id` for `role_selected`, `mapped_agent_id` for `agent_unavailable` and `selection_inconsistent`, nil otherwise |
| `source` | `.builtIn` or `.project` | Always present (011 A1) |

**Role**: `specification`, `planning`, `implementation`, `review` and `remediation`. **Request**: the
role as supplied.

## AgentRunResult (`agent run`)

`agentID` (String, as supplied; must equal the request), `outcome` (`.agentSucceeded` (0),
`.agentFailed` or `.executionFailed` (1)) and `explanation` (String, non-empty for both failures,
possibly empty for success). **Request**: the agent id.

## GateResult (`workflow approve`, `workflow abandon`)

```text
GateResult = .report(GateReport) | .outcomeUnknown | .failed(ReadFailure)
```

- `.outcomeUnknown`: exit 2. The state must be read again with `workflow state`.
- `.failed(.unreadable)`: any other contract violation.

| Field | Type | Notes |
|---|---|---|
| `featureID`, `approver` | String | Must equal the request |
| `decision` | `.approval` or `.abandonment` | Must match the verb |
| `outcome` | `.transitionApplied` (0); `.transitionInvalid`, `.stateConflict`, `.persistenceFailed`, `.artifactsMissing`, `.targetUnsupported`, `.featureUnknown`, `.stateInvalid` (1) | |
| `fromState` | `WorkflowState?` | Per the contract table |
| `suppliedTarget` | String? | Must equal the request when present |
| `target` | `WorkflowState?` | Per the table |
| `reason` | String? | With `transition_applied`, present exactly when one was supplied |
| `missingArtifacts` | [String] | Non-empty for `artifacts_missing` only |

**`GateRequest`**: the verb (approve or abandon), feature id, target as supplied, approver and optional
reason.

## Fixture case (unchanged format)

`argv`, `exit`, `stdout` and `stderr` files in one directory per case:
- real cases under `fixtures/ai-dev/v0.7.0/<command>/<case>/`;
- synthetic ones under `fixtures/fake-ai-dev/synthetic/<command>/<case>/`.

The command folders are `workflow-guide`, `setup-show`, `agents`, `agent-select`, `agent-run`,
`workflow-approve` and `workflow-abandon`.

## Relationships

None of these types feeds the state engine or the Model in this spec (FR-009). ANP-22 will use
`GuideReport`, `SetupReport`, `AgentListing` and `RoleSelection`. ANP-24 and ANP-25 will use
`AgentRunResult` and `GateResult`. A `GateReport` with `transitionApplied` and decision `approval` is
the input spec 004's rule 3.4 names for Celebración from an approval launched from NEO.

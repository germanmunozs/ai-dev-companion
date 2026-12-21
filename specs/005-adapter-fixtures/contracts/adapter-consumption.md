# Contract: How NEO Reads the Remaining ai-dev Reports

This is NEO's side of ai-dev's contracts at v0.7.0. ai-dev's own contracts are the source: this file
records what NEO requires and rejects, and why (research F2–F8). In each table, **R** means
required, **—** means must be absent, and **opt** means optional. Unknown members are ignored
everywhere.

## Common rules (research F8)

1. **Exit 2**, empty output, or output that is not exactly one JSON object gives a failure.
   - `workflow approve` and `abandon` give `.outcomeUnknown` on exit 2.
   - Every other command gives `.exit2`.
2. **The outcome** must be in the table and match the exit code. Anything else is `.unreadable`.
3. **Each member** in the table must be present (R) or absent (—), with its JSON type.
4. **`schema_version`** is checked only where ai-dev defines it, and must match exactly.
5. **Echoes** must equal the request.
6. **Closed sets** (states, roles, availability, source, decision) must hold a known value.

## `ai-dev workflow guide --format json -- <id>`

`schema_version` must be `ai-dev.workflow-guide/v1`. `feature_id` (echo), `templates` and
`statement` are always R.

| Outcome | Exit | `current_state` | `activity`, `role` | `agent` | `agent_availability`, `source` | `missing_artifacts` |
|---|---|---|---|---|---|---|
| `step_recommended` | 0 | R | R | R, but — when availability is `configuration_invalid` | R | — |
| `workflow_terminal` | 0 | R (`approved` or `abandoned`) | — | — | — | — |
| `artifacts_inconsistent` | 1 | R | — | — | — | R, non-empty |
| `feature_unknown`, `state_invalid` | 1 | — | — | — | — | — |

A template needs `kind`, `label`, `command` and `human_slots` (R), and may have `optional_flags`
(opt). `kind` is free text (research F2).

## `ai-dev setup show --format json`

`schema_version` must be `ai-dev.setup/v1`, and `command` must be `show`. `agents`, `roles`,
`warnings` and `reasons` are always R arrays.

| Outcome | Exit | `source` | `roles` |
|---|---|---|---|
| `not_configured` | 0 | R, `built_in` | five entries |
| `configured` | 0 | R, `project` | five entries |
| `configuration_invalid` | 1 | — | empty |

- An agent needs `id`, `label`, `availability` and `chosen`.
- A role needs `role` and `agent`. The five entries are the five roles, once each.
- A reason needs `code`, and may have `value` (research F3).

## `ai-dev agents --format json`

There is no `schema_version`. Exit 0 with `agents` (R array) is a report. Each agent needs `id`,
`display_label` and `availability` (`available` or `unavailable`).

## `ai-dev agent select --format json -- <role>`

There is no `schema_version`. `supplied_role` (echo) and `source` are always R.

| Outcome | Exit | `requested_role` | `selected_agent_id` | `mapped_agent_id` |
|---|---|---|---|---|
| `role_selected` | 0 | R | R | — |
| `agent_unavailable`, `selection_inconsistent` | 1 | R | — | R |
| `configuration_invalid` | 1 | R | — | — |
| `role_unsupported` | 1 | — | — | — |

`requested_role`, when present, equals `supplied_role`: ai-dev matches roles exactly.

## `ai-dev agent run --format json <agent> [instruction]`

There is no `schema_version`. `agent_id` (echo) and `outcome` are R.

| Outcome | Exit | `explanation` |
|---|---|---|
| `agent_succeeded` | 0 | R, may be empty |
| `agent_failed`, `execution_failed` | 1 | R, non-empty |

The agent's own output is on standard error and is never decoded.

## `ai-dev workflow approve|abandon --format json --approver A [--reason T] -- <id> <target>`

There is no `schema_version`. `feature_id`, `approver` (both echoes), `outcome` and `decision`
(`approval` for approve, `abandonment` for abandon) are always R.

| Outcome | Exit | `from_state` | `supplied_target` | `target` | `reason` | `missing_artifacts` |
|---|---|---|---|---|---|---|
| `transition_applied` | 0 | R | R (echo) | R | R iff supplied | — |
| `transition_invalid`, `state_conflict`, `persistence_failed` | 1 | R | R (echo) | R | — | — |
| `artifacts_missing` | 1 | R | R (echo) | R | — | R, non-empty |
| `target_unsupported` | 1 | — | R (echo) | — | — | — |
| `feature_unknown`, `state_invalid` | 1 | — | — | — | — | — |

Exit 2 gives `.outcomeUnknown`, whatever standard output holds (research F7).

`target_unsupported` and `artifacts_missing` are reachable only by `approve` (ai-dev 006 contract). The
same reports under `abandon` are `.unreadable`. `target`, when present, equals `supplied_target`: ai-dev
matches targets exactly.

Only a report says whether the decision was applied. After `.outcomeUnknown` **and** after `.failed`, NEO
reads the state again and claims neither "applied" nor "not applied". A wrong target for either verb is a
usage failure (exit 2), which is `.outcomeUnknown` like every exit 2.

## What NEO never does with these reports in spec 005

- It never runs the commands: no argument builder, and gate G5 is unchanged (research F9).
- It never feeds the state engine, the Model or a view (spec FR-009).
- It never executes, links or formats a template, an explanation, a reason or any other text.

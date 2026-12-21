# Research: The Rest of the ai-dev Adapter and Its Shared Fixtures (macOS)

Contracts were read in `~/Developer/ai-dev` at tag `v0.7.0`. Every shape below was also checked against
the real ai-dev v0.7.0 installed at `~/.local/bin/ai-dev`, run on 2026-12-20 in a throw-away project
built by `scripts/capture-fixtures.sh --keep-project` in the session scratchpad. No coding agent was
started.

## F1 — Versions and availability of the commands

- **Decision**: capture from v0.7.0 only, as spec 004 did. The minimum stays v0.4.0.
- **Rationale**: ai-dev's v0.4.0 README lists `ai-dev agents`, `agent select`, `workflow guide` and
  `setup show` as implemented (features 002, 003, 007 and 011), so every command of this spec exists
  in each version NEO accepts. v0.8.0 adds `--shell posix|powershell` to `workflow guide` and leaves
  its JSON unchanged; the usage line on standard error gains the option. The only other change
  between the two tags, in the contracts used here, is the text of one standard-error warning of
  `workflow approve`/`abandon` (Windows support). NEO decodes neither (`git diff v0.7.0 v0.8.0`).
- **Alternatives considered**: also capturing v0.4.0 or v0.8.0. Rejected for this spec: it doubles the
  fixtures and finds no difference in any shape NEO reads.

## F2 — `workflow guide`: what v0.7.0 really prints

- **Decision**: decode against the 007 contract **plus** 011 Amendment A2
  (`specs/011-agent-setup/contracts/selection-and-guide.md`), which the real output follows:
  - `source` (`built_in` or `project`) is present for `step_recommended` only.
  - `agent_availability` is one of `available`, `unavailable`, `inconsistent` or
    `configuration_invalid`. With `configuration_invalid` there is no `agent` member.
  - Template `kind` values seen are `select`, `run`, `transition`, `approve` and `state` (the last
    one for `workflow_terminal`). `run` appears only when the agent is available.
- **Rationale**: the 007 contract alone does not mention `source` or `configuration_invalid`. The
  amendment does, and the real output matches it (cases `tasked` with an unavailable agent and with an
  invalid configuration).
- **Template kind is kept as text, not as a closed set.** A template is shown, never run (spec edge
  cases). Kinds may grow, and naming `approve` in a Swift literal would also break gate G5's
  state-changing grep for no benefit.
- **Alternatives considered**: a closed enum of kinds. Rejected for the two reasons above.

## F3 — `setup show`: the reasons are objects

- **Decision**: decode each reason as `{"code": String, "value": String?}`, and each warning as a
  string.
- **Rationale**: the real `configuration_invalid` output is
  `"reasons":[{"code":"unknown_agent","value":"nope"},{"code":"missing_role","value":"specification"},…]`.
  The contract's text form is `reason <code>[ <value>]`, but its JSON example only shows an empty
  `[]`. The object shape is in ai-dev's source (`internal/report/setup.go`, `Code` and `Value` with
  `omitempty`), not in the contract.
- **Gap to report**: this is a documentation gap in ai-dev, not a conflict with Jira. The fixture
  is the evidence, and the gap is listed in the plan for the owner, who also owns ai-dev.
- **Other facts**: `agents` uses `label` here but `display_label` in `ai-dev agents`. Roles appear in
  role order. `not_configured` reports the built-in roles with `source: built_in`.
- **Alternatives considered**: reasons as strings. Rejected, because the real output would decode as
  unreadable.

## F4 — `agents`

- **Decision**: decode `{"agents":[{"id","display_label","availability"}]}`, with availability
  `available` or `unavailable`. Exit 0 is a report and exit 2 is a failure. There is no
  `schema_version`. The list is data in ai-dev's order.
- **Rationale**: v0.7.0 lists eight agents (013 catalog). Four are unavailable on the development Mac
  (`factory-droid`, `kiro-cli`, `mistral-vibe`, `qwen-code`).
- **Alternatives considered**: checking that the list includes `claude-code` and `codex-cli`.
  Rejected: the contract says both always appear, but nothing NEO does depends on it.

## F5 — `agent select`

- **Decision**: decode `supplied_role`, `requested_role`, `selected_agent_id`, `mapped_agent_id`,
  `outcome` and `source`, by outcome:

  | Outcome | Exit | Present | Absent |
  |---|---|---|---|
  | `role_selected` | 0 | `requested_role`, `selected_agent_id` | `mapped_agent_id` |
  | `agent_unavailable`, `selection_inconsistent` | 1 | `requested_role`, `mapped_agent_id` | `selected_agent_id` |
  | `configuration_invalid` | 1 | `requested_role` | both agent ids |
  | `role_unsupported` | 1 | — | `requested_role`, both agent ids |

  `supplied_role` is always present and must equal the requested role. `source` comes from 011
  Amendment A1 and is present in every v0.7.0 report. It is required.
- **Rationale**: the 003 contract's JSON section and 011 A1. The real outputs are `role_selected`,
  `agent_unavailable` (implementation assigned to `factory-droid`), `role_unsupported`
  (`Implementation`), `configuration_invalid`, and a usage failure (`" "`, exit 2).
  `selection_inconsistent` is unreachable in a normal build, so it is synthetic.

## F6 — `agent run` without starting an agent

- **Decision**: capture three real `execution_failed` cases, each of which fails before any process
  starts:
  - `unsupported agent: no-such-agent`;
  - `agent unavailable: <id> not found on PATH`, for an agent that `ai-dev agents` reports as
    unavailable;
  - `instruction required`, for `claude-code` with no instruction and standard input from
    `/dev/null`.

  Add a usage failure (no agent id, exit 2). `agent_succeeded` and `agent_failed` are synthetic.
- **Safety rule for the script**: it never passes an instruction to an available agent. The
  unavailable agent is picked from the `agents` output at capture time; if there is none, the script
  stops instead of trying another agent.
- **Rationale**: the contract's precedence makes these failures happen before launch, and the probes
  confirmed it. The agent id is echoed exactly as supplied.

## F7 — `workflow approve` and `workflow abandon`

- **Decision**: decode `feature_id`, `outcome`, `decision`, `approver`, `from_state`,
  `supplied_target`, `target`, `reason` and `missing_artifacts`, following the contract's table.
  - Echo checks: `feature_id`, `approver` and `supplied_target` must equal the request.
  - `decision` must be `approval` for approve and `abandonment` for abandon.
  - `reason` must be present exactly when one was supplied with `transition_applied`.
  - **Exit 2 is always "outcome unknown".** Contract: after `transition_applied`, exit 2 means the
    decision was committed. NEO does not try to read stdout then.
- **Rationale**: real outputs were captured for `transition_applied` (approval, and abandonment with
  its reason), `transition_invalid`, `target_unsupported`, `feature_unknown`, `state_invalid`,
  `artifacts_missing` and a usage failure (no `--approver`).
  - `state_conflict` needs a competing lock holder, and `persistence_failed` a failing filesystem.
    Both are synthetic.
  - The feature id after `--` is accepted by both commands. Standard Go flag parsing stops at `--`;
    the probe confirmed it.
- **Targets** (006 contract, table C-13):
  - `abandon` with a target other than exactly `abandoned` is a usage failure (exit 2).
  - `approve` with the target `abandoned` is a usage failure too.
  - `target_unsupported` is therefore reachable only by `approve`. Under `abandon` it is
    unreadable.
- **Alternatives considered**: treating exit 2 with a decodable `transition_applied` object as
  applied. Rejected: the contract does not promise the object is complete, and human authority needs
  the conservative reading.

## F8 — Common validation

- **Decision**: one rule set for every decoder, the same one `WorkflowStateReport` and
  `NextStepReport` use:
  1. Exit 2, empty output, or output that is not exactly one JSON object is a failure.
  2. The outcome must be in the contract's table and match the exit code.
  3. The outcome's required members must be present with the right JSON type. Its forbidden members
     must be absent.
  4. `schema_version` must match exactly where the contract defines one (`ai-dev.workflow-guide/v1`,
     `ai-dev.setup/v1`). Where it does not, any `schema_version` member is unknown and ignored.
  5. Echoes must equal the request.
  6. Closed value sets (states, availability, decision, source, roles) must hold a known value.
  7. Unknown members are ignored (constitution II).
- **Rationale**: spec FR-005 and FR-006, constitution II, and consistency with specs 001 and 004.

## F9 — Argument lists and gate G5

- **Decision**: in this spec, `AIDevClient` gets **no** argument-list builder for these commands, and
  gate G5 is unchanged.
  - Each case's `argv` file, captured with the contract's form and the feature id or role after
    `--`, is the argument list.
  - A test checks that every new real case puts project text after `--` where the command accepts
    it.
- **Rationale**: NEO runs none of these commands in this spec (FR-009). A builder would be dead code
  (constitution VI). G5's grep `"(approve|abandon|agent)"` on app and package sources is the
  guardrail for CLAUDE.md §3 rule 3: a builder for `agent run`, or even for `agent select`, would
  match it. ANP-22 (for `agent select` and `guide`) and ANP-24/25 (for actions) add their builders
  together with the confirmation design and a reviewed change to G5.
- **Spec impact**: FR-008's "argument lists exist only for tests" is met by the fixtures' `argv`
  files. No spec change is needed.
- **Alternatives considered**: builders now, with G5 relaxed to allow them. Rejected: it weakens a
  safety gate before any consumer exists.

## F10 — Capture script and normalization

- **Decision**: extend `scripts/capture-fixtures.sh`:
  - New sections for `workflow-guide/`, `setup-show/`, `agents/`, `agent-select/`, `agent-run/`,
    `workflow-approve/` and `workflow-abandon/`.
  - The cases that change state (the approve and abandon outcomes, and `setup apply` before the
    configured cases) run on dedicated features and in copies of the project, so the earlier cases
    stay valid.
  - Configuration cases use `setup apply` (written by ai-dev itself). Only the
    `configuration_invalid` case writes `.ai-dev/agents.json` by hand, in a copy of the throw-away
    project; NEO never does.
  - The README's command line is written with the executable's path relative to `$HOME` (`~/…`).
    This was done by hand in spec 004.
  - A final check fails the capture if `$HOME`, the user name or the project's temporary path
    appears in any captured file.
- **Rationale**: FR-003 and SC-003, SC-004. The temporary path never appears in the outputs probed
  here, and the check makes sure of it.
  - The one exception is `watch/`. Its events carry the throw-away project's path in `project`: a
    random temporary directory with no personal data, which tests never compare (spec 002).
  - The check skips `watch/` for that path only. It found this during implementation (T002).

## F11 — Where the code goes

- **Decision**: new pure decoders in `NEOCore`, one file per command group:
  - `GuideReport.swift`;
  - `SetupReport.swift` (setup show, agents, agent select);
  - `ActionReports.swift` (agent run, approve and abandon).

  They take `(exitCode, standardOutput, request)` and return `ReadResult`-style enums. Shared JSON
  helpers move to `AIDevReports.swift` only if two decoders need them. No `AIDevClient`, Model,
  ViewModel or view changes; `fixtures/fake-ai-dev/ai-dev` gains the new forms.
- **Rationale**: ADR-007 keeps decoding in the pure core. Specs 001 and 004 already decode there.
- **Alternatives considered**: a new `AIDevContracts` module. Rejected as an extra layer with no
  benefit (constitution VI).

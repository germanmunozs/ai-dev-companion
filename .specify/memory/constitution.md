<!--
Sync Impact Report
- Version change: (unfilled template) -> 1.0.0
- Modified principles: none (first version; every template placeholder replaced)
- Added principles:
  - I. Specification First
  - II. ai-dev Owns Workflow State
  - III. Human Authority
  - IV. Security and Privacy by Design
  - V. Native, Quiet and Accessible
  - VI. Simplicity and YAGNI
  - VII. Testable by Design
  - VIII. AI-Assisted Engineering
- Added sections: Platform and Integration Constraints; Development Workflow and Quality Gates;
  Governance
- Removed sections: none
- Templates: plan, spec and tasks templates read this file at run time; no template change needed.
- Follow-up TODOs: none. Ratified by the owner on 2026-12-04 ("Sí, ratifico"), a declared,
  unauthenticated assertion.
-->
# ai-dev Companion (NEO) Constitution

## Core Principles

### I. Specification First

Every behavior change MUST go through Specification -> Plan -> Tasks -> Implementation with Spec Kit,
in `specs/<NNN>-<slug>/`. Scope comes from the Jira project ANP; a specification MUST name the ANP
keys it covers and turn their acceptance criteria into testable requirements. The owner MUST approve
the specification before planning, the plan before tasks, and the tasks before implementation.
When a requirement is ambiguous in a way that could change the solution, work MUST stop until the
owner decides; the decision is recorded in the specification's Clarifications. When a Jira ticket
contradicts an ai-dev contract, work MUST stop and the conflict MUST be reported, not resolved
silently. Documentation-only and CI-only changes MAY skip the specification.

Rationale: NEO shows decisions that matter (reviews, approvals, failures); building it from an agreed,
traceable specification keeps it aligned with what the owner asked for and with ai-dev itself.

### II. ai-dev Owns Workflow State

NEO is a client of the ai-dev CLI and MUST NOT become a second source of truth.

- Every query or action MUST go through `ai-dev … --format json`, and live changes through
  `ai-dev watch`. NEO MUST NOT read, parse, watch or write `specs/*/workflow-state.json`,
  `.ai-dev/*` or any other ai-dev file.
- Field names, outcomes, exit codes and event types MUST come from ai-dev's published contracts
  (its `docs/` and `specs/*/contracts/`), never from guesswork.
- NEO MUST fail closed: a missing or too-old ai-dev, an unrecognized schema version, undecodable
  output, an internal failure (exit code 2) or a timeout MUST show the Unknown state with its
  reason, never an assumed success. Within a recognized schema version, unknown members and event
  types MUST be ignored, as ai-dev's compatibility rules allow.
- The minimum supported ai-dev version MUST be stated in `CLAUDE.md` and checked at run time.

Rationale: ai-dev guarantees its own invariants; a client that reinterprets its files breaks when they
change and can show a state ai-dev never reported.

### III. Human Authority

The owner and the person using NEO keep final authority.

- An action that changes state (`ai-dev agent run`, `workflow approve`, `workflow abandon`, and any
  future one) MUST happen only after a confirmation dialog that shows the exact command and is
  accepted with an explicit Confirm. Approve and Abandon MUST be offered only inside NEO's panel,
  never from notifications, global shortcuts, menus or automation.
- An agent finishing MUST NOT be presented as an approval. Only a recorded human approval
  (`human_gate.decision` of `approval`, or `transition_applied` from an approval launched from NEO)
  MAY trigger the Celebrating state.
- NEO MUST NOT record, fabricate or imply a human approval on anyone's behalf.
- The owner decides architecture, exceptions to this constitution, security-sensitive changes,
  releases and merges. AI agents MAY analyze, recommend and implement within the delegated scope,
  and MUST surface material assumptions, risks and irreversible actions for the owner's decision.

Rationale: ai-dev's Human Gates exist so that approvals are deliberate; a convenient shortcut in NEO
would quietly undo that guarantee.

### IV. Security and Privacy by Design

- ai-dev MUST be executed by absolute path with an exact argument list, never through a shell or
  a command line built from strings. Text from a project MUST travel only as separate arguments.
- Text from a project or from ai-dev is untrusted: it MUST be displayed as plain text, with no
  formatting, links or control characters interpreted.
- NEO MUST ask only for the permissions it needs; it MUST NOT request microphone, screen recording,
  Accessibility or Automation access. It MUST NOT use the network, except for an update check the
  user has approved.
- NEO's own data (registered projects, approver id, preferences) MUST live in the app's storage,
  never in ai-dev or project files.
- Only public, documented platform interfaces MAY be used.
- Secrets, signing identities, provisioning profiles and notarization credentials MUST never be
  committed. Logs MUST NOT contain secrets or project contents beyond what diagnosis requires.

Rationale: NEO runs next to the user's code and launches the tools that change it; it must not widen
what an attacker or a malformed project can do.

### V. Native, Quiet and Accessible

- Each platform MUST use its native stack: Swift with AppKit and SwiftUI on macOS (macOS 14 or
  later, Apple Silicon and Intel); Python with GTK4 on Linux.
- NEO MUST stay out of the way: no focus stealing, no Dock icon, clicks outside its shape pass
  through, and animation runs only on a state change or an interaction. Idle use MUST stay below 1 %
  CPU and 150 MB of memory, measured on reference hardware before a release claims it.
- Every state MUST be distinguishable without color and MUST have a text equivalent for screen
  readers. Everything in the panel MUST be operable by keyboard. NEO MUST honor the system's reduce
  motion setting.
- User-facing strings MUST be localizable, in English and Spanish. Messages from ai-dev MUST be shown
  verbatim, without translation.

Rationale: a companion that is always on screen is only welcome if it is cheap, calm and usable by
everyone.

### VI. Simplicity and YAGNI

Solutions MUST use the simplest design that meets the current specification. A new third-party
dependency, an extra abstraction layer or new infrastructure MUST be justified in the plan with its
benefit, cost and the simpler alternative considered, and MUST be approved by the owner. Platform
frameworks and the toolchain's own tools (for example `swift format`) are preferred over additions.

Rationale: a small, native client is easier to secure, measure and keep in step with ai-dev.

### VII. Testable by Design

- Every functional requirement MUST have an automated test, or, when only real hardware can show it
  (notch geometry, Spaces, full-screen apps, displays), a documented manual check with recorded
  evidence.
- The state engine MUST be a pure function tested against shared fixtures.
- Real ai-dev outputs MUST be kept as fixtures in `fixtures/` and shared by the Swift and Python
  implementations, so they cannot diverge. Integration tests MUST use a fake ai-dev executable; unit
  tests MUST NOT start the real one.
- `tasks.md` MUST place tests before the implementation they cover.

Rationale: NEO's value is showing the right state; the only proof is tests that pin each ai-dev
answer to the state NEO shows.

### VIII. AI-Assisted Engineering

AI coding agents MUST work from the same version-controlled specifications, plans and tasks as
humans, and their output MUST meet the same review, testing, security and documentation standards.
Claude Code is the default implementer. Before a pull request, an independent review MUST be run
and its findings and their resolution recorded with the change. AI involvement does not reduce
accountability.

Rationale: agents write most of this code; consistent artifacts and an independent review keep that
work verifiable.

## Platform and Integration Constraints

- Source of truth for scope: Jira project ANP. Source of truth for ai-dev behavior: the ai-dev
  repository's documentation and contracts. A Jira status change is not authorization to write
  code, change a specification, commit or release.
- The repository is a monorepo: `macos/`, `linux/` (when started), shared `fixtures/`, `specs/` and
  `docs/`. A directory is created only when a feature needs it.
- Distribution is outside the Mac App Store, signed with Developer ID and notarized. Any change to
  sandboxing, entitlements or distribution channel requires a specification.
- Code, identifiers, comments, commit messages and specifications MUST be in English. Public
  documentation (`README`, `CHANGELOG`, `CONTRIBUTING`, `SECURITY`, `docs/`) MUST be in English with
  a Spanish `.es.md` translation, changed together.

## Development Workflow and Quality Gates

- Every plan MUST pass a constitution check against the principles above, and MUST declare its
  quality gates (format/lint, build, unit tests, integration tests, manual hardware checks), how each
  is run or evidenced, and its pass condition, or why a gate does not apply.
- For the macOS app the baseline gates are `swift format lint --strict`, the package build and tests,
  and the Xcode build and tests, as listed in `CLAUDE.md`.
- A task is done only with evidence; work is complete only when every declared gate passes or each
  failure has an exception approved by the owner.
- Deviations found during implementation MUST be written back into the governing specification,
  plan or tasks before the work is considered complete.
- Branches are `feature/<NNN>-<slug>` or `bugfix/<NNN>-<slug>`; commits follow Conventional Commits
  and reference the ANP keys and task ids. Agents MUST NOT commit, push, merge or rebase unless the
  owner asks.
- Human approvals MUST name the approver and the decision and be recorded in a version-controlled
  artifact (a specification's Clarifications, a plan, a pull request) or in Jira. They are recorded
  as declared, unauthenticated assertions; an agent's own statement is never an approval.

## Governance

This constitution is the repository's highest engineering policy. Specifications, plans, tasks,
reviews and code MUST comply with it; where another artifact (including `CLAUDE.md`) conflicts with
it, the constitution governs unless the owner has approved a documented exception.

Amendments MUST be proposed as version-controlled changes that state the motivation, the affected
principles or sections and the impact on existing specifications, and MUST be approved by the owner.
Versions follow semantic versioning: MAJOR for removing or redefining a principle, MINOR for a new
principle or materially expanded obligation, PATCH for clarifications that change no obligation.
Ratified records the first adoption date; Last Amended changes whenever governance content changes.

Every specification and plan review MUST include a constitution check. An approved exception MUST
name the principle, scope, rationale, risks, the approving owner and when it expires or is reviewed,
and MUST be kept with the affected artifact. `CLAUDE.md` is the runtime guidance for agents and MUST
stay consistent with this constitution.

**Version**: 1.0.0 | **Ratified**: 2026-12-04 | **Last Amended**: 2026-12-04

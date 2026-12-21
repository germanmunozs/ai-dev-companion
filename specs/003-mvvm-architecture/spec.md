# Feature Specification: MVVM Architecture of the macOS App

**Feature Branch**: `feature/003-mvvm-architecture`

**Feature ID**: `003`

**Jira**: epic ANP-38 and all its stories: ANP-39 (define the architecture), ANP-40 (`NEOViewModel`),
ANP-41 (`MenuViewModel`), ANP-42 (dialogs and user actions as intents), ANP-43 (separate orchestration
from presentation state; `AppDelegate` as composition root) and ANP-44 (CI gate for the dependency rule).
Only macOS is in scope.

**Governing decision**: [ADR-007](../../docs/architecture/adr-007-mvvm-app-architecture.md), accepted
by the owner on 2026-12-08.

**Created**: 2026-12-08

**Status**: Approved for planning on 2026-12-08

**Input**: The owner asked for an explicit MVVM architecture in the app layer on 2026-12-07 (epic ANP-38),
approved ADR-007 on 2026-12-08 ("Sí, apruébalo") and asked to start ANP-39 on 2026-12-08 ("si, empieza y
deja todo registrado en jira"). These are declared, unauthenticated assertions.

## Clarifications

### Session 2026-12-08

- **Scope.** This spec covers the whole epic ANP-38 in one branch and one pull request, as the epic's plan
  says ("una spec, una rama, un PR"). It is a refactor of the app layer (`macos/NEO/` and its tests, plus
  `scripts/ci-gates.sh`, CI and `CLAUDE.md`). Out of scope: the architecture of `NEOCore` and
  `AIDevClient`, new features (panel, notifications, actions, the nine-state map), third-party libraries,
  and Linux.
- **ViewModel import rule.** ANP-44 asks the gate to reject a ViewModel that imports AppKit; ADR-007, which
  the owner approved later, also forbids SwiftUI in ViewModels. The stricter ADR rule applies (FR-019); it
  includes ANP-44's rule, so there is no conflict.
- **Where the confirmation of state-changing actions goes** (ANP-42) is already decided by ADR-007
  (*State-changing actions*): in the ViewModel, never in the view. This spec adds no such action.
- **Approval.** The owner approved this specification as written on 2026-12-08 ("Sí, apruebo"), answering
  whether to approve spec 003 and go on to `/speckit-plan`. This is a declared, unauthenticated assertion.

## User Scenarios & Testing *(mandatory)*

This feature has two audiences. **People using NEO** must notice nothing: every text, menu item, dialog,
VoiceOver answer, timing and resource use stays as in v0.1.0. **The maintainer** gets one clear place for
each kind of code, rules testable without the window system, and a CI gate that keeps it that way.

### User Story 1 - NEO looks and behaves exactly as before (Priority: P1)

A person using NEO v0.1.0 installs the build from this feature. NEO appears in the same place with the same
faces, the menu has the same items in the same order with the same texts, the dialogs behave the same, and
VoiceOver reads the same label and value. Live updates, the 30-second check and retries happen at the same
times.

**Why this priority**: A refactor that changes what the user sees has failed, whatever its structure.
Every other story is only acceptable if this one holds.

**Independent Test**: Run every existing automated test of spec 001 and spec 002 and the manual checks of
the menu, dialogs, accessibility and texts on the new build, and compare with v0.1.0.

**Acceptance Scenarios**:

1. **Given** each status NEO can show (*Waiting for your review*, *Idle*, every *Unknown* reason) and each
   update mode, **When** NEO displays it, **Then** the face, the VoiceOver label and value, and the menu are
   identical to v0.1.0.
2. **Given** a manual ai-dev path is set, or ai-dev is missing, too old or without live updates, **When**
   the menu opens, **Then** "Use Automatic Search" and "Install or Update ai-dev…" appear exactly when they
   did in v0.1.0, in the same position.
3. **Given** the user chooses a project, a feature or an ai-dev path, **When** they confirm or cancel the
   dialog, **Then** the result, the focus and the return to the previous app are as in v0.1.0.
4. **Given** NEO idles for the measurement period, **When** idle use is measured with the project's script,
   **Then** it stays under the ANP-10 goal.

---

### User Story 2 - One source of what NEO shows (Priority: P1)

The maintainer opens the code to change how a status is presented. Everything NEO shows (face, placement,
accessibility label and value, update mode, ai-dev in use) comes from one presentation model, which the
views observe. There is no second copy of the status and no callback pushing it to the views.

**Why this priority**: Duplicated state is the root problem found in the review (ADR-007, finding 1). The
menu and intent stories build on this model.

**Independent Test**: Unit tests feed the presentation model each status, each *Unknown* reason and each
update mode from a fake observation service, and check every exposed value, without starting the window
system.

**Acceptance Scenarios**:

1. **Given** the observation service publishes a new snapshot, **When** the presentation model receives it,
   **Then** the face state, accessibility label and value, mode and ai-dev in use change together, and the
   face animates only if the state changed.
2. **Given** the screens change, **When** the new placement is computed, **Then** the presentation model
   exposes it and the window follows it.

---

### User Story 3 - Menu rules as data (Priority: P2)

The maintainer wants to change a menu rule (for example, when the install item appears). The rule lives in a
menu presentation model that turns the current state into a list of items, each with a title, whether it is
enabled, and a typed action. The menu view only draws that list.

**Why this priority**: The menu holds the most presentation logic in a view today (ADR-007, finding 3).

**Independent Test**: Unit tests produce the item list for each relevant state and check titles, order,
enabled flags and actions without building a native menu; a thin rendering test checks the native menu
matches the list.

**Acceptance Scenarios**:

1. **Given** any status, project, mode, ai-dev in use and manual-path setting, **When** the item list is
   produced, **Then** it has the same titles, order and enabled flags as the v0.1.0 menu, including the
   60-character cut of the project line.
2. **Given** any state, **When** the item list is produced, **Then** no item approves or abandons a feature.

---

### User Story 4 - User actions go through one place (Priority: P2)

Every user action (refresh now, choose project, choose feature, set the ai-dev path, use automatic search,
open the install page, quit) is an intent of a presentation model, which delegates it to the right service or
platform effect. Dialogs only show themselves and return what the user chose, or nothing if cancelled.

**Why this priority**: Views that call services (ADR-007, finding 4) are where the future confirmed actions
(epic ANP-5) would go wrong; one place for actions is where the confirmation rule will live.

**Independent Test**: Unit tests call each intent with a fake observation service, fake preferences and fake
platform effects, and check the call each one makes.

**Acceptance Scenarios**:

1. **Given** the user picks a project in the dialog, **When** the choice comes back, **Then** the intent
   stores it through the preferences and asks the observation service to watch the new target.
2. **Given** the user cancels a dialog, **When** nothing comes back, **Then** no preference or target changes.
3. **Given** the user chooses "Install or Update ai-dev…", **When** the intent runs, **Then** the platform
   effect opens the same fixed installation page as v0.1.0.

---

### User Story 5 - Each layer has a single role (Priority: P2)

The observation service keeps its behavior (30-second checks, live updates, retries, single flight) but holds
no presentation state; it publishes a snapshot (status, update mode, ai-dev in use, target). Preferences sit
behind an interface that tests can replace. Platform events (the Mac woke up, the screens changed) reach the
model through small adapters. The app's entry point only creates and connects objects.

**Why this priority**: It completes the separation and removes the remaining window-system code from the
model (ADR-007, findings 2, 5 and 6).

**Independent Test**: The existing observation-service tests (retries, restart with an unusable ai-dev,
discarded polls) keep passing against the snapshot; the entry point contains no menu actions or logic.

**Acceptance Scenarios**:

1. **Given** the Mac wakes up, **When** the wake adapter reports it, **Then** the observation service reacts
   exactly as in v0.1.0.
2. **Given** a test, **When** it builds the observation service, **Then** it can give it fake preferences
   without touching the user's real preferences.

---

### User Story 6 - CI keeps the architecture from decaying (Priority: P3)

A contributor adds a view that imports the ai-dev client, or a presentation model that imports the window
system. The pull request's CI fails and names the file and the broken rule.

**Why this priority**: The structure only lasts if a machine checks it; it is last because it guards the
work of the other stories.

**Independent Test**: Run the gate on the clean tree (passes), then on a tree with one deliberate violation per
rule (fails, naming the file and rule), then remove the violations.

**Acceptance Scenarios**:

1. **Given** a deliberate violation of any rule in FR-019, **When** the gates run, **Then** the new gate
   fails with a message naming the file and the rule.
2. **Given** the composition root imports everything, **When** the gates run, **Then** the gate passes,
   because it is the declared exception.

### Edge Cases

- A snapshot arrives while a dialog is open. The face and the VoiceOver value update at once, because the
  main queue keeps running during a modal dialog, and the dialog's result is still applied. This is
  confirmed against v0.1.0 in manual check M8. If v0.1.0 behaves differently, its behavior is the one
  kept.
- Two snapshots arrive in quick succession: the final state wins. NEO has no animation today (research
  M11); the face is drawn from the current state only, so a snapshot whose state did not change does not
  change the face.
- The *Unknown* reason contains project or ai-dev text with newlines, control characters or markup: it is
  shown as plain single-line text, exactly as in v0.1.0 (CLAUDE.md rule 3.6).
- A manual ai-dev path is set but unusable: the same *Unknown* reason and the same menu items as v0.1.0.
- A Swift file of the app target is outside the four layer folders: G8 fails with rule A0
  (contracts/architecture.md), so no file stays unclassified.
- The deliberate violations used to prove the gate never reach a commit.

## Requirements *(mandatory)*

### Functional Requirements

**No visible change (ANP-38, all stories)**

- **FR-001**: NEO MUST show the same texts, faces, menu items, menu order, dialogs, VoiceOver labels and
  values, and animations as v0.1.0 for every status, *Unknown* reason, update mode and setting.
- **FR-002**: Timing MUST be unchanged: the 30-second check, live-update handling, retry backoff and the
  reaction to waking and to screen changes.
- **FR-003**: Every automated test of the app that exists at the start of this feature MUST keep passing, or
  be replaced by an equivalent test of the new presentation models that checks the same rule; each
  replacement MUST be listed in the tasks with the test it replaces.
- **FR-004**: Idle use MUST be measured again with `scripts/measure-idle.sh` after the change and MUST stay
  under the ANP-10 goal (CPU < 1 %, memory < 150 MB).
- **FR-005**: The manual checks of the menu, dialogs, accessibility and texts from specs 001 and 002 MUST be
  repeated on the new build, with the evidence recorded.

**Presentation model of NEO (ANP-40)**

- **FR-006**: One presentation model MUST expose the face state, the placement, the accessibility label and
  value, the update mode and the ai-dev in use, and be the only source the face, the window bridge and the
  window controller read.
- **FR-007**: The duplicated presentation state MUST be removed: the current face model, the window bridge's
  stored accessibility value, the observation service's state kept for the views, and the status callback.
- **FR-008**: The face MUST animate only when the face state changes (constitution V). v0.1.0 has no
  animation, so the requirement holds by drawing the face from the face state alone and adding no
  animation (research M11).
- **FR-009**: The presentation model MUST have unit tests, without the window system, for each status, each
  *Unknown* reason and each update mode.

**Menu as data (ANP-41)**

- **FR-010**: A menu presentation model MUST produce, from the current state, the ordered list of menu items;
  each item is a value with a title, whether it is enabled, and a typed action from a closed set of intents.
- **FR-011**: These rules MUST move from the menu view to the menu presentation model: when "Install or Update
  ai-dev…" is offered, "Use Automatic Search" only with a manual path, the 60-character cut, and the project,
  ai-dev and mode lines.
- **FR-012**: The menu view MUST only turn the item list into a native menu and send the chosen item's action
  back; it MUST take the item list instead of one parameter per value or action.
- **FR-013**: The menu rules MUST be tested without a native menu; a rendering test MUST check that the native
  menu matches the item list in titles, order and enabled flags.
- **FR-014**: No menu item MAY approve or abandon a feature (CLAUDE.md rule 3.3).

**Intents and dialogs (ANP-42)**

- **FR-015**: Each user action MUST be an intent of a presentation model that delegates to the right service
  or platform effect: refresh now, choose project, choose feature, set the ai-dev path, use automatic search,
  open the install page, quit.
- **FR-016**: The dialogs MUST only show themselves and return the chosen value or nothing; they MUST NOT know
  the observation service or the preferences.
- **FR-017**: Focus handling MUST stay as in spec 001 FR-006: the dialog takes focus and the previous app gets
  it back when the dialog closes.
- **FR-018**: Each intent MUST have a unit test with a fake observation service, fake preferences and fake
  platform effects.

**Dependency rule and gate (ANP-39, ANP-44)**

- **FR-019**: The app MUST follow View → ViewModel → Model (ADR-007):
  - a view MUST NOT import `AIDevClient`;
  - a presentation model (ViewModel) MUST NOT import AppKit or SwiftUI;
  - `NEOCore` MUST import only Foundation;
  - the observation service and the preferences in the app target MUST NOT import AppKit or SwiftUI;
  - the composition root is the only declared exception.
- **FR-020**: A new CI gate (G8) in `scripts/ci-gates.sh` MUST check FR-019 on every pull request into `dev`
  or `main`, and fail with a message naming the file and the broken rule.
- **FR-021**: G8 MUST be shown to fail with one deliberate violation of each rule before it is trusted, and the
  evidence recorded.
- **FR-022**: `CLAUDE.md` §8 MUST document G8; the gates summary in `scripts/ci-gates.sh` MUST name it.

**Separation of roles (ANP-43)**

- **FR-023**: The observation service MUST keep its behavior (30-second checks, live updates, retries, single
  flight, discarded stale polls) and MUST publish a snapshot (status, update mode, ai-dev in use, target)
  instead of holding state for the views.
- **FR-024**: The preferences MUST sit behind an interface so tests can inject a fake one.
- **FR-025**: Platform events (wake, screen changes) MUST reach the model and presentation models through
  adapters created by the composition root; platform-only effects (open a URL, quit, show a dialog) MUST be
  interfaces that presentation models call and adapters implement.
- **FR-026**: The composition root MUST only create and connect objects: no menu actions, no presentation or
  observation logic.
- **FR-027**: The existing observation-service rules (retries, restart with an unusable ai-dev, discarded
  polls) MUST stay covered by passing tests.

**Architecture record (ANP-39)**

- **FR-028**: ADR-007 MUST be in `docs/architecture/` in English and Spanish, and `CLAUDE.md` §6 and §7 MUST
  state the MVVM rule. The plan and tasks of this spec MUST each be approved by the owner before the next
  step.
- **FR-029**: Every rule of `CLAUDE.md` §3 MUST still hold: no shell, no ai-dev files, plain-text display of
  project text, no network, public APIs only, and gates G1–G7 still passing.

### Key Entities

- **Observation snapshot**: what the observation service publishes: the status (state and reason), the update
  mode, the ai-dev in use and the current target (project and feature).
- **NEO presentation state**: what the face and window show: face state, placement, accessibility label and
  value, update mode, ai-dev in use.
- **Menu item**: a title, an enabled flag and a typed action; the menu is an ordered list of them.
- **Intent**: a closed set of user actions (refresh, choose project, choose feature, set ai-dev path, use
  automatic search, open install page, quit).
- **Platform adapter**: a small object that delivers a system event or performs a platform-only effect behind
  an interface.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Across all statuses, *Unknown* reasons and update modes covered by the tests, 100 % of menu
  texts, menu order and VoiceOver texts match v0.1.0.
- **SC-002**: 100 % of the app's tests that existed at the start pass, or are replaced one-to-one by
  equivalent tests listed in the tasks.
- **SC-003**: Idle use after the change stays under 1 % CPU and 150 MB of memory on the reference MacBook.
- **SC-004**: 100 % of the menu rules and user intents are covered by tests that run without the window
  system.
- **SC-005**: Each presentation value (face state, placement, accessibility label and value, mode, ai-dev in
  use) has exactly one source; no second copy remains.
- **SC-006**: The new gate rejects 100 % of the deliberate violations (one per rule) and accepts the clean
  tree; gates G1–G8 pass on the pull request.
- **SC-007**: The manual checks of the menu, dialogs, accessibility and texts show no visible difference from
  v0.1.0, with recorded evidence.

## Assumptions

- v0.1.0 (tag `v0.1.0`, commit `dcebf10`) is the reference for "no visible change".
- The reference hardware for the idle measurement is the same MacBook Pro M1 Pro used for ANP-10.
- The platform's own observation framework is enough for the presentation models; no third-party library is
  needed (constitution VI, ADR-007).
- The presentation models stay in the app target, not in `NEOKit` (ADR-007, *Alternatives*).
- The gate checks imports and the declared layer of each file; the plan lists every app file's layer.
- The manual checks repeat the relevant M-checks of specs 001 and 002; the plan names them.
- Branch `feature/003-mvvm-architecture` from `dev` at `1b97e7b`; one pull request into `dev` when the spec
  is done.

# Feature Specification: Approve and Abandon from the Panel (macOS)

**Feature Branch**: `feature/008-human-gates`

**Feature ID**: `008`

**Jira**: ANP-25 (approve or abandon features with a confirmation dialog; RF-11) and ANP-26 (configure the approver,
with git's `user.email` as the default; RF-12), both in epic ANP-5 (actions with confirmation) and Sprint 7. Only
macOS is in scope.

**Created**: 2026-12-27

**Status**: Approved for planning on 2026-12-27 ("Sí, apruebo")

**Input**: After specs 006 and 007 were merged and closed, the owner asked to start Sprint 7 ("Empieza el sprint 7",
2026-12-27). This is a declared, unauthenticated assertion.

## Clarifications

### Session 2026-12-27

All the owner's answers below are declared, unauthenticated assertions.

- **Scope of Sprint 7.** The owner chose "Aprobar primero": this spec covers ANP-25 and ANP-26, and spec 009 will cover
  ANP-24 (launching agents). Options rejected: agents first, and one spec for the three tickets.
- **Which steps can be approved.** In ai-dev every forward step is a human decision, not only the last one. The owner
  chose "En cada paso": NEO offers to approve the next state from any state that has one. Only reaching `approved` is
  celebrated. Option rejected: only `implemented` → `approved`.
- **Approver.** The owner chose "Leerlo de git", as ANP-26 asks: NEO runs git only to read `user.email`, without a
  shell. The approver is shown before confirming and can be changed per project. The owner was told that ai-dev writes
  the approver in the feature's record, inside the repository. Option rejected: typing it once, without running git.
- **Priority of the agent states, for spec 009.** Suggesting outranks Working and Satisfied (ANP-21, spec 004), so NEO
  would hide a running agent, against ANP-24. The owner chose "Subir las dos": Working and Satisfied will go ahead of
  Suggesting, and Worried and Awaiting review stay above them. It is recorded here and applied by spec 009, not here.

- **Approval.** The owner approved this specification as written on 2026-12-27 ("Sí, apruebo"), answering whether to
  approve spec 008 and go on to the plan.

### ai-dev's contract (read, not guessed)

From `specs/006-human-gates/contracts/workflow-gate.md` in ai-dev. Compared from v0.4.0 to v0.9.0, only its warnings
change: Windows is supported, and `persistence_failed` can come with a warning that says which step failed.

- `approve` needs an approver and accepts an optional reason. `abandon` needs both, and its target is always
  `abandoned`. An approver or reason that is empty or only spaces is a usage failure.
- The states go one step at a time: `draft` → `specified` → `planned` → `tasked` → `implemented` → `approved`. Any of
  them except `approved` can go to `abandoned`. `approved` and `abandoned` are final.
- ai-dev does not verify who the approver is.
- `transition_applied` is the only outcome that proves the change. Exit code 2 does not prove that nothing happened:
  the decision may have been recorded.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Approve the next step (Priority: P1)

The person responsible for a feature has reviewed its work. From NEO's panel they approve the next step, after reading
exactly what will be recorded, and see the result.

**Why this priority**: it is the reason for ANP-25 and the most common decision.

**Independent Test**: in a test project, approve a feature from the panel and compare its state in a terminal.

**Acceptance Scenarios**:

1. **Given** the panel shows a feature in `specified`, **When** the user chooses Approve, **Then** a dialog shows the
   project, the feature, `specified` → `planned`, the approver, an optional reason and the exact command, and nothing has
   been run.
2. **Given** that dialog, **When** the user presses Confirm, **Then** NEO runs that command once and shows ai-dev's
   result, and the panel shows the new state.
3. **Given** that dialog, **When** the user cancels or closes it, **Then** no command is run.
4. **Given** a feature in `implemented`, **When** the user approves it and ai-dev answers `transition_applied`, **Then**
   NEO celebrates once. **Given** any earlier step, **Then** it does not celebrate.
5. **Given** the artifacts of the next state are missing, **When** the user confirms, **Then** NEO shows
   `artifacts_missing` with the list ai-dev gives, and the state does not change.

---

### User Story 2 - Abandon a feature (Priority: P1)

The person responsible decides that a feature will not go on, and leaves the reason written down.

**Why this priority**: ANP-25 asks for it, and it cannot be undone, so it needs more care than approving.

**Independent Test**: in a test project, try to abandon without a reason, and then with one.

**Acceptance Scenarios**:

1. **Given** a feature that is not final, **When** the user chooses Abandon, **Then** the dialog shows the current state
   → `abandoned`, says that it cannot be undone, and does not allow confirming without a reason.
2. **Given** a reason, **When** the user confirms, **Then** NEO runs `workflow abandon` once with it and shows the result.
3. **Given** a feature in `approved` or `abandoned`, **When** the panel shows it, **Then** neither action is offered.

---

### User Story 3 - NEO knows the approver (Priority: P1)

The user does not type their identifier each time, and always sees which one will be recorded.

**Why this priority**: `approve` and `abandon` do not work without an approver, so User Stories 1 and 2 need it.

**Independent Test**: open the dialog in a project with git's `user.email`, in one without it, and after changing it.

**Acceptance Scenarios**:

1. **Given** a project with no saved approver, **When** the dialog opens, **Then** the approver is what git reports for
   that project: its own `user.email`, or the global one.
2. **Given** git gives no value or is not installed, **When** the dialog opens, **Then** the approver is empty, the
   dialog asks for one, and Confirm is not available until there is one.
3. **Given** the user sets an approver for a project, **When** the dialog opens again there, also after NEO restarts,
   **Then** it shows that one. Other projects are not affected.
4. **Given** a saved approver, **When** the user returns to git's value, **Then** NEO forgets the saved one.

---

### User Story 4 - Never be told something that is not proven (Priority: P1)

Something goes wrong: the state changed meanwhile, ai-dev does not answer or its answer cannot be read. NEO says what it
knows and nothing more.

**Why this priority**: a wrong "approved" or "not approved" undoes the value of an explicit decision.

**Independent Test**: replay every outcome, exit code 2, an unreadable answer and no answer with the fake ai-dev.

**Acceptance Scenarios**:

1. **Given** a dialog is open, **When** the feature's state changes or can no longer be read, **Then** Confirm stops being
   available, and the dialog says why.
2. **Given** ai-dev refuses, **When** the result arrives, **Then** NEO shows its outcome and data as ai-dev gives them, and
   says that nothing was applied only for the outcomes that prove it.
3. **Given** exit code 2, an unreadable answer or no answer in time, **When** the run ends, **Then** NEO says that the
   result is unknown, reads the state again and shows it. It does not say "applied" or "not applied", and does not retry.

### Edge Cases

- **Confirm is pressed twice**, or another decision is attempted while one runs: only one command is run.
- **The user chooses another feature or project** while the dialog is open: the dialog closes without running anything.
  While a command runs, the result still names the feature it was for.
- **NEO quits while a command runs**: the result is not known. When NEO opens again it shows the state it reads.
- **ai-dev or live updates are not available**: the actions are not offered while the project or the feature cannot be read.
- **The approval arrives twice**, as the command's result and as a live update: one celebration.
- **An approver or reason that looks like an option** (starts with `-`), has quotes, `$`, line breaks, direction
  characters or is very long: it reaches ai-dev as one argument, and the dialog shows it as plain text.
- **A feature name that looks like an option**: it reaches ai-dev as the feature, never as an option.
- **The user's own approval leaves a feature waiting for review** (`tasked` → `implemented`): it is notified as any other
  (spec 007).
- **macOS without developer tools**: reading git's value must not make macOS offer to install anything.

## Requirements *(mandatory)*

### Functional Requirements

#### Where the actions are

- **FR-001**: The panel's Now tab MUST offer Approve and Abandon for the chosen feature when its state is known and not
  final. It MUST NOT offer them otherwise.
- **FR-002**: They MUST NOT exist anywhere else: not in the bubble, notifications, menus, shortcuts, links or automation.
  Opening the panel in any way MUST NOT open the dialog.
- **FR-003**: Approve MUST propose only the state that follows the current one in ai-dev's contract. Abandon MUST propose
  only `abandoned`.

#### The dialog

- **FR-004**: Both actions MUST open a confirmation dialog before anything is run. It MUST show the action, the project,
  the feature, the current and the target state, the approver, the reason and the exact command.
- **FR-005**: The command shown MUST have every argument that will be run, in order, and MUST follow what the user writes.
  What is run MUST be what the dialog showed when Confirm was pressed.
- **FR-006**: The reason MUST be optional to approve and required to abandon. A reason or approver that is empty or only
  spaces counts as missing. NEO MUST NOT propose or fill in a reason.
- **FR-007**: Only an explicit Confirm runs the command. Confirm MUST NOT be the default button, so Return alone MUST NOT
  run it. Escape and closing the dialog MUST cancel.
- **FR-008**: The dialog MUST say that ai-dev records the approver and the reason in the project and does not verify the
  identity. For Abandon it MUST also say that it cannot be undone.
- **FR-009**: Confirm MUST stop being available when the feature's state is no longer the one shown, or cannot be read.

#### Running and the result

- **FR-010**: Each Confirm MUST run exactly one command: `ai-dev workflow approve` or `ai-dev workflow abandon`, by absolute
  path, with an exact argument list, without a shell and in the project's folder. NEO MUST NOT retry it.
- **FR-011**: While it runs, NEO MUST show it and MUST NOT accept another decision.
- **FR-012**: NEO MUST show the result with ai-dev's outcome and data verbatim: states, target, missing artifacts and
  warnings. Its own text MAY explain it, and MUST NOT contradict or replace it.
- **FR-013**: NEO MUST say that the decision was applied only with `transition_applied`. With any other reported outcome
  it MUST say that no transition was applied.
- **FR-014**: With exit code 2, an unreadable answer, no answer in time or a command that ended abnormally, NEO MUST say
  that the result is unknown. If the command could not be started, it MUST say that it was not run.
- **FR-015**: After every run, NEO MUST read the project again through ai-dev and show what it reads.
- **FR-016**: Celebrating MUST start only when an approval reaches `approved`, once for each approval, whether NEO learns of
  it from the result, from live updates or from both.
- **FR-017**: NEO MUST NOT write, or create, any file of ai-dev or of the project.

#### The approver

- **FR-018**: Without a saved approver, NEO MUST propose git's `user.email` as seen from the project's folder (the
  project's own value, or the global one).
- **FR-019**: NEO MUST run git only for that reading, by absolute path, with a fixed argument list and without a shell, and
  only when the approver is about to be shown. It MUST NOT change git's configuration.
- **FR-020**: If git is missing, fails, does not answer in time or gives no value, the approver MUST be empty and the user
  MUST be able to type one. This MUST NOT make macOS offer to install software.
- **FR-021**: The user MUST be able to change the approver of the current project in NEO's menu and in the dialog, and to
  return to git's value. A change made in the dialog is saved only on Confirm.
- **FR-022**: The saved approver MUST be kept per project, only in NEO's own preferences. It MUST NOT appear in NEO's logs.

#### Safety, accessibility and languages

- **FR-023**: Text from the project, git, ai-dev or the user MUST be shown as plain text, with control and direction
  characters made visible or removed. The dialog MUST NOT hide a part of the command: long text wraps or scrolls.
- **FR-024**: The actions, the dialog and the result MUST be fully usable with the keyboard and the screen reader, and MUST
  NOT depend on color.
- **FR-025**: NEO's own texts MUST exist in English and Spanish. ai-dev's text MUST NOT be translated.
- **FR-026**: The repository's automatic checks MUST keep state-changing commands and git out of every other part of NEO,
  and MUST keep `agent run` out of all of it until spec 009.

### Key Entities

- **Decision**: approve or abandon, with its project, feature, current state, target state, approver and reason.
- **Decision result**: applied, refused with ai-dev's outcome, unknown, or not run.
- **Approver**: the identifier for one project, and where it comes from: saved by the user, or git.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A feature goes from `draft` to `approved` using only the panel, with its artifacts prepared beforehand, and
  each state matches the one ai-dev reports in a terminal.
- **SC-002**: In every tested way of opening, cancelling and closing the dialog, 0 commands are run without Confirm, and
  exactly 1 with it.
- **SC-003**: The command run is the one shown, argument by argument, in every tested case, including the hostile texts of
  *Edge Cases*.
- **SC-004**: Every outcome of the contract, exit code 2, an unreadable answer and no answer in time give the message
  FR-013 and FR-014 require, with 0 wrong claims.
- **SC-005**: With an approver known, approving takes at most three actions from the open panel: Approve, Confirm, and
  closing the result.
- **SC-006**: The approver shown is right in 5 of 5 cases: project value, global value, saved value, no value and no git.
- **SC-007**: The owner completes one approval and one abandonment with only the keyboard, and one with VoiceOver.
- **SC-008**: Idle use stays within ANP-10's budget (CPU below 1 %, memory below 150 MB).

## Assumptions

- **Scope.** Out of scope: launching agents (ANP-24, spec 009), the new priority order (spec 009), Linux, several projects
  at once (ANP-27), a history of decisions, and undoing them. ai-dev offers no way to undo.
- **Only the chosen feature.** The Features tab does not get the actions. Choosing a feature there already opens Now.
- **Missing artifacts are not checked beforehand.** ai-dev decides when the user confirms, and NEO shows its answer.
- **A reason is one line of text.** NEO turns pasted line breaks into spaces, and the dialog shows the result.
- **The approver is free text**, as in ai-dev. NEO does not check that it is an email address.
- **Preferences.** NEO has no preferences window. A menu item opens a small dialog, as with the project and the shortcut.
  The menu item changes only the approver and never starts a decision.
- **Minimum ai-dev version.** Both commands exist in v0.4.0, NEO's minimum, so it does not change. The plan confirms it.
- **Test decisions are the owner's.** In manual checks, Claude prepares throw-away projects, and only the owner presses
  Confirm. Automatic tests use the fake ai-dev.
- **Rules changed by this spec.** Gate G5, which today forbids both commands everywhere, is narrowed as FR-026 says, and
  CLAUDE.md names git as the only other program NEO runs. Spec 006 FR-017 (the panel has no actions) stops applying
  to these two.
- **Jira.** Linux is not named by ANP-25 or ANP-26, but both belong to macOS work here; the owner decides at the end
  whether Linux needs tickets of its own, as with ANP-48.

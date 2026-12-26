# Feature Specification: Bubble and Panel (macOS)

**Feature Branch**: `feature/006-bubble-panel`

**Feature ID**: `006`

**Jira**: ANP-22 (bubble and panel with the tabs Now, Features, Agents and Environment; RF-06, RF-07,
RF-08), in epic ANP-4 (read-only MVP). Only macOS is in scope.

**Created**: 2026-12-21

**Status**: Approved for planning on 2026-12-21 ("Sí, apruebo")

**Input**: After spec 005 and its follow-up fixes were merged, the owner chose ANP-22 as the next
specification ("Sí, empieza", 2026-12-21, answering whether to start spec 006 with the panel). This is a
declared, unauthenticated assertion.

## Clarifications

### Session 2026-12-21

All the owner's answers below are declared, unauthenticated assertions.

- **Contract facts that shaped this specification** (read in `~/Developer/ai-dev`; no field is guessed):
  - ai-dev has no command that only lists features. `ai-dev watch` without `--feature`
    (`specs/015-watch/contracts/watch.md`) reports all of them: its `snapshot` carries every feature with
    its state, artifacts and next step, in name order, plus the project's agent setup (the exact
    `setup show` object) and environment (the exact `doctor` object).
  - `ai-dev watch --once` prints that snapshot and exits. It registers no watch, so it also works where
    live updates are unavailable (015, F015-FR-014).
  - `watch` does not carry `workflow guide`. A client that needs it runs
    `ai-dev workflow guide --format json <id>` (015 *Clarifications*).
  - Checked on 2026-12-21 with ai-dev v0.7.0 in this repository and in ai-dev's own: every feature,
    finished ones included, is reported as `draft` with the next step `specify`, because neither
    repository records workflow states.
- **Scope.** ANP-22 is planned after ANP-13 (design of the bubble and panel) and ANP-20 (register
  projects and list their features), and neither is done. The owner chose "Panel con un proyecto": ANP-22
  complete for the one current project, its feature list included, with a provisional look that uses
  ANP-13's measures. ANP-13 and the registration of several projects stay open. Options rejected: adding
  ANP-20, doing ANP-20 first, and doing the design first.
- **Most urgent among what.** The owner chose "Todas las del proyecto": NEO's face and the bubble show
  the most urgent state among all the project's features. The chosen feature decides what the Now tab
  shows. This changes specs 001 to 004, where NEO looked only at the chosen feature. Options rejected:
  only the chosen feature, and a face and a bubble that follow different rules.
- **Suggestions.** Because of the `draft` fact above, counting every feature would leave NEO in Sugerente
  forever in such projects. The owner chose "Solo la elegida": only the chosen feature can make NEO
  suggest. The next steps of the others are shown in the Features tab. Option rejected: all features, the
  chosen one first.
- **One unreadable feature.** The owner chose "Gana la revisión": a feature that waits for review is
  shown even when another feature's record is invalid. When nothing waits for review or failed, the
  unreadable feature makes NEO Desconocida, so NEO never looks calm. When the project itself cannot be
  read, NEO is always Desconocida. Option rejected: one unreadable feature always wins.
- **Global shortcut.** The keyboard monitoring of the main interface framework needs the Accessibility
  permission, which the constitution forbids (principle IV). The owner chose "Permitir esa API": the
  public system function that registers a hot key without any permission (`RegisterEventHotKey`) is allowed
  for this shortcut only. CLAUDE.md rule 8 records the exception. The shortcut only opens and closes the
  panel. Option rejected: leaving the shortcut for another specification.
- **Default shortcut.** The owner chose "Ninguna": the shortcut is off until the user sets one. Option
  rejected: ⌃⌥N.
- **Where ai-dev finds the agents (2026-12-22, during implementation).** ai-dev looks for the agents and
  Spec Kit in the `PATH` it receives, and an app opened from Finder does not get the terminal's. NEO then
  showed installed agents as unavailable and could be Indispuesta wrongly. The owner approved ("Sí,
  añádelas") adding `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`, where NEO already looks for
  ai-dev, to the end of the `PATH` NEO gives to ai-dev. No shell is used. Agents installed elsewhere, such
  as in the folders of `nvm`, are still not found.
- **Approval.** The owner approved this specification as written on 2026-12-21 ("Sí, apruebo"), answering
  whether to approve spec 006 and go on to the plan.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - NEO watches the whole project (Priority: P1)

A developer works on one feature while others move forward. NEO shows when any of them waits for a
review, without being asked about that feature. Pointing at NEO opens a one-line bubble that says which
feature and why.

**Why this priority**: it is what makes NEO useful at a glance with more than one feature, and the panel
builds on the same information.

**Independent Test**: with a project of several features, put one that is not the chosen one in
`implemented`. NEO shows Esperando revisión, and the bubble names that feature.

**Acceptance Scenarios**:

1. **Given** the chosen feature is `003-a` in `planned` and `004-login` is in `implemented`, **When** NEO
   updates, **Then** it shows Esperando revisión, and the bubble names `004-login`.
2. **Given** no feature waits for review, `003-a` is chosen, and its next step is `tasks`, **When** NEO
   updates, **Then** it shows Sugerente for `003-a`.
3. **Given** the chosen feature is `approved` and other features are in `draft`, **When** NEO updates,
   **Then** it does not show Sugerente.
4. **Given** one feature's record is invalid and another is in `implemented`, **When** NEO updates,
   **Then** it shows Esperando revisión.
5. **Given** one feature's record is invalid and nothing waits for review, **When** NEO updates, **Then**
   it shows Desconocida and names that feature.
6. **Given** NEO is visible, **When** the pointer rests on it, **Then** the bubble appears, and it
   disappears when the pointer leaves. No other app loses the keyboard.
7. **Given** a person records an approval of a feature that is not the chosen one, **When** it arrives,
   **Then** NEO celebrates it for 10 seconds, unless something more urgent applies.

---

### User Story 2 - The panel says what to do next (Priority: P1)

A click on NEO opens the panel on the Now tab, with ai-dev's guidance for the chosen feature: its state,
the recommended activity, the agent for it and the commands to complete.

**Why this priority**: it is the "know what to do without opening the terminal" of ANP-22.

**Independent Test**: with a feature in each workflow state, open the panel and compare the Now tab with
the output of `ai-dev workflow guide` for that feature.

**Acceptance Scenarios**:

1. **Given** NEO is visible, **When** the user clicks it, **Then** the panel opens next to NEO on the Now
   tab. A second click, Escape, or a click outside closes it.
2. **Given** the chosen feature is in `tasked`, **When** the Now tab opens, **Then** it shows the state,
   the activity, the role, the agent, whether that agent is available, each command template with its
   label, and ai-dev's closing statement, all as ai-dev reports them.
3. **Given** a feature with missing artifacts, **When** the Now tab opens, **Then** it lists them.
4. **Given** the Now tab shows a command template, **When** the user looks for a way to run it, **Then**
   there is none: the text can be selected and copied, nothing else.
5. **Given** the panel is open and the chosen feature's state changes, **When** the change arrives,
   **Then** the Now tab updates without being reopened.
6. **Given** no project or no feature is chosen, **When** the panel opens, **Then** the Now tab says so
   and offers to choose it.

---

### User Story 3 - All the features at a glance (Priority: P2)

The Features tab lists every feature of the project with its state and next step. Choosing one makes it
the chosen feature.

**Why this priority**: it replaces typing a feature id by hand, and shows the suggestions that NEO's face
leaves out.

**Independent Test**: compare the list with `ai-dev watch --once` in a project with several features, one
of them unreadable. Choose another feature and check that the Now tab follows it.

**Acceptance Scenarios**:

1. **Given** a project with several features, **When** the Features tab opens, **Then** it lists each one
   once, in ai-dev's order, with its state and its next step.
2. **Given** a feature waits for review or cannot be read, **When** the list is shown, **Then** it is
   marked with text or a symbol, not only with color.
3. **Given** the list is shown, **When** the user chooses a feature, **Then** it becomes the chosen
   feature, the panel moves to the Now tab for it, and the choice is still there after NEO restarts.
4. **Given** a feature is added or removed in the project, **When** the change arrives, **Then** the list
   follows it.
5. **Given** a project without features, **When** the tab opens, **Then** it says that there are none.

---

### User Story 4 - Agents and environment (Priority: P2)

The Agents tab shows which agents are installed and which one has each role. The Environment tab shows
each check of ai-dev's doctor and how to fix the ones that fail.

**Why this priority**: it explains why NEO is Indispuesta or why a step has no agent, but the developer
needs it less often than the other two tabs.

**Independent Test**: use the shared fixtures of `setup show` and `doctor`, and check that each agent,
role, warning, check and remediation is shown.

**Acceptance Scenarios**:

1. **Given** a configured project, **When** the Agents tab opens, **Then** it shows each agent with its
   availability, the agent of each of the five roles, and whether the assignment comes from the project or
   from ai-dev's defaults.
2. **Given** ai-dev reports warnings or an invalid configuration, **When** the tab opens, **Then** it
   shows ai-dev's warnings or reasons.
3. **Given** a failing check, **When** the Environment tab opens, **Then** it shows the check's name, that
   it fails, its explanation and its remediation. Failing checks are told apart without color.
4. **Given** only `codex-integration` fails while `claude-integration` passes, **When** the tab opens,
   **Then** the check is shown as failing, as ai-dev reports it, although NEO is not Indispuesta for it.

---

### User Story 5 - Everything from the keyboard (Priority: P2)

A person who does not use the pointer opens the panel with a shortcut of their choice, moves through the
tabs and lists, and closes it, without losing their place in the app they were using.

**Why this priority**: ANP-22 and the constitution ask for it (principle V), and it needs the panel first.

**Independent Test**: set a shortcut, then do user stories 2 to 4 without touching the pointer.

**Acceptance Scenarios**:

1. **Given** no shortcut has been set, **When** NEO runs, **Then** no key combination is taken from other
   apps, and the menu can still open the panel.
2. **Given** a shortcut is set, **When** the user presses it in any app, **Then** the panel opens ready
   for the keyboard. Pressing it again closes the panel.
3. **Given** the panel was opened from the keyboard, **When** it closes, **Then** the app and window used
   before receive the keyboard again.
4. **Given** the panel is open, **When** the user uses only the keyboard, **Then** they can reach every
   tab, every row, every scrollable text and every control, and the focus is always visible.
5. **Given** the user sets a combination that cannot be registered, **When** they confirm it, **Then** NEO
   says so and keeps the previous one.
6. **Given** a shortcut is set, **When** the user removes it, **Then** the combination is free at once.

---

### Edge Cases

- **Reads that fail.** Each tab shows its own failure with its reason, and never old content as if it were
  current. A failed `workflow guide` affects only the Now tab, not NEO's face.
- **ai-dev missing or too old, or no project.** Every tab explains it in place of its content. The
  existing menu items still lead to the fix.
- **The chosen feature disappears.** The Now tab says that ai-dev does not know the feature. NEO's face
  names it as unreadable unless something more urgent applies.
- **Two features equally urgent.** NEO names the chosen one if it is among them, otherwise the first in
  ai-dev's order. The bubble also says how many others wait.
- **Late results.** An answer for a feature or project that is no longer the chosen one is ignored
  (spec 002, bugfix of 2026-12-21).
- **Several approvals at once.** Each new recorded approval starts the 10 seconds again. NEO names the
  last one.
- **NEO starts, or the project changes.** Features already in `approved` do not make NEO celebrate.
- **Long or hostile text.** Very long ids, line breaks, control characters, right-to-left marks and markup
  in ai-dev's or the project's text are shown as inert plain text. The bubble stays on one line; the panel
  wraps or scrolls and never cuts a command or a remediation without a way to read it whole.
- **Many features.** With 200 features the list still scrolls and answers without a visible wait.
- **Displays.** The panel stays inside the visible area of NEO's display. If the displays change while it
  is open, it moves with NEO, or closes if NEO is hidden.
- **Full-screen apps and other Spaces.** The bubble and the panel appear wherever NEO does.
- **The panel is open when a dialog is needed.** Choosing a project or an ai-dev path works from the
  panel as from the menu.
- **Reduce Motion.** The bubble and the panel appear without movement.
- **The bubble and the panel.** While the panel is open the bubble does not appear.

## Requirements *(mandatory)*

### Functional Requirements

#### The whole project

- **FR-001**: NEO MUST know, for every feature of the current project, its workflow state and next step,
  and for the project its agent setup and environment. It MUST learn them only from ai-dev.
- **FR-002**: With live updates, NEO MUST follow all the project's features with one ai-dev process, and
  its face, bubble and open tab MUST follow each change.
- **FR-003**: Without live updates, NEO MUST read the same information every 30 seconds, as spec 002
  does, and once at each moment spec 002 already defines.
- **FR-004**: NEO's state MUST be the first that applies in this order:
  1. Desconocida, when the project's information cannot be read: the reasons of specs 001, 002 and 004
     that do not belong to one feature;
  2. Preocupada, as in spec 004;
  3. Esperando revisión, when any feature is in `implemented`;
  4. Desconocida, when any feature's state or next step cannot be read;
  5. Sugerente, for the chosen feature only, as in spec 004;
  6. Trabajando, Indispuesta, Satisfecha, Celebración and Reposo, in spec 004's order.
- **FR-005**: The status MUST name the feature it is about. When several features give the same state, it
  MUST name the chosen one if it is among them, otherwise the first in ai-dev's order, and MUST say how
  many others there are.
- **FR-006**: Celebración MUST apply for 10 seconds after a recorded human approval of any feature of the
  project, by spec 004's rule for what a recorded approval is. Nothing else makes NEO celebrate.
- **FR-007**: Without a chosen feature, NEO MUST still show the project's state. Only the Now tab and
  Sugerente need a chosen feature.

#### The bubble

- **FR-008**: Resting the pointer on NEO MUST show a one-line bubble with the status text, and leaving
  NEO MUST hide it. The bubble MUST NOT take the keyboard, activate NEO's app or receive clicks.
- **FR-009**: The bubble MUST name the feature and the reason, for example "004-login is waiting for your
  review", and the reason of Desconocida when that is the state.

#### The panel

- **FR-010**: A primary click on NEO MUST open the panel, and a second one MUST close it. Escape and a
  click outside MUST close it too. A secondary click MUST keep opening the menu, which MUST gain an item
  that opens the panel.
- **FR-011**: The panel MUST have four tabs in this order: Now, Features, Agents and Environment. It opens
  on Now. Its size is about 400 × 260 points, it stays inside the visible area of NEO's display, and its
  look follows the system's light or dark appearance.
- **FR-012**: **Now** MUST show the content of `workflow guide` for the chosen feature: outcome, state,
  activity, role, agent and its availability, missing artifacts, command templates with their labels, and
  the statement. NEO MUST read it when the tab is shown and again when that feature, the agent setup or
  the chosen feature changes, and MUST NOT read it while the panel is closed.
- **FR-013**: **Features** MUST list every feature with its state and next step, in ai-dev's order, mark
  the chosen one, and mark those that wait for review or cannot be read. Choosing a row MUST make it the
  chosen feature, with the same effect as today's menu.
- **FR-014**: **Agents** MUST show each agent with its availability and whether it is chosen, the agent of
  each role, where the assignment comes from, and ai-dev's warnings and reasons.
- **FR-015**: **Environment** MUST show every check with its name, area and result, and the explanation
  and remediation of those that fail.
- **FR-016**: Each tab MUST have a text for loading, for having nothing to show and for a failure with its
  reason. A failure MUST NOT leave older content that looks current.
- **FR-017**: The panel MUST NOT offer any action that changes a project's or ai-dev's state. Command
  templates MUST be text that can be selected and copied, never something NEO runs.

#### Keyboard and shortcut

- **FR-018**: Everything in the panel MUST be operable from the keyboard with a visible focus: moving
  between tabs, through rows and long texts, choosing a feature and closing.
- **FR-019**: The user MUST be able to set, change and remove one global shortcut. None is set at first.
  It MUST need at least one of Command, Control or Option. It is kept in NEO's own preferences.
- **FR-020**: The shortcut MUST only open or close the panel. A combination that cannot be registered MUST
  be reported, and the previous one kept. NEO MUST ask for no system permission for it.
- **FR-021**: The panel MUST take the keyboard only when the user opens it, and closing it MUST give the
  keyboard back to the window that had it. No update, bubble or state change may open the panel or take
  the keyboard.

#### Text, languages and safety

- **FR-022**: Text from the project or from ai-dev MUST be shown as plain text, verbatim, without
  interpreting formatting, links or control characters. Only the one-line bubble and list rows may shorten
  it, and the whole text MUST be reachable.
- **FR-023**: NEO's own texts MUST exist in English and Spanish. The roles of the panel's elements, the
  selected tab, each row and each result MUST have a name for the screen reader.
- **FR-024**: No information may depend on color alone.
- **FR-025**: NEO MUST NOT read, watch or write any ai-dev file, MUST NOT use the network, and MUST run
  only ai-dev's read-only commands, by absolute path and with an exact argument list.
- **FR-026**: NEO MUST run ai-dev with its own environment, adding `~/.local/bin`, `/opt/homebrew/bin` and
  `/usr/local/bin` to the end of `PATH` when they are missing. No other variable changes.

### Key Entities

- **Project status**: what NEO knows about the current project at one instant: every feature with its
  state and next step, the agent setup, the environment, or why they could not be read.
- **Chosen feature**: the feature the Now tab shows and the only one that can make NEO suggest. It may be
  missing.
- **Status**: the state shown, its reason, the feature it names and how many others share it.
- **Guide**: ai-dev's guidance for the chosen feature, read only while the Now tab is shown.
- **Panel shortcut**: a key combination, or none.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For every combination of fixture inputs with several features, the state and the feature
  shown match FR-004 and FR-005, with zero mismatches.
- **SC-002**: With live updates, a change in any feature is visible on NEO, and in the open tab, within
  2 seconds of ai-dev's event.
- **SC-003**: The bubble appears within 0.5 seconds of resting the pointer on NEO, and the panel within
  0.3 seconds of a click or the shortcut, in 20 of 20 tries.
- **SC-004**: For each case of the shared fixtures, every value the four tabs must show is present and
  equal to ai-dev's (0 differences).
- **SC-005**: A person completes these tasks with the keyboard only: open the panel, read the four tabs,
  choose another feature and close. The previous app has the keyboard again in 10 of 10 tries.
- **SC-006**: Over one hour of normal updates with the panel closed, NEO never takes the keyboard from
  another app.
- **SC-007**: Idle use with the panel closed stays within ANP-10's budget (CPU below 1 %, memory below
  150 MB), measured with a project of at least 20 features, with live updates and without them.
- **SC-008**: The hostile texts listed in *Edge Cases* are shown as plain text in the bubble and in every
  tab (0 interpreted).

## Assumptions

- **Scope.**
  - One current project, chosen as today.
  - Out of scope:
    - the final design (ANP-13), the final art and animations (ANP-11, ANP-12);
    - registering several projects, choosing the active one from the panel (ANP-20) and the aggregated
      view (ANP-27);
    - notifications and silence (ANP-23);
    - every action: `agent run`, approve, abandon, and the approver (ANP-24 to ANP-26);
    - opening a terminal or an editor (ANP-28);
    - Linux.
- **ANP-20.** The Features tab meets ANP-20's criterion of listing features with their state, for one
  project. The ticket stays open for the rest.
- **ANP-13.** The look is provisional and made only from the system's standard elements and colors, so the
  approved design can replace it without changing what the panel does.
- **ANP-32.** Keyboard operation and screen-reader names of the panel are part of this specification. The
  full accessibility review stays in ANP-32. Spec 001 found that VoiceOver cannot reach NEO's own window;
  whether it can reach the open panel must be checked on real hardware.
- **Agent states.** Preocupada, Trabajando and Satisfecha keep spec 004's rules and still cannot happen in
  the app before ANP-24.
- **Where the shortcut is set.** NEO has no preferences window yet. The shortcut is set from NEO's menu,
  as the ai-dev path is.
- **Minimum version.** It stays v0.4.0, the first with `watch`. The plan confirms that `watch --once` and
  every field used exist in it.
- **Specifications changed by this one.** The plan lists each requirement it replaces:
  - the single-feature scope of specs 001, 002 and 004;
  - spec 001's decision that a primary click on NEO does nothing (its research R6);
  - spec 001 FR-006, which lets NEO take the keyboard only for its menu and dialogs: the panel the user
    opens is added.

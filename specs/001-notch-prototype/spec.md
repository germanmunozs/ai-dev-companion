# Feature Specification: NEO Notch Prototype (macOS)

**Feature Branch**: `feature/001-notch-prototype`

**Feature ID**: `001`

**Jira**: ANP-7 (NEO window over the notch on macOS) and ANP-9 (show the real state of a feature read with
`workflow state`), both in epic ANP-1 (Phase 0, technical prototype). Only the macOS half of ANP-9 is in scope.

**Created**: 2026-12-04

**Status**: Approved for planning on 2026-12-04; amended on 2026-12-05 with the analysis remediation the
owner approved (see Clarifications)

**Input**: The owner asked to initialize Spec Kit and draft the first specification for Phase 0 on macOS,
covering ANP-7 and ANP-9 ("Sí, adelante", 2026-12-04, answering that proposal). This is a declared,
unauthenticated assertion.

## Clarifications

### Session 2026-12-04

- **Authority record.** The owner set these decisions on 2026-12-04 while preparing `CLAUDE.md`; they bind
  this specification: the Jira project ANP is the source of truth and supersedes `~/Developer/PRD-v0.2.md`;
  macOS comes first; until the design of NEO exists (ANP-11, ANP-12) NEO is drawn as a simple vector
  placeholder. This is a declared, unauthenticated assertion.
- **Review findings that shaped this specification.**
  - The physical notch has no pixels: nothing can be drawn inside the camera housing, so NEO must be shown in
    a black area that extends the notch.
  - `ai-dev workflow state <feature-id> --format json` resolves `specs/<feature-id>` from the current
    directory, reports `feature_id`, `outcome` and, only for `state_reported`, `state` and `terminal`. It has
    no `schema_version`. Exit code 0 means `state_reported`; 1 means `feature_unknown` or `state_invalid`;
    2 means a usage or internal failure.
  - ANP-9 names three NEO states for the prototype (idle, waiting for review, unknown). The full nine-state
    priority map belongs to ANP-21 and is not decided here.
  - ai-dev is not installed on the development Mac at the time of writing.
- Q: Where does NEO sit relative to the notch? → A: **In a wing to the right of the notch.** The notch's black
  area extends to the right, at the notch's height, just wide enough for NEO. It covers that stretch of the
  menu bar (the status items closest to the notch), never window content. Options rejected: a wing to the
  left, and a small area below the notch, which would cover content in full-screen apps. The owner chose it on
  2026-12-04 ("Ala a la derecha"). This is a declared, unauthenticated assertion.
- Q: How is the feature to observe chosen until ANP-20 exists? → A: **The user types its id** (for example
  `004-login`) after choosing the project folder; NEO only uses `ai-dev workflow state`. Options rejected:
  picking from the list ai-dev reports, and configuring it outside the app. The owner chose it on 2026-12-04
  ("Lo escribe el usuario"). This is a declared, unauthenticated assertion.
- **Approval.** The owner approved this specification as written on 2026-12-04 ("Sí, apruebo"), answering
  whether to approve spec 001 and go on to the constitution and then the plan. This is a declared,
  unauthenticated assertion.

### Session 2026-12-04 (planning)

- Q: FR-006 allowed NEO to be active only while its menu is open, but the system's folder picker and the
  field for typing the feature id (FR-022) need NEO active while they are shown. → A: **The exception also
  covers dialogs opened from NEO's menu**; focus returns to the previous app when they close. The owner
  chose it on 2026-12-04 ("Sí, a los diálogos"). This is a declared, unauthenticated assertion. No
  requirement is added or removed.

### Session 2026-12-05 (analysis remediation)

`/speckit-analyze` found that FR-024 deferred Spanish although the constitution (principle V) requires
user-facing strings in English and Spanish, that FR-012 could not be met without a shell, and that
FR-003's "display that holds the menu bar" is ambiguous when every display shows a menu bar. The owner
approved the proposed remediation on 2026-12-05 ("Sí, aplícalas", answering whether to apply it with
the recommendations: Spanish in this feature, an app-target test bundle, FR-012 reworded, and the minor
fixes). This is a declared, unauthenticated assertion. Resulting changes:

- **FR-024**: English **and Spanish** are delivered in this feature for every string it adds; ANP-33
  keeps the rest of internationalization (strings of later features, review of the translation).
- **FR-012**: NEO searches its own process `PATH` plus three fixed directories; directories that only
  the user's shell adds are out of reach without a shell and are covered by ANP-15's manual path.
- **FR-003**: "the display that holds the menu bar" now reads "the primary display".
- The menu item is written "Refresh Now" everywhere, as in the UI contract.
- **Second analysis pass.** The owner approved its remediation on 2026-12-05 ("Sí, aplícalas"); declared,
  unauthenticated assertion. Only one change touches this specification: US3 scenario 6 and SC-005
  measure the 2 seconds after "Refresh Now" with no query already running (a running query is waited
  for, up to the 10-second limit of FR-016). The other changes (tests for the menu, accessibility and
  single instance; Spanish copies of the fixture READMEs) are in the plan and tasks.

### Session 2026-12-06 (implementation, M8)

M8 showed that VoiceOver cannot reach NEO's non-activating panel, so US4 acceptance scenario 3 and the
VoiceOver part of FR-019 are not met; the status stays available as text in NEO's menu (plan.md *Risks*
fallback). Asked whether to approve this as an exception to constitution principle V for this
prototype, resolved in ANP-32, the owner answered on 2026-12-06: "Sí, apruébala". This is a declared,
unauthenticated assertion. FR-019 and US4 keep their wording; the gap is tracked in `evidence.md` and
ANP-32.

### Session 2026-12-06 (bugfix: feature id separator)

The code review of 2026-12-06 (finding 4, `evidence.md` *Code review (T074)*) found that a feature id
starting with `-`, such as `--help`, was read by ai-dev as an option, so NEO showed *Unknown* with a
misleading reason instead of "does not exist". ai-dev parses `workflow state` with Go's `flag` package
since v0.4.0, which stops reading options at `--`, and ai-dev's own guide suggests
`ai-dev workflow state -- <feature>`. Asked how to take the fix through SDD, the owner answered on
2026-12-06 "Hagamos el bugfix del `--` antes del id" and chose "Amend spec 001". This is a declared,
unauthenticated assertion. Changes: FR-010 and FR-011 put `--` before the id; the argv contract, the
fixtures (captured again) and the fake follow; tasks T078–T085. The owner approved these amendments on
2026-12-06 ("Sí, apruébalas"), a declared, unauthenticated assertion.
## User Scenarios & Testing *(mandatory)*

### User Story 1 - NEO lives in the notch (Priority: P1)

A developer with a MacBook that has a notch starts NEO and sees it attached to the notch, always visible,
without losing usable screen space and without NEO getting in the way of the menu bar or of other apps.

**Why this priority**: It is the product's premise (ANP-7). Without a reliable, non-intrusive place on screen
there is nothing to show the state in.

**Independent Test**: Start NEO on a MacBook with a notch without ai-dev installed (NEO then shows the
Unknown face). Switch Spaces, open full-screen apps and click around NEO; check its position, visibility and
that the clicks reach what is underneath.

**Acceptance Scenarios**:

1. **Given** a MacBook whose built-in display has a notch, **When** NEO starts, **Then** within 2 seconds NEO
   appears in a black wing to the right of the notch that visually merges with it.
2. **Given** NEO is visible, **When** the user moves to another Space or desktop, **Then** NEO is visible in
   the same place.
3. **Given** NEO is visible, **When** an app is in full-screen mode and frontmost, **Then** NEO is still
   visible in the same place.
4. **Given** NEO is visible, **When** the user clicks anywhere outside NEO's visible shape (menu bar items,
   status items, windows), **Then** the click reaches that target as if NEO were not there.
5. **Given** NEO is visible, **When** the user works with other apps, **Then** NEO never becomes the active
   app, never takes keyboard focus, and does not appear in the Dock or in the app switcher.

---

### User Story 2 - A pill on displays without a notch (Priority: P1)

A developer whose display has no notch (an older Mac, or an external monitor used as the main display, with
the laptop open or closed) sees NEO in a black pill centered at the top of the screen, and NEO follows
display changes without getting lost.

**Why this priority**: Part of ANP-7's acceptance criteria; many developers work on external monitors, and a
NEO that disappears when a display changes would be useless.

**Independent Test**: Start NEO with an external display without a notch as the main display; connect and
disconnect displays, close and open the lid, and change the scaling; check where NEO is after each change.

**Acceptance Scenarios**:

1. **Given** a Mac whose only display has no notch, **When** NEO starts, **Then** NEO appears as a black pill
   centered horizontally at the top edge of that display.
2. **Given** a MacBook with its lid closed and an external display connected, **When** NEO starts, **Then**
   NEO appears as a pill on the external display.
3. **Given** NEO is visible, **When** a display is connected, disconnected or rearranged, the lid is closed
   or opened, or the resolution or scaling changes, **Then** within 2 seconds NEO is fully visible on the
   display chosen by FR-003, in the form that display calls for (notch or pill).

---

### User Story 3 - NEO shows the real state of a feature (Priority: P1)

A developer points NEO at a project and one of its features. NEO asks ai-dev for that feature's state and
shows *Waiting for review* when the feature needs the developer's approval, *Idle* when it does not, and
*Unknown* when the state cannot be read, always explaining why.

**Why this priority**: It validates the integration with ai-dev end to end (ANP-9) and is the exit criterion
of Phase 0: a mascot showing a real `workflow state`.

**Independent Test**: With ai-dev v0.4.0 or later installed and a sample project whose features cover every
workflow state, point NEO at each feature in turn and compare NEO's state with
`ai-dev workflow state <feature-id> --format json` run by hand in the same project.

**Acceptance Scenarios**:

1. **Given** ai-dev v0.4.0 or later and a feature in `implemented`, **When** NEO reads its state, **Then**
   NEO shows *Waiting for review*.
2. **Given** a feature in `draft`, `specified`, `planned`, `tasked`, `approved` or `abandoned`, **When** NEO
   reads its state, **Then** NEO shows *Idle*.
3. **Given** ai-dev is not installed in any of the locations of FR-012, **When** NEO starts, **Then** NEO shows
   *Unknown* with the reason "ai-dev was not found".
4. **Given** an ai-dev older than v0.4.0, **When** NEO starts, **Then** NEO shows *Unknown* with a reason that
   names the version found and the minimum version.
5. **Given** a feature that does not exist (`feature_unknown`) or whose record is invalid (`state_invalid`),
   or ai-dev fails (exit code 2, output that cannot be understood, no answer within 10 seconds), **When** NEO
   reads the state, **Then** NEO shows *Unknown* with a reason naming that cause.
6. **Given** NEO shows *Waiting for review* for a feature, **When** `ai-dev workflow approve` moves it to
   `approved`, **Then** NEO shows *Idle* within 30 seconds, or within 2 seconds after the user asks for a
   refresh while no query is running.
7. **Given** any of the scenarios above, **When** NEO reads the state, **Then** no file of the project is
   created, modified or deleted.

---

### User Story 4 - Basic controls without a Dock icon (Priority: P2)

Since NEO has no Dock icon or window of its own, the developer controls it from NEO itself: reads the current
status as text, refreshes it, chooses what to observe and quits.

**Why this priority**: Needed to operate and test the prototype; the full panel and bubble come later
(ANP-22).

**Independent Test**: Secondary-click NEO and use every item of its menu; repeat with VoiceOver on.

**Acceptance Scenarios**:

1. **Given** NEO is visible, **When** the user secondary-clicks it, **Then** a menu shows the current status
   as text (feature and state, or the reason for *Unknown*), "Refresh Now", the choice of project and feature,
   and "Quit NEO".
2. **Given** the menu is open, **When** the user chooses "Quit NEO", **Then** NEO disappears and no NEO
   process remains.
3. **Given** VoiceOver is on, **When** VoiceOver reaches NEO, **Then** it announces NEO's state and the
   feature or reason, the same text as the menu shows.
4. **Given** a project and feature were chosen, **When** NEO is quit and started again, **Then** it observes
   the same project and feature.

---

### Edge Cases

- ai-dev installed only in `~/.local/bin` or Homebrew's directory, and NEO opened from Finder, where the
  shell's search path is not inherited: NEO still finds it (FR-012).
- The chosen project folder is moved or deleted: *Unknown* with the reason "project folder not found".
- No project or feature chosen yet (first launch): *Unknown* with the reason "choose a project and a feature".
- ai-dev never answers: the query is abandoned after 10 seconds and NEO shows *Unknown*; queries never pile up.
- A feature id with spaces, quotes, `..` or newlines: passed to ai-dev unchanged as one argument; ai-dev
  answers `feature_unknown` or a usage failure, and NEO shows *Unknown*.
- Feature ids or reasons that are very long or contain control characters: shown as plain, single-line text,
  truncated in the menu; VoiceOver reads the full text.
- The Mac wakes from sleep: NEO refreshes at once instead of waiting for the next 30-second cycle.
- The menu bar is set to hide automatically: NEO stays visible and in the same place.
- NEO is launched a second time while running: no second NEO appears.
- Light or dark appearance, any wallpaper: NEO's area stays black so it merges with the notch.

## Requirements *(mandatory)*

### Functional Requirements

**Placement (ANP-7)**

- **FR-001**: On a display with a notch, NEO MUST appear above the menu bar in a black wing to the right of
  the notch: the notch's black area extends to the right, at the notch's height, just wide enough for NEO,
  and visually merges with the notch. Nothing is drawn below the notch or to its left.
- **FR-002**: On a display without a notch, NEO MUST appear as a black pill centered horizontally at the top
  edge, at the height of the menu bar.
- **FR-003**: NEO MUST appear on exactly one display: the built-in display when it has a notch and is
  active; otherwise the primary display (the one set as the main display in System Settings >
  Displays).
- **FR-004**: NEO MUST be visible on every Space and desktop and over full-screen apps.
- **FR-005**: After a display is connected, disconnected or rearranged, the lid is closed or opened, or the
  resolution or scaling changes, NEO MUST be fully visible again on the display of FR-003 within 2 seconds,
  and MUST never stay off-screen.
- **FR-006**: Only NEO's visible shape MUST receive the pointer; every click outside it MUST reach what is
  underneath. NEO MUST NOT become the active app or take keyboard focus, except while its own menu, or a
  dialog opened from that menu (FR-022), is on screen; when the dialog closes, the previously active app
  gets focus back.
- **FR-007**: NEO MUST NOT appear in the Dock or in the app switcher.
- **FR-008**: NEO MUST rely only on public, documented system interfaces.
- **FR-009**: Only one NEO MUST run per user session; launching it again MUST NOT create a second NEO.

**State (ANP-9)**

- **FR-010**: NEO MUST obtain a feature's state only by running `ai-dev workflow state --format json --
  <feature-id>` in the chosen project's folder (the `--` makes ai-dev read the id as an id even when it
  starts with `-`; amended 2026-12-06). It MUST NOT read, watch or write ai-dev's files
  (`specs/*/workflow-state.json`, `.ai-dev/*`) or any other file of the project.
- **FR-011**: NEO MUST run ai-dev directly, never through a shell, passing the feature id unchanged as a
  single argument, after `--`.
- **FR-012**: NEO MUST find ai-dev when it is installed in any directory of NEO's own process search
  path (`PATH`), in `~/.local/bin`, in `/opt/homebrew/bin` or in `/usr/local/bin`, including when NEO is
  opened from Finder. Directories that only the user's shell adds to its search path are not searched,
  since reading them would need a shell (FR-011); they are covered by the manual path of ANP-15.
- **FR-013**: Before querying states, NEO MUST read ai-dev's version with `ai-dev version --format json` and
  MUST treat a version older than v0.4.0, or one it cannot read, as *Unknown*.
- **FR-014**: NEO MUST map the result as follows: outcome `state_reported` with state `implemented` →
  *Waiting for review*; outcome `state_reported` with any other workflow state → *Idle*; anything else
  (ai-dev missing or too old, `feature_unknown`, `state_invalid`, exit code 2, output it cannot understand,
  no answer in time, project folder missing, nothing chosen) → *Unknown* with a reason naming the cause.
- **FR-015**: NEO MUST read the state when it starts, every 30 seconds, after the Mac wakes, after the
  project or feature changes, and when the user asks for a refresh. It MUST never run two queries at once.
- **FR-016**: A query not answered within 10 seconds MUST be abandoned and its process stopped; NEO then
  shows *Unknown* with the reason "ai-dev did not respond".
- **FR-017**: NEO MUST NOT run any ai-dev command that changes state; this feature is read-only.

**Presentation and controls**

- **FR-018**: Each of the three states (*Idle*, *Waiting for review*, *Unknown*) MUST have its own face that
  can be told apart without relying on color, legible at the height NEO is drawn.
- **FR-019**: NEO's current state and its feature or reason MUST be available as text in NEO's menu and to
  VoiceOver.
- **FR-020**: Text coming from the project or from ai-dev MUST be shown as plain, single-line text: no
  formatting, links or control characters are interpreted.
- **FR-021**: A secondary click on NEO MUST open a menu with: the status text, "Refresh Now", the choice of
  project and feature, and "Quit NEO".
- **FR-022**: From NEO's menu, the user MUST be able to choose the project folder with the system's folder
  picker and type the feature id to observe (for example `004-login`). An empty id counts as nothing chosen.
  The choice MUST persist across restarts in NEO's own preferences and MUST never be written to the project.
- **FR-023**: NEO MUST NOT use the network and MUST NOT ask for microphone, screen recording, accessibility
  or automation permissions.
- **FR-024**: Every user-facing string MUST be defined in a localizable form, with an English and a
  Spanish text, in this feature; NEO follows the user's language preferences. Values that come from
  ai-dev or the user are inserted verbatim, never translated.

### Key Entities

- **Observation target**: the project folder and the feature id NEO observes; chosen by the user; stored in
  NEO's preferences.
- **ai-dev installation**: where the ai-dev executable was found and which version it reports.
- **NEO state**: one of *Idle*, *Waiting for review* or *Unknown* in this feature, with a short reason or the
  feature it refers to.
- **Placement**: the display NEO is on and its form there (attached to the notch, or pill).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On a MacBook with a notch, NEO is visible and attached to the notch within 2 seconds of
  starting, and stays visible in 100% of checks across 3 Spaces, 2 full-screen apps and with the menu bar
  set to hide automatically.
- **SC-002**: Across 10 display changes (connect, disconnect, lid closed and opened, scaling changed), NEO is
  fully visible on the expected display within 2 seconds every time; 0 cases off-screen or on the wrong
  display.
- **SC-003**: Of 20 clicks on menu bar items, status items and windows next to NEO, 100% reach their target;
  NEO never becomes the active app.
- **SC-004**: For a sample project with one feature in each of the seven workflow states plus one
  `feature_unknown` and one `state_invalid` case (9 cases), NEO's state matches what ai-dev reports by hand in
  9 of 9 cases.
- **SC-005**: After `ai-dev workflow approve` moves the observed feature from `implemented` to `approved`, NEO
  changes from *Waiting for review* to *Idle* within 30 seconds, or within 2 seconds after "Refresh Now"
  chosen while no query is running.
- **SC-006**: With ai-dev missing, or older than v0.4.0, NEO shows *Unknown* with a reason naming the cause
  within 5 seconds of starting.
- **SC-007**: Over a full test session, 0 files of the observed project are created, modified or deleted
  (checked by comparing the project before and after), and NEO starts no shell.
- **SC-008**: Looking at grayscale screenshots, the owner names each of the three faces correctly without
  help.

## Assumptions

- The prototype is the first increment of the product, not throwaway code: what it builds (the window,
  finding and calling ai-dev) is reused by the MVP. Its scope stays limited to ANP-7 and the macOS half of
  ANP-9.
- *Waiting for review* means the feature is in `implemented`, the only workflow state whose next step is a
  human approval. The full priority map of nine states is decided in ANP-21.
- Reading every 30 seconds matches the polling fallback of ANP-18; changes within a second come with
  `ai-dev watch` in ANP-18.
- NEO's faces are static in this feature: no animation (ANP-12) and no final art (ANP-11).
- Supported systems: macOS 14 or later on Apple Silicon and Intel (ANP-29). Validation uses the hardware the
  owner has: a MacBook with a notch and an external display without one.
- ai-dev v0.4.0 or later must be installed for the positive scenarios; it is not installed on the
  development Mac yet.
- Out of scope: the Linux pill (ANP-8), measuring idle consumption (ANP-10), the bubble and panel (ANP-22),
  registering several projects (ANP-20), `ai-dev watch` (ANP-18), notifications (ANP-23), every action that
  changes state (ANP-24, ANP-25), signing and distribution (ANP-29), and the rest of internationalization
  (ANP-33) beyond the English and Spanish texts of this feature's own strings.

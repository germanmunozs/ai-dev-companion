# Feature Specification: Live Updates with `ai-dev watch` and a Manual ai-dev Path (macOS)

**Feature Branch**: `feature/002-watch-manual-path`

**Feature ID**: `002`

**Jira**: ANP-18 (`ai-dev watch` client with polling fallback) and the rest of ANP-15 (a manual ai-dev path,
and knowing whether the installed ai-dev can watch), both in epic ANP-3. ANP-15's automatic search and
version check were delivered by spec 001 (FR-012, FR-013). Only macOS is in scope.

**Created**: 2026-12-06

**Status**: Approved for planning on 2026-12-06

**Input**: The owner asked to start spec 002 ("Empecemos la spec 002", 2026-12-06) and chose its scope,
ANP-18 plus the rest of ANP-15, from the options offered ("ANP-18 + ANP-15 (Recommended)"). This is a
declared, unauthenticated assertion.

## Clarifications

### Session 2026-12-06

- **Scope.** The owner chose ANP-18 + ANP-15 for this spec on 2026-12-06. ANP-10 (measuring idle
  consumption) and packaging stay outside it, in the v0.1.0 release plan. This is a declared,
  unauthenticated assertion.
- **Contract facts that shaped this specification** (`~/Developer/ai-dev/specs/015-watch/contracts/watch.md`,
  `ai-dev.watch/v1`):
  - `ai-dev watch --format json` prints one event per line. The first is `snapshot` with `seq` 1, or only
    `watch_stopped` with `watch_unavailable`. `seq` grows by 1 per event.
  - `--feature <id>` limits feature events to the named feature; the snapshot then lists only it, and a feature
    that does not exist appears with `feature_unknown`.
  - A feature's `state` member, in the snapshot and in `workflow_state_changed`, is the exact object
    `ai-dev workflow state --format json <id>` prints, so spec 001's mapping applies to it unchanged.
  - `workflow_state_changed` carries `human_gate`, non-null only for a recorded human decision.
  - `resync_required` is always followed by a `snapshot`; `watch_stopped` is the last event; `heartbeat`
    arrives every 15 seconds by default.
  - Exit codes: 0 after a signal, 1 for `watch_unavailable` or `project_gone`, 2 for a usage error (no event)
    or an internal failure.
  - Clients must ignore members and event types they do not know.
  - Every version NEO accepts (v0.4.0 or later) shipped `watch`; `ai-dev watch --help` succeeding is the
    documented support probe (CLAUDE.md §4).
- Q1: With live updates NEO can see a recorded human approval (`workflow_state_changed` to `approved` with a
  `human_gate` whose `decision` is `approval`, CLAUDE.md rule 3.4). What does NEO show then? → A: **Idle, as
  today.** The three faces of spec 001 stay; *Celebrating* and how long it lasts come with the nine-state map
  of ANP-21. Option rejected: a temporary *Celebrating* face in this feature. The owner chose it on
  2026-12-06 ("Idle, como hoy"). This is a declared, unauthenticated assertion.
- Q2: A manual ai-dev path is set but the file is missing, not executable or older than v0.4.0. What does NEO
  do? → A: **Unknown with a reason naming the path**; NEO never runs another ai-dev in its place, and the menu
  offers going back to the automatic search. Option rejected: falling back to the automatic search. The owner
  chose it on 2026-12-06 ("Unknown con motivo"). This is a declared, unauthenticated assertion.
- Q3: How is ANP-15's "enlace a instalar o actualizar" offered, given NEO uses no network? → A: **A menu item
  opens ai-dev's installation page in the user's browser**, a fixed address built into NEO
  (`https://github.com/germanmunozs/ai-dev#installation-and-requirements`); NEO downloads nothing. Opening
  the browser on the user's click is not network traffic of NEO. Options rejected: a text line only, and both.
  The owner chose it on 2026-12-06 ("Abre la página de ai-dev"). This is a declared, unauthenticated
  assertion.
- **Approval.** The owner approved this specification as written on 2026-12-06 ("Sí, apruebo"), answering
  whether to approve spec 002 and go on to `/speckit-plan`. This is a declared, unauthenticated assertion.
- **Analysis remediation.** After the first `/speckit-analyze` pass, the owner approved on 2026-12-06 all
  twelve proposed edits, including three new rules ("Sí, aplícalas"):
  - (H2) leaving live updates reads the state at once (FR-008, US2 scenarios 1 and 4);
  - (M1) a successful 30-second read lifts the "not retried" rule (FR-010 and the project-folder edge case);
  - (M4) no child of NEO (live process, state read, version read or probe) survives quitting (FR-011).

  The same approval covers the clarified wording of US3 scenario 3, FR-014, FR-015 and FR-016. This is a
  declared, unauthenticated assertion.
- **Second analysis remediation.** After the second `/speckit-analyze` pass, the owner approved six more
  edits on 2026-12-06 ("Sí, aplícalas"). The rule of M1 now needs a valid ai-dev report, so an id ai-dev
  rejects is never restarted every 30 seconds (FR-010). The other edits fix tests and contracts only. This
  is a declared, unauthenticated assertion.

### Session 2026-12-07

- **A rejected id is not retried by a poll.** During M12 the real ai-dev v0.5.2 rejected the id `..` for
  `watch` (usage error, exit 2) but answered `workflow state -- ..` with a valid `feature_unknown` report, so
  the rule above restarted the live process every 30 seconds. The owner chose option A on 2026-12-07 ("Sí,
  aplica la A"): only `project_gone` is lifted by a 30-second read that returns a valid report; a usage
  error is lifted only by a change of project, feature or ai-dev in use, or a wake (FR-010). This is a
  declared, unauthenticated assertion.
- **A `seq` gap restarts the live process (code review G9).** The review found that after a gap NEO waited
  for a snapshot ai-dev might never send, while the menu said "Live updates: on" and no 30-second reads ran.
  The owner approved the fix on 2026-12-07 ("Sí, arregla los 6"): a `snapshot` that skips numbers is
  applied as it comes; any other gap, or a repeat, is a failure of the live process (FR-004, FR-008). This
  is a declared, unauthenticated assertion.
- **Mode lines are not cut in the menu (M17).** Two Spanish mode lines are longer than the menu's 60
  characters ("…detenida para esta feature; consulta cada 30 s", 68; "Este ai-dev no tiene actualización en
  vivo; consulta cada 30 s", 62) and lost their end. The owner chose option A on 2026-12-07 ("Opción A"):
  NEO's own text of the mode line is never cut; only ai-dev's detail and remedy are cut so the line fits 60
  characters, keeping at least 20 of them (contracts/ui-surface.md). This is a declared, unauthenticated
  assertion.
- **A read that finds the ai-dev unusable restarts live updates.** During M13 the manual copy was deleted
  while its `watch` process kept running: "Refresh Now" showed *Unknown* naming the path, but the menu still
  said "set by hand" with the version and "Live updates: on". The owner chose option A on 2026-12-07 ("Sí,
  aplica la A"): a read that finds the ai-dev not found, the manual path unusable, or the version unreadable
  or too old, while live updates are on, starting or restarting, restarts them; the restart meets the same
  failure, stops the old process and turns live updates off (FR-011). This is a declared, unauthenticated
  assertion.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - NEO reacts at once to a change (Priority: P1)

A developer observes a feature with NEO. When the feature's workflow state changes, for example when an
implementation finishes and the feature reaches `implemented`, NEO changes face within 2 seconds, without
the developer asking for a refresh and without waiting for a 30-second cycle.

**Why this priority**: It is ANP-18's goal ("enterarme en menos de 2 s cuando un feature me necesita") and
the main improvement over spec 001.

**Independent Test**: With ai-dev v0.4.0 or later and a sample project, point NEO at a feature in `tasked`;
move it to `implemented` and then to `approved` with ai-dev; time how long NEO takes to change face each
time.

**Acceptance Scenarios**:

1. **Given** NEO observes a feature through ai-dev's live updates, **When** the feature moves to
   `implemented`, **Then** NEO shows *Waiting for review* within 2 seconds.
2. **Given** NEO shows *Waiting for review*, **When** `ai-dev workflow approve` moves the feature to
   `approved`, **Then** NEO shows *Idle* within 2 seconds, whether or not the change carries a recorded human approval
   (Q1).
3. **Given** NEO observes a feature through live updates, **When** the feature's record becomes invalid or
   the feature is deleted, **Then** NEO shows *Unknown* with the reason within 2 seconds.
4. **Given** live updates are running, **When** something changes in the project that does not affect the
   observed feature's workflow state (another feature, artifacts, the next step, agents, environment),
   **Then** NEO's face and status text do not change.
5. **Given** any of the scenarios above, **Then** no file of the project is created, modified or deleted,
   and NEO watches no file itself: every change comes from ai-dev.

---

### User Story 2 - NEO keeps working when live updates fail (Priority: P1)

The live connection to ai-dev can end: ai-dev crashes, is killed, the system cannot provide file watching, or
the output cannot be understood. NEO keeps showing the right state anyway, by reading it every 30 seconds as
in spec 001, and goes back to live updates when they work again.

**Why this priority**: ANP-18 requires the polling fallback and the relaunch with exponential backoff; a
NEO that freezes on a stale face is worse than a slow one.

**Independent Test**: With the fake ai-dev, make the live process exit, stop with `watch_unavailable`, skip a
`seq`, ask for a resync, or print garbage; check NEO's face, its status text and the processes it starts.

**Acceptance Scenarios**:

1. **Given** live updates are running, **When** the live process ends unexpectedly, **Then** NEO reads the
   state at once and then every 30 seconds while it is down, and starts the live process again after
   waiting longer each time (1, 2, 4… seconds, up to 5 minutes).
2. **Given** ai-dev reports that it cannot watch this project (`watch_unavailable`), **When** that happens,
   **Then** NEO reads the state every 30 seconds and its menu says live updates are unavailable, with
   ai-dev's detail shown verbatim.
3. **Given** live updates are running, **When** ai-dev asks for a resync, **Then** NEO discards what it
   knew and takes its state from the next snapshot; **When** an event number is skipped or repeated (other
   than by a newer snapshot), **Then** NEO restarts the live process and reads the state at once.
4. **Given** live updates are running, **When** ai-dev prints a line NEO cannot understand, or an event of
   another schema version, **Then** NEO stops that live process, reads the state at once, shows *Unknown*
   only if that reading fails, and falls back as in scenario 1.
5. **Given** live updates are running, **When** no event arrives for 45 seconds, **Then** NEO treats the
   live process as stalled, stops it and falls back as in scenario 1.
6. **Given** the live process was restarted after a failure, **When** it runs normally again for 60 seconds,
   **Then** the next failure waits 1 second again.

---

### User Story 3 - Choose which ai-dev NEO uses (Priority: P2)

A developer whose ai-dev is installed somewhere NEO does not search (a directory only their shell adds, a
build of their own) sets its path in NEO, and NEO uses that executable from then on.

**Why this priority**: It completes ANP-15 ("permite fijar una ruta manual") and closes the gap spec 001
left for directories only the shell adds (spec 001 FR-012).

**Independent Test**: Install the fake ai-dev in a directory outside NEO's search list; set it as the manual
path from NEO's menu; check that NEO reads the state with it; then clear the manual path and check that NEO
goes back to the automatic search.

**Acceptance Scenarios**:

1. **Given** NEO's menu, **When** the user chooses to set the ai-dev path, **Then** the system's file picker
   opens, and the chosen file is stored in NEO's preferences and used for every later ai-dev command.
2. **Given** a manual path is set, **When** NEO starts again, **Then** it uses the same path.
3. **Given** a manual path is set, **When** the file there is missing, is not an executable or reports a
   version below v0.4.0, **Then** NEO shows *Unknown* with the cause (missing or not executable: a reason naming the path; too
   old: spec 001's reason with the version found), the menu's ai-dev line names the path and says it was set
   by hand, NEO runs no
   other ai-dev, and its menu offers going back to the automatic search (Q2).
4. **Given** a manual path is set, **When** the user chooses to use the automatic search again, **Then** the
   manual path is forgotten and NEO searches as in spec 001.
5. **Given** NEO's menu, **When** the user opens it, **Then** it shows which ai-dev NEO uses (its path and
   version) and whether it was found automatically or set by hand.

---

### User Story 4 - Know what is missing and how to fix it (Priority: P3)

When ai-dev is missing, too old or cannot watch, the developer reads in NEO's menu what is wrong and what to
do: install, update, or set the path by hand.

**Why this priority**: ANP-15 asks for "estado Desconocida con enlace a instalar o actualizar"; the
*Unknown* reasons already exist (spec 001), the guidance is new.

**Independent Test**: Start NEO with no ai-dev, with a version below v0.4.0, and with a version that answers
`watch --help` with a failure; read the menu each time.

**Acceptance Scenarios**:

1. **Given** ai-dev is not found, **When** the user opens NEO's menu, **Then** it shows the reason and an item
   that opens ai-dev's installation page in the user's browser (Q3).
2. **Given** an ai-dev older than v0.4.0, **When** the user opens NEO's menu, **Then** it shows the version
   found, the minimum version, and the same guidance as scenario 1.
3. **Given** an ai-dev whose `watch --help` fails, **When** NEO starts, **Then** NEO reads the state every 30
   seconds and the menu says live updates are not available with this ai-dev.

---

### Edge Cases

- The observed feature does not exist: the snapshot reports it as `feature_unknown`; NEO shows *Unknown*
  with spec 001's reason. If the feature is created later, the change arrives live.
- A feature id ai-dev rejects as structurally invalid (spaces, `..`): `watch` exits with a usage error and no
  event; NEO reads the state every 30 seconds and shows what the read reports, as in spec 001. It does not
  restart the live process for the same id, since the same id fails the same way.
- The project folder is deleted or moved while live: ai-dev stops with `project_gone`; NEO shows *Unknown*
  with spec 001's "project folder not found" reason and does not restart the live process until the
  project or feature changes or the folder exists again.
- The user changes the project or feature: NEO stops the current live process and starts one for the new
  target; events of the old process are never applied to the new target.
- The Mac sleeps and wakes: NEO reads the state at once (spec 001) and restarts the live process if it ended.
- ai-dev is updated or replaced while live: the version is read again (spec 001) and the live process
  restarted with the new executable.
- Very long lines or a flood of events: a line over 1 MB is treated as output NEO cannot understand
  (spec 001's output limit); NEO never applies a partial line.
- NEO quits: the live process is stopped; no ai-dev process started by NEO remains.
- An event names a feature other than the observed one: ignored.
- `workflow_state_changed` to `approved` without `human_gate` (manual edit, `git checkout`): treated like
  any other state change, never as an approval.

## Requirements *(mandatory)*

### Functional Requirements

**Live updates (ANP-18)**

- **FR-001**: When the ai-dev in use supports watching (FR-012), NEO MUST keep exactly one
  `ai-dev watch --format json` process running for the observed project, limited to the observed feature,
  run in the project's folder without a shell, with the feature id passed as a single argument value
  (spec 001 FR-011).
- **FR-002**: NEO MUST accept an event only if it is one complete line, a JSON object with
  `schema_version` `ai-dev.watch/v1`. Any other line ends the live process as a failure (FR-008). Members
  and event types NEO does not know MUST be ignored.
- **FR-003**: NEO MUST take the observed feature's state from the first `snapshot` and from each later
  `snapshot`, and update it from `workflow_state_changed`, `feature_added` and `feature_removed` for that
  feature. The `state` object MUST be mapped exactly as spec 001 FR-014 maps `workflow state` output;
  `feature_removed` and a feature reported as `feature_unknown` map to *Unknown* with spec 001's
  "does not exist" reason. All other event types change nothing NEO shows in this feature.
- **FR-004**: The first event MUST be `snapshot` with `seq` 1, and each later event MUST have the previous
  `seq` plus 1. `resync_required` MUST make NEO discard the feature state it learned live and wait for the
  next `snapshot`; until it arrives, NEO keeps showing the last state. A `snapshot` that skips `seq` numbers
  MUST be applied as it comes; any other gap, or a repeat, MUST be treated as a failure of the live process
  (FR-008): NEO stops it, reads the state at once and restarts after the backoff.
- **FR-005**: A `workflow_state_changed` to `approved` MUST map to *Idle* like any other `approved` state,
  with or without `human_gate` (Q1). NEO MUST NOT show or claim an approval in this feature.
- **FR-006**: An observed change MUST be shown within 2 seconds of ai-dev printing the event.
- **FR-007**: While live updates run, NEO MUST NOT also read the state every 30 seconds. "Refresh Now", the
  change of project or feature, and waking from sleep still read the state once (spec 001 FR-015), and
  never two reads at once.
- **FR-008**: When the live process ends for any reason other than NEO stopping it, prints a line NEO
  rejects (FR-002), or sends no event for 45 seconds, NEO MUST stop it if needed, read the state once at
  once (so the face never rests on a live state that was not confirmed) and then every 30 seconds as in
  spec 001, and start it again after 1 second, doubling the wait after each failure up to 5
  minutes. A live process that has run for 60 seconds without failing resets the wait to 1 second.
- **FR-009**: `watch_stopped` with `watch_unavailable` MUST switch NEO to reading every 30 seconds, show in
  the menu that live updates are unavailable with ai-dev's `detail` and `remedy` verbatim as plain text, and
  retry the live process only after the backoff of FR-008.
- **FR-010**: `watch_stopped` with `project_gone`, and a usage error (exit code 2 with no event), MUST NOT be
  retried for the same project and feature; NEO reads every 30 seconds until the project or feature changes,
  the ai-dev in use changes, or the Mac wakes. After `project_gone` only, a 30-second read of the state that
  returns a valid ai-dev report again (for example, the folder exists again) also lifts the rule; after a
  usage error it does not, because `workflow state` can accept an id `watch` rejects (`..`).
- **FR-011**: NEO MUST stop the live process when the project, the feature or the ai-dev in use changes, and
  when NEO quits, and MUST never apply an event from a process it has stopped. No process started by NEO (live
  processes, state reads, version reads and the watch probe) may remain after it quits. When a read of the
  state finds the ai-dev in use missing, unusable, too old or with an unreadable version while live updates are
  on, starting or restarting, NEO MUST restart them, so the process of that ai-dev stops and the menu shows
  the ai-dev as it is now.

**ai-dev in use (ANP-15)**

- **FR-012**: NEO MUST know whether the ai-dev in use supports watching, by checking once per executable
  (path, size and modification date, as spec 001 does for the version) that `ai-dev watch --help` succeeds.
  If it does not, NEO MUST read every 30 seconds and say so in the menu.
- **FR-013**: From NEO's menu, the user MUST be able to choose an executable file as the ai-dev path with
  the system's file picker, and to go back to the automatic search. The choice MUST persist in NEO's own
  preferences and MUST never be written to a project.
- **FR-014**: When a manual path is set, NEO MUST use exactly that file for every ai-dev command, check its
  version as spec 001 FR-013 does, and treat a missing, non-executable or too-old file as *Unknown* with its
  cause: a missing or non-executable file gets a reason naming the path; a too-old file gets spec 001's
  reason with the version found. The path is always shown in the ai-dev line (FR-015). It MUST NOT run any other ai-dev in its place (Q2).
- **FR-015**: NEO's menu MUST show the ai-dev in use: its path, its version, whether it was found
  automatically or set by hand, and whether live updates are on, starting, restarting, unavailable, not available with this
  ai-dev, stopped for this feature, or off.
- **FR-016**: When ai-dev is missing, too old, its version cannot be read, the manual path cannot be used,
  or the ai-dev in use has no live updates, NEO's menu MUST offer an item that opens ai-dev's
  installation page, a fixed address built into NEO, in the user's default browser (Q3). NEO MUST NOT
  download, install or update anything itself, and MUST NOT build that address from project or ai-dev text.

**Unchanged rules**

- **FR-017**: Spec 001's rules keep applying: no shell, no ai-dev file read or watched by NEO, read-only
  ai-dev commands only, project and ai-dev text shown as plain single-line text, no network traffic of its own
  (opening the fixed page of FR-016 in the browser on the user's click is not), no extra permissions, every new user-facing string in English and Spanish.

### Key Entities

- **ai-dev in use**: the executable NEO runs, how it was chosen (automatic search or manual path), its
  version, and whether it supports watching.
- **Live session**: one watch process for one project and feature, its last `seq`, whether it has received a
  snapshot, and its current backoff.
- **Update mode**: live, restarting, unavailable (with ai-dev's detail), off for this ai-dev, or not retried
  for this target; shown in the menu.
- **Manual ai-dev path**: an optional file path in NEO's preferences.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Over 10 workflow state changes of the observed feature, NEO shows the new state within 2
  seconds in 10 of 10.
- **SC-002**: Over 20 changes that do not affect the observed feature's state (other features, artifacts,
  agents, environment), NEO's face and status text change 0 times.
- **SC-003**: For each failure case (process exit, `watch_unavailable`, `project_gone`, usage error, `seq`
  gap, `resync_required`, unreadable line, other schema version, 45 s without events), NEO's state stays
  correct, it falls back to 30-second reads, and the restarts follow FR-008 and FR-010: 9 of 9 cases.
- **SC-004**: With a manual path to an ai-dev outside every automatic location, NEO reads the state with it,
  keeps it after a restart, and goes back to the automatic search when asked: 3 of 3 checks.
- **SC-005**: After quitting NEO, 0 ai-dev processes started by NEO remain, checked after each of 10
  start-and-quit cycles with live updates running.
- **SC-006**: Over a full test session with live updates, 0 files of the observed project are created,
  modified or deleted, and NEO starts no shell and watches no file itself.
- **SC-007**: While nothing changes, NEO starts no ai-dev process in 5 minutes other than the one live
  process.

## Assumptions

- One project and one feature, as in spec 001; one live process per registered project (ANP-27) comes with
  multiple projects.
- Every ai-dev that passes spec 001's version check (v0.4.0 or later) shipped `watch`; FR-012 still checks,
  because the contract makes `watch --help` the support probe and a build may lack it.
- The face mapping of spec 001 stays: *Waiting for review* for `implemented`, *Idle* for the other states,
  *Unknown* otherwise; the full priority map of nine states is ANP-21.
- The 45-second stall limit is three times ai-dev's default heartbeat (15 s); NEO uses ai-dev's default
  timing options.
- The backoff limits (1 s to 5 minutes, reset after 60 s of normal running) are NEO's choice; ANP-18 asks only
  for an exponential backoff.
- Measuring idle consumption with live updates running is ANP-10, outside this feature.
- Out of scope: ANP-10, packaging and release, the panel and bubble (ANP-22), several projects (ANP-20,
  ANP-27), notifications (ANP-23), actions (ANP-24, ANP-25), Linux (ANP-8), and the events this feature does
  not use (artifacts, next step, agents, environment).

# CLAUDE.md — ai-dev Companion (NEO)

Guidance for Claude Code in this repository. Read it fully before any change.
The user's global instructions (`~/.claude/CLAUDE.md`) still apply; this file adds the project's rules.

## 1. What this project is

**NEO** is a small robot mascot that lives in the macOS notch (a black pill at the top of the screen on
displays without one) and shows, at a glance, the state of the projects driven by the **ai-dev** CLI:
features waiting for review, agents running or failing, next recommended SDD step, environment health.

- **First target: macOS** (Swift, AppKit + SwiftUI, macOS 14+, Apple Silicon and Intel).
- **Later: Linux** (Python + PyGObject + GTK4 + gtk4-layer-shell). Not started; do not scaffold it until asked.
- NEO is a **client** of ai-dev. It never owns workflow state; ai-dev does.

## 2. Sources of truth

| Topic | Source | Notes |
|---|---|---|
| Scope, priorities, acceptance criteria | Jira project **ANP** — `https://germanmunoz.atlassian.net/jira/software/projects/ANP/boards/35/backlog` | **Wins over any other document.** Read the ticket before working on it. |
| ai-dev CLI behavior and JSON contracts | `~/Developer/ai-dev` (`docs/commands.md`, `docs/features/*.md`, `specs/*/contracts/`) | Read the contract; never guess a field, outcome or exit code. |
| `ai-dev watch` event contract | `~/Developer/ai-dev/specs/015-watch/contracts/watch.md` (`ai-dev.watch/v1`) | Jira tickets call it "013-watch"; it shipped as **015** in ai-dev **v0.4.0**. |
| Normative decisions of this repo | `specs/<NNN>-<slug>/` and `.specify/memory/constitution.md` (Spec Kit) | First spec: `specs/001-notch-prototype/` (approved). Constitution v1.0.0 ratified (§9). |
| Superseded | `~/Developer/PRD-v0.2.md` | Older draft (simulated events, 7 states, sprites, free roaming, Jira key `AIDC`). **Do not use it** unless the user says so. |

If a Jira ticket contradicts the ai-dev contract, **stop and tell the user**; do not silently pick one.

## 3. Non-negotiable rules

These come from the ANP acceptance criteria and ai-dev's constitution (human authority). A change that
breaks one of them is wrong even if tests pass.

1. **ai-dev is the only door to ai-dev state.** The app never reads, parses, watches or writes
   `specs/*/workflow-state.json`, `.ai-dev/*.json` or any other ai-dev file. Every query or action goes
   through `ai-dev … --format json`. Changes arrive through `ai-dev watch`, never through file watching.
2. **No shell, ever.** Run ai-dev with `Foundation.Process`, an **absolute executable path** and an exact
   `arguments` array. Never `/bin/sh -c`, `zsh -c`, `env`, `osascript` or string-built command lines.
   Text from a project (feature ids, reasons, paths) is passed only as a separate argv element.
3. **Human authority.** No action that changes state (`agent run`, `workflow approve`, `workflow abandon`)
   happens without a confirmation dialog that shows the **exact command** and requires an explicit
   Confirm: its button or its shortcut ⌘Return, never Return alone (spec 008).
   Approve/Abandon exist **only inside the panel**, on its Now tab: never in notifications, global shortcuts,
   menus or automation (gate G5). The app never records or claims an approval on the user's behalf.
4. **Finishing is not approving.** `agent_succeeded` → *Satisfied*. Only a recorded human approval →
   *Celebrating*: a `watch` `workflow_state_changed` with `to: "approved"` **and** a non-null `human_gate`
   whose `decision` is `"approval"`, or a `transition_applied` to `approved` returned by an
   `ai-dev workflow approve` launched from NEO. A change to `approved` without `human_gate` (a manual
   edit) does not celebrate. A `git checkout` that restores a record with its approval entry does get a
   `human_gate` from `watch`, and NEO accepts it as a recorded approval (owner's decision of 2026-12-19,
   spec 004 *Clarifications*).
5. **Fail closed to Unknown.** Missing binary, version below v0.4.0, unrecognized `schema_version`,
   undecodable output or exit code 2 → state **Unknown** with a clear reason. Never assume success.
   Within `ai-dev.watch/v1`, ignore unknown members and event types (the contract allows additions).
6. **Project text is untrusted.** Escape or render as plain text anything coming from a project or from
   ai-dev before showing it. Never build attributed strings, Markdown or URLs from it without validation.
7. **App data stays in the app.** Registered projects, approver id, terminal/editor choices and every
   preference live in the app's own storage (`UserDefaults` / Application Support), never in ai-dev files.
8. **Public APIs only** (AppKit/SwiftUI/Foundation). No private frameworks, no `dlsym`, no window-server hacks.
   One exception, approved by the owner on 2026-12-21 ("Permitir esa API", spec 006): the public Carbon function
   `RegisterEventHotKey`, only for the panel's global shortcut and only in `Views/PanelHotKey.swift` (gate G8, A6).
9. **Minimal permissions.** No microphone, screen recording, Accessibility (AX) or Automation permission.
   The only permission NEO asks for is macOS's notifications, and only when the user turns them on in NEO's menu
   (spec 007). A notification never has a button or a text field (gate G5).
   No network traffic except the future, user-approved update check (ANP-31).
10. **Show ai-dev messages verbatim.** Do not translate, reword or "fix" text that ai-dev returns.

## 4. ai-dev integration facts

- **Minimum version: v0.4.0** (first with `watch`). Latest release: v0.8.0; v0.7.0 is installed on the
  development Mac. Fixtures: `fixtures/ai-dev/v0.5.2/` and `fixtures/ai-dev/v0.7.0/`. Version comes from
  `ai-dev version --format json`; `ai-dev watch --help` succeeding is the documented support probe.
- **Locating the binary:** GUI apps launched from Finder do **not** inherit the shell `PATH`. Search the
  process `PATH`, then `~/.local/bin`, then `/opt/homebrew/bin` and `/usr/local/bin`, and allow a manual path
  in preferences (ANP-15). Resolve to an absolute path once and reuse it. ai-dev looks for the agents and
  Spec Kit in the `PATH` it receives, so NEO adds those three folders to the end of the child's `PATH`
  (spec 006 FR-026).
- **Exit codes (uniform):** `0` positive result · `1` negative domain result (refusal, not ready, agent
  failure, invalid state) — still valid JSON to interpret · `2` usage error or internal failure → Unknown.
- **Read-only commands:** `workflow state|next|guide <feature>`, `doctor`, `setup show`, `agents`,
  `agent select <role>`, `version`, `watch`.
- **`setup show` reasons** are `{code, value}` objects, with `value` optional. ai-dev's contract does not
  document that JSON shape (`specs/005-adapter-fixtures/research.md` F3).
- **State-changing commands (confirmation required):** `agent run <agent> [instruction]`,
  `workflow approve --approver ID [--reason T] <feature> <target>`,
  `workflow abandon --approver ID --reason T <feature> abandoned`.
  - Exit 2 from `approve` or `abandon` means **outcome unknown**: the decision may have been committed. An
    unreadable answer is no proof either. Read the state again; never claim "applied" or "not applied".
- **Workflow states:** `draft → specified → planned → tasked → implemented → approved`, plus `abandoned`
  from any non-terminal state. `approved` and `abandoned` are terminal. No `workflow-state.json` ⇒ `draft`.
- **`ai-dev watch --format json`** (NDJSON, one object per line, `schema_version: "ai-dev.watch/v1"`):
  - First event is `snapshot` with `seq: 1` (or only `watch_stopped` with `watch_unavailable`).
  - `seq` increases by 1 per event. **A gap, or `resync_required`, means: discard local state and apply the
    next `snapshot`.**
  - Events: `snapshot`, `feature_added`, `feature_removed`, `workflow_state_changed`, `artifacts_changed`,
    `next_step_changed`, `agents_config_changed`, `environment_changed`, `heartbeat`, `resync_required`,
    `watch_stopped` (`signal` | `project_gone` | `watch_unavailable` | `internal_error`).
  - NEO runs it without `--feature`: one process per project, whose snapshot has every feature, the
    `setup show` object and the `doctor` object (spec 006). It is the only way to list features.
  - `ai-dev watch --once --format json` prints the same snapshot and exits. It is the read NEO polls with.
  - If the process dies: relaunch with exponential backoff. If watching is unavailable: poll with
    `watch --once` every 30 s (ANP-18). One `watch` process per registered project (ANP-27).
- **What NEO runs today:** `version`, `watch --help`, `watch` with and without `--once`, and
  `workflow guide <feature>`, this last one only while the panel shows the Now tab. After a Confirm, and once for
  each, `workflow approve` or `workflow abandon` (spec 008).
- **The only other program NEO runs is git**, for one reading: `git config --null --get user.email` in the project's
  folder, when it is about to show an approver that is not saved. By absolute path and without a shell, but never
  Apple's launcher in `/usr/bin`, which can offer to install the developer tools (spec 008 research H7).

## 5. NEO's nine states

UI names are Spanish in the tickets; code identifiers are English. Priority, highest first (ANP-21):

| Priority | Code (`NEOState`) | Jira name | Known triggers (from tickets) |
|---|---|---|---|
| 1 | `worried` | Preocupada | `agent_failed`, `execution_failed` (ANP-24) |
| 2 | `awaitingReview` | Esperando revisión | any feature of the project is `implemented` (ANP-9, spec 006) |
| 3 | `suggesting` | Sugerente | `workflow next` → `step_recommended` in `draft`…`tasked`, chosen feature only (specs 004, 006) |
| 4 | `working` | Trabajando | an `agent run` launched from NEO is running (ANP-24) |
| 5 | `unwell` | Indispuesta | a counting `doctor` check fails, or `environment_changed` (spec 004) |
| 6 | `satisfied` | Satisfecha | `agent_succeeded` (ANP-24) |
| 7 | `celebrating` | Celebración | recorded human approval, see rule 3.4 (ANP-21) |
| 8 | `idle` | Reposo | nothing needs attention |
| — | `unknown` | Desconocida | state cannot be read, see rule 3.5 |

The states cover **every feature of the project** (spec 006 FR-004). Desconocida has two places: a project that
cannot be read wins over everything; one unreadable feature comes after `awaitingReview` and before
`suggesting`. The status names the chosen feature if it is among the ones that cause it, otherwise the first in
ai-dev's order, and says how many others there are.

The engine is a **pure function** (`inputs → NEOState + reason`) tested against the shared fixtures.
Triggers are decided in `specs/004-state-engine/spec.md` (*Clarifications*, owner's decisions of
2026-12-18) and `specs/006-bubble-panel/spec.md` (2026-12-21). `claude-integration` or `codex-integration` failing alone does not count while the other
passes. Preocupada, Trabajando and Satisfecha are decided by the engine only; the app gives no agent-run
input until ANP-24. Do not invent new triggers: ask, and record the decision in a spec.

## 6. Architecture (macOS)

```
macOS app target (NEO.app)          MVVM (ADR-007): views, ViewModels, observation service, composition root
  └── NEOKit (local Swift package)
        ├── NEOCore      pure domain: NEOState, priority map, state engine, layout, notification rules. No I/O.
        └── AIDevClient  binary locator, process runner (argv only), JSON decoding,
                         watch client (NDJSON, seq/resync, backoff), polling fallback
```

- Dependencies point inward: app → `AIDevClient` → `NEOCore`. `NEOCore` imports only Foundation.
- **MVVM in the app target** ([ADR-007](docs/architecture/adr-007-mvvm-app-architecture.md), accepted
  2026-12-08, epic ANP-38). Rule: **View → ViewModel → Model**, nothing points outward.
  - **Model:** `NEOCore`, `AIDevClient`, and in the app the observation service (`StatusRefresher`, no
    presentation state; publishes a snapshot) and the preferences behind a protocol. No AppKit, no SwiftUI.
  - **ViewModel:** `@MainActor @Observable` classes in the app target (`NEOViewModel`, `MenuViewModel`,
    `BubbleViewModel`, `PanelViewModel`, `ShortcutViewModel`, `NotificationsViewModel`, `DecisionViewModel`,
    `ApproverViewModel`)
    plus presentation helpers (`StatusText`). User actions are *intents* (methods). Never import AppKit or
    SwiftUI. A state-changing action's confirmation is decided here, never in a view (§3 rule 3).
  - **View:** SwiftUI views and the AppKit bridge (`NEOHostingView`, `NotchWindowController`,
    `NotchPanel`, `BubbleWindowController`, `PanelWindow`, `PanelWindowController`, `DialogWindowController`, `PanelHotKey`, `StatusMenu`, `TargetDialogs`, `ScreenReader`,
    `SystemNotifications`, `KeyboardReturn`). Render the ViewModel and send intents;
    never import `AIDevClient`, never call a Model service.
  - **Composition root:** `NEOApp`/`AppDelegate` only create and connect objects; the one declared exception
    to the import rules.
  - System events (wake, display changes) and AppKit-only effects (open a URL, quit, show a dialog) reach
    the Model and ViewModels through small adapters behind protocols, created by the composition root.
  - ViewModels are tested with Swift Testing in `NEOTests` with fake services and adapters; gate G8
    (ANP-44) enforces the import rules.
- **Swift 6 language mode, strict concurrency.** UI on `@MainActor`; process and watch clients are actors;
  events are delivered as `AsyncStream`. No `DispatchQueue` juggling in new code.
- **Notifications** (spec 007): `ReviewWatch`, `AgentRunWatch`, `NotificationSubject` and `Silence` in `NEOCore` hold the
  rules; `NotificationsViewModel` decides what is sent; `SystemNotifications` is the only adapter to macOS. A click
  makes macOS activate NEO, so `KeyboardReturn` gives the keyboard back when the panel closes. `AgentRunWatch` has
  no input until ANP-24.
- **Decisions** (spec 008): `GateCommand` (the exact arguments and the text shown), `GateRun` (what the answer proves) and
  `ApprovalLog` (one celebration per approval) in `NEOCore`; `AIDevClient.run` runs it once and never retries.
  `DecisionViewModel` holds one immutable command from the dialog to the run, and `DecisionService` runs it and reads the
  state again. The approver is the one saved for the project (`ApproverSettings`) or git's (`GitIdentity`);
  `ApproverViewModel` is the menu's dialog for it. `DialogWindowController` shows both dialogs in a non-activating window;
  `PanelViewModel` hides the panel meanwhile.
- **Window:** borderless, non-activating `NSPanel` above the menu bar, `collectionBehavior` including
  `.canJoinAllSpaces`, `.fullScreenAuxiliary`, `.stationary`. Notch geometry from public `NSScreen` APIs
  (`safeAreaInsets`, `auxiliaryTopLeftArea`, `auxiliaryTopRightArea`). NEO sits in a black wing to the
  **right** of the notch (spec 001); without a notch, a centered black pill.
  React to screen changes (`NSApplication.didChangeScreenParametersNotification`).
- **Agent app:** `LSUIElement = YES` (no Dock icon); a menu-bar/right-click menu provides Preferences and Quit.
- **No App Sandbox, Hardened Runtime on.** NEO must execute the user's `ai-dev`, which reads projects and
  launches agents; a sandboxed child cannot do that. Distribution is Developer ID + notarization (ANP-29),
  not the Mac App Store, so this is allowed. Revisit only with a spec.
- **Rendering NEO:** until the design (ANP-11/12) exists, NEO is a **vector placeholder drawn in code**
  (SwiftUI `Canvas`/`Shape`) behind a `NEOFaceRenderer` protocol, so the final art replaces it without
  touching the engine. Animate only on state change or interaction; idle = cheap breathing/blink;
  honor *Reduce Motion*.
- **Performance budget (ANP-10):** idle CPU < 1 %, memory < 150 MB. Measure before claiming it.
- **Accessibility (ANP-32):** every state has a text label and a non-color cue; VoiceOver labels for NEO,
  bubble, panel and actions; full keyboard operation of the panel.
- **i18n (ANP-33):** all UI strings in a String Catalog (`.xcstrings`), English and Spanish.

## 7. Repository layout

Monorepo. Only create a directory when the feature that needs it starts.

```
CLAUDE.md
README.md / README.es.md          public docs, English + Spanish
CHANGELOG.md / CHANGELOG.es.md
.specify/                         Spec Kit (constitution, templates, scripts)
.claude/skills/speckit-*/         Spec Kit skills for Claude Code (generated by `specify init`)
specs/<NNN>-<slug>/               spec.md, plan.md, tasks.md, contracts/, data-model.md
fixtures/ai-dev/                  real ai-dev JSON outputs + watch NDJSON, shared by Swift and Python (ANP-17)
fixtures/fake-ai-dev/             fake `ai-dev` executable for integration tests
macos/
  NEO.xcodeproj                   app target, Info.plist, entitlements, assets, String Catalog
  NEO/                            app sources: views, ViewModels, observation service, composition root (ADR-007)
  NEOKit/                         Swift package: Package.swift, Sources/{NEOCore,AIDevClient}, Tests/
  NEOTests/                       app unit-test bundle (Swift Testing, hosted by NEO.app)
linux/                            later (Python + GTK4)
docs/                             architecture, ADRs, measurements (English + .es.md)
  architecture/                   ADRs from ADR-007 on (ADR-001–006 live in Confluence, space ANP)
```

## 8. Commands

Valid once `macos/` is scaffolded. Run the relevant ones after every code change and report real results.

```bash
swift build --package-path macos/NEOKit
swift test --package-path macos/NEOKit
swift format lint --strict --recursive macos/
swift format --in-place --recursive macos/
xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' build
xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' test
scripts/check-architecture.sh
scripts/test-architecture-gate.sh
```

- `scripts/ci-gates.sh` runs gates G1–G8 in order and stops at the first failure; CI
  (`.github/workflows/ci.yml`, runner `xcode-27`, Xcode 27.2) runs the same script on every pull request
  into `dev` or `main`.
- G5 also says where the decisions may be: only `NEOCore/GateCommand.swift` names `"approve"` and `"abandon"`, only
  `Views/DecisionView.swift` calls `confirm()`, only `AIDevClient/GitIdentity.swift` names git, and nothing names
  `"agent"` until spec 009.
- G8 enforces ADR-007's dependency rule (`specs/003-mvvm-architecture/contracts/architecture.md`):
  every app file is in `App/`, `Model/`, `ViewModels/` or `Views/`; Model and ViewModels import no
  AppKit, SwiftUI or Cocoa; views import no `AIDevClient` and name no Model service type; NEOCore
  imports only Foundation; only `Views/PanelHotKey.swift` imports Carbon; only
  `Views/SystemNotifications.swift` imports UserNotifications (A7). `test-architecture-gate.sh` proves the
  checker on deliberate violations in a temporary copy, then `check-architecture.sh` checks the real tree.
- Formatting/linting uses the toolchain's `swift format` (no SwiftLint, no SwiftFormat dependency).
- Tests use **Swift Testing** (`import Testing`); XCTest only where Swift Testing cannot (UI tests).
- Unit tests never spawn the real `ai-dev`; they read `fixtures/`. Integration tests use `fixtures/fake-ai-dev`.
- `ai-dev` v0.7.0 is installed on this Mac (`~/.local/bin/ai-dev`); end-to-end checks use it.

## 9. Workflow: Spec Kit SDD

Every behavior change follows **spec → plan → tasks → implementation**, like ai-dev. Spec Kit 1.0.13 is
installed with the Claude integration: the steps are the skills in `.claude/skills/speckit-*`.

1. `/speckit-specify` — pick the Jira story (or a small cohesive group) and write `specs/<NNN>-<slug>/spec.md`,
   listing the Jira keys it covers and turning their acceptance criteria into testable requirements.
   `/speckit-clarify` is optional for leftover ambiguity.
2. **Stop for the user's approval of the spec** before `/speckit-plan`. Same after `plan.md` and after
   `/speckit-tasks`; run `/speckit-analyze` before implementing.
3. `tasks.md` puts tests before implementation; mark each task `[X]` when done, with evidence.
4. `/speckit-implement`, task by task. Claude Code is the implementer.
5. Independent review (e.g. `/code-review`) before proposing a pull request into `dev` (§11).

- `.specify/feature.json` names the current feature directory (local state, git-ignored by Spec Kit), so
  branch names do not need Spec Kit's `NNN-slug` pattern.
- `.specify/memory/constitution.md` (v1.0.0, ratified 2026-12-04) governs every spec and plan; every plan
  runs its constitution check. Amendments follow its Governance section and need the user's approval.
- Ambiguity that could change the solution ⇒ stop and ask; do not assume.
- Record the user's decisions in the spec's *Clarifications* with the date and their words, as a declared,
  unauthenticated assertion (same convention as ai-dev).
- Docs-only or CI-only changes do not need a spec.

## 10. Jira (project ANP)

- Site `germanmunoz.atlassian.net` (use it as `cloudId` in the Atlassian tools).
- Claude **may read, comment on and transition** ANP tickets, and must tell the user each time it does.
- Move a ticket to Done only with verifiable evidence (tests, measurements, screenshots) linked in a comment.
- A Jira status change is **not** authorization to code, commit or change a spec.
- Known ticket issues: ANP-3 and ANP-18 still say "013-watch" (it is 015); the local PRD they cite is not in
  the repo — ask the user if a ticket depends on a PRD detail not written in the ticket.

## 11. Git and language

- Code, comments, identifiers, commit messages, specs and this file: **English**.
- Public docs (`README`, `CHANGELOG`, `CONTRIBUTING`, `SECURITY`, `docs/`): English **and** a `.es.md`
  Spanish translation, changed together in the same commit.
- Remote: `origin` = `https://github.com/germanmunozs/ai-dev-companion` (**public**: everything pushed,
  commit metadata included, is visible to anyone).
- Branching: **git flow** (git-flow-next, classic preset), set up on 2026-12-05. Its configuration lives in
  each clone's `.git/config`; a new clone runs
  `git flow init --preset=classic --main main --develop dev --feature feature/ --bugfix bugfix/ --release release/ --hotfix hotfix/ --support support/ --tag v`.
  - `main`: released versions only, tagged `v<version>` when a release or hotfix finishes.
  - `dev`: integration branch and GitHub's default branch; pull requests target `dev`.
  - `feature/<NNN>-<slug>` and `bugfix/<NNN>-<slug>` start from `dev`; `release/<version>` starts from
    `dev` and finishes into `main` and `dev`; `hotfix/<version>` starts from `main`.
  - `main` and `dev` start at the bootstrap commit (spec 001 Phase 1); nothing has been released yet.
- Commits: Conventional Commits with references, e.g. `feat(macos): draw NEO over the notch (ANP-7, 001 T004)`.
- Do not commit, push, merge or rebase unless the user asks (global rule). Never commit secrets,
  signing identities, provisioning profiles or notarization credentials.
- New third-party dependencies need a written justification in the plan and the user's approval.

## 12. Open decisions (ask before assuming)

- Signing team for Developer ID (ANP-29); until then builds are signed to run locally.
- Exact window level and behavior over full-screen apps, to be validated on real hardware (MacBook with notch,
  external display without notch).

Decided on 2026-12-04 (details in `specs/001-notch-prototype/research.md`): bundle identifier
`io.github.germanmunozs.neo` (also the preferences domain and log subsystem), display name **NEO**,
fixtures captured from the ai-dev **v0.5.2** release into `fixtures/ai-dev/v0.5.2/`.

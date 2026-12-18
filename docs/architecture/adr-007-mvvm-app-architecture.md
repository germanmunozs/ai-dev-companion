# ADR-007: MVVM architecture of the macOS app

*Español: [adr-007-mvvm-app-architecture.es.md](adr-007-mvvm-app-architecture.es.md)*

- **Status:** Accepted
- **Date:** 2026-12-08
- **Decided by:** the owner, on 2026-12-08 ("Sí, apruébalo"; declared, unauthenticated assertion)
- **Jira:** epic ANP-38; stories ANP-39 to ANP-44
- **Mirror:** [Confluence, space ANP](https://germanmunoz.atlassian.net/wiki/spaces/ANP/pages/1277953).
  This file is the normative version; the Confluence page is kept identical to it.

## Context

The model of NEO is already well separated (ADR-005, `CLAUDE.md` §6):

- `NEOCore` is the pure domain: `NEOStatus`, `StateEngine`, `LiveSession`, `UpdateMode`, `NotchLayout`.
  It has no I/O.
- `AIDevClient` is the data layer: binary locator, process runner, `watch` client, polling fallback.

A review of `dev` at `e6c0e5a` (2026-12-07) found that the app layer, `macos/NEO/`, follows no explicit
pattern:

1. **There is no single ViewModel.** The state on screen is spread and duplicated:
   - `StatusRefresher` keeps `status`, `mode` and `inUse`;
   - `NotchViewModel` keeps `status` and `placement`;
   - `NEOHostingView` keeps the accessibility value;
   - the menu reads `ObservationSettings` directly.

   Changes are pushed with callbacks (`onStatus`) instead of being observed.
2. **`StatusRefresher` has two roles.** It orchestrates polling, live updates and retries, which is a
   service, and it is also the presentation state.
3. **Presentation logic sits in views.** `StatusMenu` decides which items appear and takes 12
   parameters.
4. **Views call services.** `TargetDialogs` calls `StatusRefresher.updateTarget` and reads
   `ObservationSettings`.
5. **`AppDelegate` does more than compose.** It also wires each menu action to the refresher by hand.
6. **Platform code is mixed into the model.** `StatusRefresher` imports AppKit only to observe
   `NSWorkspace.didWakeNotification`, and the menu opens URLs and quits the app through AppKit.

The panel, notifications and confirmed actions still to come (epics ANP-4 and ANP-5) would make this
spread worse.

## Decision

The app layer follows **Model-View-ViewModel**, with the platform's own frameworks and no third-party
library.

### Layers

| Layer | Types | Rules |
|---|---|---|
| **Model** | `NEOCore` (domain) and `AIDevClient` (data). In the app target: `StatusRefresher` as an observation service with no presentation state, which publishes a snapshot (status, update mode, ai-dev in use, target); the preferences (`ObservationSettings`) behind a protocol. | No AppKit and no SwiftUI. |
| **ViewModel** | `NEOViewModel`: the face state, the placement, the accessibility label and value, the update mode and the ai-dev in use. `MenuViewModel`: the menu items as values (title, enabled, typed action). Presentation helpers such as `StatusText`. | In the app target. `@MainActor @Observable` classes. User actions are *intents*: methods on the ViewModel. Imports Foundation, Observation, `NEOCore` and `AIDevClient`; never AppKit or SwiftUI. |
| **View** | `NEOFaceView` (SwiftUI); `NEOHostingView`, `NotchWindowController` and `NotchPanel` (AppKit bridge); `StatusMenu`, which only turns items into an `NSMenu`; `TargetDialogs`, which only shows dialogs and returns what was chosen; `ScreenReader`, which only turns `NSScreen` into `NEOCore` values. | Read the ViewModel and send it intents. Never import `AIDevClient`; never call a Model service. |
| **Composition root** | `NEOApp` and `AppDelegate`. | Only create and connect objects. No logic and no menu closures. |

### Dependency rule

View → ViewModel → Model. Nothing points outward:

- views do not import `AIDevClient` and do not call Model services;
- ViewModels do not import AppKit or SwiftUI;
- `NEOCore` imports only Foundation;
- the composition root may import everything, and is the only listed exception.

A new CI gate (G8, ANP-44) checks these rules and names the file and the broken rule when it fails.

### Platform events and effects

The Model and the ViewModels stay free of AppKit through small adapters that the composition root
creates and passes in:

- **System events** (the Mac woke up, the displays changed) reach the Model or the ViewModel as calls or
  an `AsyncStream`, delivered by an AppKit adapter. For example, the wake observer moves out of
  `StatusRefresher`.
- **Effects** that only AppKit can perform (open the install page, quit the app, show a dialog) are
  protocols that the ViewModel calls and an AppKit adapter implements.

### State-changing actions

When NEO gains actions that change state (epic ANP-5, `CLAUDE.md` §3 rule 3), the ViewModel decides
that a confirmation is needed and holds the exact command to show. The view only displays the dialog
and returns the answer. A view never runs a command, and Approve and Abandon stay out of the menu.

### Testing

- ViewModels are tested with Swift Testing in `NEOTests`, with fake Model services and fake adapters
  behind their protocols. The tests do not need AppKit.
- The Model keeps its tests: `NEOKit` tests for `NEOCore` and `AIDevClient`, and `StatusRefresherTests`
  for the observation service.
- Views keep thin rendering tests: `StatusMenuTests` checks that items become the same `NSMenu`, and
  `AccessibilityTests` checks the VoiceOver texts.
- G8 is proven with a deliberate violation before it is trusted.

### No visible change

Moving to MVVM changes no text, menu order, VoiceOver output, animation or timing. The current tests
keep passing, or are replaced by equivalent ViewModel tests, and the idle measurement of ANP-10
(`scripts/measure-idle.sh`) is repeated afterwards.

## Consequences

- One source of the presentation state, with no duplicates and no `onStatus` callback.
- Menu rules and user actions are testable without AppKit.
- The panel and the actions of ANP-4 and ANP-5 have a clear place.
- Cost: two ViewModel types, a protocol for the preferences, a few adapter protocols, and the migration
  of the current app tests. Constitution VI requires the owner's approval for this; it was given on
  2026-12-08.
- Idle CPU and memory must be measured again after the change (goal of ANP-10: CPU < 1 %, memory
  < 150 MB).

## Alternatives considered

- **Keep the current architecture.** It works today, but the duplicated state and the views that call
  services would grow with the panel and the actions.
- **The Composable Architecture (TCA) or another library.** It adds a third-party dependency and a
  learning curve. Constitution VI prefers the platform's frameworks, and `@Observable` already covers
  what NEO needs.
- **Classic AppKit MVC with larger controllers.** It moves the logic into classes that depend on AppKit,
  which are harder to test.
- **ViewModels inside `NEOKit`.** They would be reusable, but the Linux version is written in another
  language, so nothing would reuse them. They stay in the app target.

## References

- [`CLAUDE.md`](../../CLAUDE.md) §6 and §7.
- Constitution v1.0.0 (`.specify/memory/constitution.md`), principles III, VI and VII.
- Spec 003 (`specs/003-mvvm-architecture/`), which implements this decision.
- ADR-001 to ADR-006, in the [ADR index on Confluence](https://germanmunoz.atlassian.net/wiki/spaces/ANP/pages/1048577).

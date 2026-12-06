# Contract: NEO's user-facing surface (feature 001)

What a person sees, clicks and hears. Every string exists in English (the development language) and
Spanish (FR-024, amended 2026-12-05); NEO follows the user's language preferences. Values in
`<angle brackets>` come from ai-dev or the user and are inserted verbatim, never translated, after
plain-text sanitization.

## Placement

| Display | Form |
|---|---|
| Active built-in display with a notch | black wing to the right of the notch, merged with it (FR-001) |
| Otherwise, the primary display (main display in System Settings > Displays) | black pill centered at the top, menu-bar height (FR-002, FR-003) |

Exactly one NEO on screen (FR-003). Not in the Dock or the app switcher (FR-007).

## Faces

| State | Face (static, white on black) |
|---|---|
| *Idle* | round open eyes, soft smile |
| *Waiting for review* | eyes looking up-right, exclamation mark beside the face |
| *Unknown* | question mark for one eye, flat mouth |

## Status text

Shown as the first, disabled item of the menu (truncated to 60 characters with "…") and as the
VoiceOver value (full text).

| Status | English | Spanish |
|---|---|---|
| *Waiting for review* | `<feature-id>` is waiting for your review | `<feature-id>` espera tu revisión |
| *Idle* | `<feature-id>` is `<workflow-state>` — nothing to do | `<feature-id>` está en `<workflow-state>`: nada que hacer |
| *Unknown* | the reason text from [data-model.md](../data-model.md#unknownreason) | same table, Spanish column |

## Menu (secondary click or Control-click on NEO)

| Item (English) | Item (Spanish) | Action |
|---|---|---|
| *status text* | *status text* | disabled; information only |
| Refresh Now | Actualizar ahora | queries ai-dev at once (FR-015) |
| Choose Project… | Elegir proyecto… | folder picker, one directory; current project shown as a disabled line below it |
| Feature… | Feature… | dialog with a text field prefilled with the current id; OK saves, Cancel keeps it |
| Quit NEO | Salir de NEO | ends the app (US4 scenario 2) |

Feature dialog: title "Feature to observe" / "Feature a observar"; message "Type the feature id, for
example 004-login." / "Escribe el id de la feature, por ejemplo 004-login."; buttons "OK" / "Aceptar"
and "Cancel" / "Cancelar". Folder picker prompt: "Choose" / "Elegir". When no project is chosen, the
disabled project line reads "No project chosen" / "Ningún proyecto elegido".

Dialogs activate NEO while open and give focus back to the previous app when closed (FR-006).

## Accessibility

NEO is one accessibility element: role button, label "NEO" (same in both languages), value = status
text; pressing it with VoiceOver opens the menu (FR-019).

*Outcome 2026-12-06 (M8)*: the element exists and is tested, but VoiceOver does not reach the
non-activating panel, so a VoiceOver user cannot reach NEO or open the menu yet. A reachable design is
left to ANP-32 (research R6 *Outcome*).

## Preferences

Domain `io.github.germanmunozs.neo` (`UserDefaults`).

| Key | Type | Meaning |
|---|---|---|
| `observation.projectPath` | String | absolute path of the chosen project folder |
| `observation.featureID` | String | the typed feature id, stored exactly as typed |

## Plain-text rule

Before display, text from ai-dev or the user has control characters, bidirectional controls and line
separators replaced by spaces and runs of whitespace collapsed (FR-020, research R13). No markup, link or
attributed text is ever built from it.

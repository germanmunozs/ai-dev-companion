# Contract: Bubble, Panel, Menu and Shortcut

Every text of NEO is in the String Catalog in English and Spanish; the wording below is English and may be
polished without changing its meaning. «…» marks text from ai-dev or the project, always plain text.

## Status text (bubble, menu, VoiceOver)

| State | Text |
|---|---|
| `awaitingReview` | "«id» is waiting for your review", plus " (and N more)" when `others` > 0 |
| `unknown`, one feature | today's reason with «id», plus " (and N more)" |
| `unknown`, `projectUnreadable` | "ai-dev cannot read the project", plus ": «detail»" when there is one |
| `unknown`, nothing chosen | "Choose a project" |
| `unwell` | "Environment check failing: «name»", without a feature |
| `idle` without a chosen feature | "Nothing needs your attention" |
| the others | as in specs 001 and 004 |

The menu's update line says "Live updates stopped for this project; checking every 30 s" (spec 002 said
"this feature"): NEO watches the project.

## Pointer on NEO

| Action | Result |
|---|---|
| Rest for 200 ms | the bubble; it goes when the pointer leaves, on any click on NEO, or when the panel opens. A text too long for it is cut in the middle, so the feature and the reason stay |
| Primary click | opens or closes the panel |
| Secondary click, Control-click | the menu; an open panel stays open |
| VoiceOver press | opens or closes the panel; its "show menu" action opens the menu |

## The panel

Four tabs: **Now**, **Features**, **Agents**, **Environment**. Each is a list of rows. Rows
wrap; nothing is cut in the panel. The bubble and the panel appear and disappear without animation.

| Tab | Rows, in order |
|---|---|
| Now | the status text, never cut; the feature «id» and its state; outcome in NEO's words; «activity»; role; «agent» and its availability; each missing artifact; each template with «label», «command» and Copy; «statement» |
| Features | one per feature: «id», state, next «activity», a mark for *chosen*, *waiting for review* or *unreadable* with symbol and text |
| Agents | where the assignment comes from; each agent with «label», availability and *chosen*; each role with its «agent»; each warning; each reason as «code» and «value» |
| Environment | each check with «name», «area» and *passes* or *fails*; for the ones that fail, «explanation» and «remediation» |

- NEO's own words for ai-dev's fixed tokens (states, roles, availability) are translated and the token is
  shown with them, for example "Planned (planned)". Free text is never translated.
- States of each tab:

| Situation | Text |
|---|---|
| Reading | "Reading…" |
| No project | "Choose a project" and a button that opens the folder dialog |
| No chosen feature (Now) | "Choose a feature" and a button that goes to Features |
| No features | "This project has no features" |
| Failure | the reason, as in the status text |

## Keys while the panel has the keyboard

| Key | Intent |
|---|---|
| Escape | close |
| ← → | previous or next tab |
| ⌘1 … ⌘4 | that tab |
| ↑ ↓ | previous or next row, scrolling it into view; a row taller than the panel scrolls before the highlight moves |
| Tab, ⇧Tab | next or previous row, wrapping around |
| Home, End | first or last row |
| Return, Space | the row's action: choose the feature, copy the command, or press the button |
| ⌘C | copy the highlighted command |

The highlight is a border, not only a color. It and VoiceOver's cursor follow each other, so the keys act on the
row VoiceOver reads. ⌘C is the key that gives C with Command on the current keyboard layout. Each row has one VoiceOver label with everything it shows. The
selected tab is announced as selected.

## Menu

Added after the status text:

- **Open Panel**.

Added before "Set ai-dev Path…":

- **Set Panel Shortcut…**, or **Change Panel Shortcut («⌃⌥N»)…** when one is set;
- **Remove Panel Shortcut**, only when one is set;
- a disabled line, "The panel shortcut is not working: another app uses it", when it could not be registered.

"Feature…" stays, for typing an id.

## Shortcut dialog

One field that shows the combination pressed, OK and Cancel. OK is enabled only for a valid combination.
When the system refuses it, the dialog says so and stays open with the previous shortcut still working. It
adds that some combinations used by macOS cannot be detected, so the user should try it.

## Never

No control approves, abandons, runs an agent or runs a template. The shortcut only sends `toggle`,
and nothing while one of NEO's dialogs is open.

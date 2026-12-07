# Contract: NEO's user-facing surface, changes of feature 002

Adds to spec 001's [ui-surface.md](../../001-notch-prototype/contracts/ui-surface.md); everything there
still holds. Every new string has English and Spanish texts (spec FR-017). `<angle brackets>` are values
from ai-dev or the user, inserted verbatim after plain-text sanitization.

## Faces

Unchanged: *Idle*, *Waiting for review*, *Unknown*. An approval carrying a `human_gate` shows *Idle*
(spec Q1).

## Menu

New items, between "Feature…" and "Quit NEO", separated from both:

| Item (English) | Item (Spanish) | Shown | Action |
|---|---|---|---|
| ai-dev: `<path>` (`<version>`, found automatically) | ai-dev: `<path>` (`<version>`, encontrado automáticamente) | an ai-dev is in use, automatic | disabled; information |
| ai-dev: `<path>` (`<version>`, set by hand) | ai-dev: `<path>` (`<version>`, fijado a mano) | an ai-dev is in use, manual | disabled |
| ai-dev: `<path>` (set by hand, cannot run) | ai-dev: `<path>` (fijado a mano, no se puede ejecutar) | manual path set but unusable | disabled |
| ai-dev: not found | ai-dev: no encontrado | none found | disabled |
| *update mode line*, see below | | always | disabled |
| Set ai-dev Path… | Fijar ruta de ai-dev… | always | file picker, one executable file |
| Use Automatic Search | Usar búsqueda automática | a manual path is set | forgets the manual path |
| Install or Update ai-dev… | Instalar o actualizar ai-dev… | reason not found, too old, version unreadable or manual path unusable; or mode unsupported | opens the fixed installation page in the default browser |

`<version>` is ai-dev's version string verbatim, or "version unknown" / "versión desconocida" when it was not
read. Long paths are truncated in the middle to 60 characters with "…".

### Update mode line

| Mode | English | Spanish |
|---|---|---|
| live | Live updates: on | Actualización en vivo: activa |
| starting | Live updates: starting… | Actualización en vivo: iniciando… |
| restarting | Live updates: reconnecting; checking every 30 s | Actualización en vivo: reconectando; consulta cada 30 s |
| unavailable | Live updates unavailable: `<detail>` `<remedy>`; checking every 30 s | Actualización en vivo no disponible: `<detail>` `<remedy>`; consulta cada 30 s |
| unsupported | This ai-dev has no live updates; checking every 30 s | Este ai-dev no tiene actualización en vivo; consulta cada 30 s |
| notRetried (project gone or rejected) | Live updates stopped for this feature; checking every 30 s | Actualización en vivo detenida para esta feature; consulta cada 30 s |
| off | Live updates: off | Actualización en vivo: desactivada |

`<detail>` and `<remedy>` are ai-dev's text, verbatim, omitted when absent. In the menu, NEO's own text of this line is never cut,
even past 60 characters; only `<detail> <remedy>` is cut with "…" so the line fits 60 characters, but keeping at
least 20 characters of it (M17, owner's option A, 2026-12-07).

## File picker (Set ai-dev Path…)

Title "Choose ai-dev" / "Elegir ai-dev"; prompt "Use" / "Usar"; one file, no folders; aliases resolved.
Focus rule of spec 001 FR-006 applies.

## New Unknown reason

| Reason | English | Spanish |
|---|---|---|
| `manualAIDevUnusable(path)` | The ai-dev set by hand is missing or cannot run: `<path>` | El ai-dev fijado a mano no existe o no se puede ejecutar: `<path>` |

## Preferences

| Key | Type | Meaning |
|---|---|---|
| `aidev.manualPath` | String | absolute path of the ai-dev chosen by hand; absent = automatic search |

## Fixed address

`https://github.com/germanmunozs/ai-dev#installation-and-requirements`, built into the app, never derived
from ai-dev or project text (spec Q3, FR-016).

# Quickstart: Validating Spec 006

## 1. Automated gates

```bash
scripts/ci-gates.sh
```

G1–G8 (plan.md, *Quality Gates*). They cover SC-001, SC-004 and SC-008, and every rule of `contracts/`
except what only real hardware can show.

## 2. Sample project

Build it with `scripts/capture-fixtures.sh --keep-project <dir> ~/.local/bin/ai-dev`: it has features in every
workflow state and one with an invalid record.

For the polling path, use the wrapper of research P11 as the ai-dev path.

## 3. Manual checks (record results in `evidence.md`)

On the M1 Pro (notch), and with M24, M25 and M27 also on an external display without a notch.

| Check | Steps | Expected |
|---|---|---|
| M24 Keyboard hand-over (**do first**) | Type in a text editor. Open the panel by click, then by the menu; close it with Escape, with a click on NEO and with a click elsewhere. Repeat over a full-screen app. 10 tries. | The panel gets the keys. After closing, typing continues in the editor without a click (SC-005). If not: the fallback of research P6. |
| M25 Bubble | With another app in front, rest the pointer on NEO and leave, 20 times. | One line within 0.5 s, gone on leaving, and the other app keeps the keyboard (SC-003). |
| M26 Whole project | Choose a `planned` feature and move a `tasked` one to `implemented` in a terminal, with live updates and with the wrapper. Once the panel exists, repeat with the Features tab open. | Esperando revisión naming the other feature, and the open tab follows; within 2 s live, 30 s polling (SC-002). |
| M27 Panel | Open each tab in light and dark, near a screen edge, and with the display changed while open. Then a throw-away project with 200 features. | Inside the visible area, readable, and moves with NEO. It opens within 0.3 s in 20 of 20 tries (SC-003). |
| M28 Keyboard only | Set a shortcut. Without the pointer: open, read the four tabs, choose a feature, copy a command, close. With *Keyboard navigation* off in System Settings. | Everything works and the focus is always visible (SC-005). |
| M29 Shortcut | Set, change and remove it; set one already registered by another NEO-like helper; restart NEO. | As contracts/ui-surface.md says. No permission is asked. |
| M30 VoiceOver | Open the panel with the shortcut and read every tab, in English and Spanish. | Each row is read once with all its content. If VoiceOver does not reach the panel: the fallback of research P6, then again. |
| M31 No focus taken | One hour of normal work with the panel closed and features changing. | NEO never takes the keyboard (SC-006). |
| M32 Approval of another feature | The developer runs `ai-dev workflow approve` in a terminal for a feature that is not the chosen one. | Celebración naming it for about 10 s, if nothing more urgent applies. |

## 4. Idle use (SC-007)

`scripts/measure-idle.sh` twice, live and polling, with the panel closed, on ai-dev's own repository (20
features): CPU below 1 % and memory below 150 MB. Then once more after opening and closing the panel 20
times, to show that closing releases it.

NEO never runs the `workflow approve` of M26 and M32; the developer does.

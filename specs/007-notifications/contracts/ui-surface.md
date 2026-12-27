# Contract: Notifications and Menu

Every text of NEO is in the String Catalog in English and Spanish. «…» marks text from ai-dev or the project, always plain
text on one line.

## Notifications

| Subject | Title | Body |
|---|---|---|
| One feature | "Waiting for your review" | "«id»" |
| Several | "Waiting for your review" | "«first id» and N more" |
| Failed agent run (not sent before ANP-24) | "The agent run failed" | "Open NEO to see the project" |

- No sound, badge, image, button or text field. Ordinary importance: Focus applies.
- They are shown also when NEO happens to be the active app.
- A click opens the panel (data-model.md, *Click*). The previous app gets the keyboard back when the panel closes.

## Menu

A group of its own, after the feature:

| Situation | Entries |
|---|---|
| Off | **Turn On Notifications** |
| Waiting for macOS's answer | "Waiting for macOS's permission…" · **Turn Off Notifications** |
| On | **Silence Notifications for 1 Hour** · **Turn Off Notifications** |
| Silenced | "Notifications silenced until «15:40»" · **Resume Notifications** · **Turn Off Notifications** |
| On, but macOS does not allow them, or refused to ask | "macOS is blocking NEO's notifications. Allow them in System Settings → Notifications → NEO" · **Turn Off Notifications** |

- Entries in bold are actions; the others are information and are disabled.
- The time follows the user's language and region.
- Turning them off also ends the silence.

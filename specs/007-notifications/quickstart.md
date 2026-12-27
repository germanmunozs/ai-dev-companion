# Quickstart: Notifications (macOS)

## 1. Automated checks

`scripts/ci-gates.sh` runs G1–G8, with the new rule A7 and the search for notification buttons (research N9).

## 2. Preparation

- Build NEO with an identifier of its own and run it from a folder that is **not temporary** (research N1). Its first
  permission question can be asked only once per identifier.
- A throw-away project with features in several states, as in spec 006. The developer runs every `workflow approve`.

## 3. Manual checks

| Check | Steps | Expected |
|---|---|---|
| M33 Permission | Open a NEO that never asked, with a feature that starts waiting. Then turn notifications on and allow them. | Nothing before turning them on; then macOS asks once (SC-003). |
| M34 New waits | Ten features start waiting, one at a time, with live updates, and ten without them. Restart NEO with features waiting. | One notification each, within 3 s, or 35 s without live updates; none on restart (SC-001). |
| M35 Several and removal | Three features start waiting at once; then none of them waits. | One notification that names the first; it leaves Notification Center. |
| M36 Click | Type in an editor, also in full screen; click a notification; close the panel with Escape and with a click elsewhere; type. Ten times, once with NEO closed. | The panel shows that feature (SC-005). Typing continues in the editor without a click. |
| M37 Silence | Silence; five features start waiting; restart NEO; wait for the hour to end; one more starts. | Nothing during the hour; the menu says until when; the last one is notified (SC-004). |
| M38 Blocked | Turn NEO off in System Settings, open the menu, turn it on again. | The menu tells the truth both times, and notifications work again without another step. |
| M39 VoiceOver and languages | Read the menu and a notification in English and Spanish. | Everything is read. |

## 4. Idle use (SC-008)

As in spec 006 §4, live and polling, with notifications on.

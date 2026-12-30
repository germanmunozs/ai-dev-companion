# Quickstart: Approve and Abandon from the Panel (macOS)

## 1. Automated checks

`scripts/ci-gates.sh` runs G1–G8, with G5 as research H9 says.

## 2. Preparation

- Build NEO with an identifier of its own, outside temporary folders (spec 007 N1).
- A throw-away project, prepared by Claude: `001-camino` in `draft` with every artifact, `002-sin-plan` in `specified`
  without `plan.md`, `003-abandonar`, and `004-$(touch x)`, a hostile name. git's `user.email` set to a fake address.
- Claude never approves, so it writes the starting state records itself, only in that project, as in specs 006 and 007.
- **Only the owner presses Confirm**, and only in that project.

## 3. Manual checks

| Check | Steps | Expected |
|---|---|---|
| M40 Whole path | Approve `001-camino` from `draft` to `approved`, five times. Compare each with `ai-dev workflow state`. | States match; NEO celebrates once, only at the end (SC-001). Each approval takes three actions from the open panel (SC-005). |
| M41 Cancel | Open the dialog and leave it with Escape, Cancel, the close button, and by choosing another feature in the menu. Press Return in the reason. | Nothing changes in the project (SC-002). |
| M42 Abandon | Try without a reason; then with one, on `003-abandonar`. | Confirm waits for the reason; the record has it. |
| M43 Refusal and change | Approve `002-sin-plan`. Open its dialog again and change its state in a terminal. | `artifacts_missing` with `plan.md`; then Confirm becomes unavailable and says why. |
| M44 Hostile name | Approve `004-$(touch x)`. | The command shows it quoted; no file `x` appears (SC-003). |
| M45 Approver | Project value, global value, saved in the menu, back to git's, and no value. | The right one each time; it stays after a restart (SC-006). |
| M46 Keyboard, VoiceOver, languages | One approval and one abandonment without the pointer; one with VoiceOver; read both dialogs in Spanish and English. Open the dialog over an app in full screen. Close the dialog and then the panel, and type in the previous app. | Everything can be done and is read; the app in full screen stays in view; the panel returns after the dialog, and the keyboard after the panel (SC-007). |

## 4. Idle use (SC-008)

As in spec 006 §4, live and polling. The feature adds nothing that runs while its dialog is closed.

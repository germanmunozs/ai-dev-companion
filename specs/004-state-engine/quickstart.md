# Quickstart: Validating Spec 004

## 1. Automated gates

```bash
scripts/ci-gates.sh
```

This runs G1–G8 (plan.md, *Quality Gates*). The engine table tests in `NEOCoreTests` cover SC-001.

## 2. Refresh the real fixtures

```bash
scripts/capture-fixtures.sh ~/.local/bin/ai-dev
```

With ai-dev v0.7.0 installed, this writes `fixtures/ai-dev/v0.7.0/workflow-next/` and `doctor/`
(research E10). Review the diff before committing; only the new folders should change.

## 3. Manual checks (record results in `evidence.md`)

Use the M1 Pro with ai-dev v0.7.0 and a sample project built with
`scripts/capture-fixtures.sh --keep-project <dir> ~/.local/bin/ai-dev`.

| Check | Steps | Expected |
|---|---|---|
| M18 Suggesting | Choose a feature in `planned`. Then, with live updates on, run `ai-dev workflow approve --approver <you> <id> tasked` in a terminal. | Sugerente; the menu shows the activity `tasks`, then changes to `implement` within 2 s (SC-003). |
| M19 Priority | Choose a feature in `implemented` while a doctor check fails (for example, rename the project's constitution in the sample project). | Esperando revisión, not Indispuesta. Restore the file afterwards. |
| M20 Unwell, live | With live updates on and a feature in `approved`, make a doctor check fail, then fix it. | Indispuesta, naming the check, within the watch revalidation interval plus 2 s. Back to Reposo after the fix. |
| M21 Integration rule | Observe this repository, where only `codex-integration` fails. | Never Indispuesta (SC-004). |
| M22 Celebration | With live updates on and a feature in `implemented`, run `ai-dev workflow approve --approver <you> <id> approved` in a terminal yourself. | Celebración within 2 s, for about 10 s, then Reposo. A change to `approved` by a manual edit of the record (no new approval entry) does not celebrate. A `git checkout` that restores a record with its approval entry celebrates, because `watch` gives it a `human_gate` (spec *Clarifications*, 2026-12-19). |
| M23 Polling and accessibility | Turn live updates off (an ai-dev path without `watch` support, as in M15), repeat M18, and read NEO with VoiceOver in English and Spanish. | Same states in polling. VoiceOver reads each new state's label. Faces differ without color (grayscale screenshot). |

The idle measurement (`scripts/measure-idle.sh`) runs twice, live and polling, on a feature in
`planned`: CPU below 1 % and memory below 150 MB (SC-005).

NEO never runs the `workflow approve` of M22; the developer runs it in a terminal.

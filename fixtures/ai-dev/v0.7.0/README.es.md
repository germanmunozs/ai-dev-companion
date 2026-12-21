# Fixtures reales de ai-dev: v0.7.0

Capturados de un ai-dev real con `scripts/capture-fixtures.sh` (research R16,
[contracts/fixtures-and-fake.md](../../../specs/001-notch-prototype/contracts/fixtures-and-fake.md)).
No edites estos archivos a mano; vuelve a capturarlos.

| Dato | Valor |
|---|---|
| Versión de ai-dev | v0.7.0 |
| Commit de ai-dev | c4e6b47951f765e4ec334934ad49338e08dab956 |
| Plataforma | darwin/arm64 |
| Fecha de captura (UTC) | 2026-12-18 |
| Comando | `scripts/capture-fixtures.sh ~/.local/bin/ai-dev` |

Cada directorio de caso contiene `argv` (los argumentos tras el ejecutable, uno por línea), `stdout`
y `stderr` (byte a byte) y `exit` (código de salida, en decimal, con salto de línea). Los comandos se
ejecutaron en un proyecto desechable con una feature por estado de workflow, avanzadas con
`workflow approve` y `workflow abandon` por el aprobador de fixtures `fixtures@example.invalid`; `state-invalid`
tiene un registro mal formado escrito por el script. El proyecto se borró tras la captura.

## `watch/` (spec 002)

Cada `watch/<caso>/stdout` contiene NDJSON (`ai-dev.watch/v1`), un evento por línea, tal como lo
imprimió ai-dev. `time`, `project` y las fechas de artefactos son valores reales; los tests nunca los
comparan.

| Caso | Argumentos tras `ai-dev` | Contenido |
|---|---|---|
| `help` | `watch --help` | exit 0; texto de ayuda en la salida estándar |
| `snapshot-implemented` | `watch --format json --once --feature implemented` | un `snapshot`, exit 0 |
| `snapshot-feature-unknown` | `watch --format json --once --feature feature-unknown` | `snapshot` con `feature_unknown`, exit 0 |
| `snapshot-option-like-id` | `watch --format json --once --feature --help` | `snapshot` con `--help` como `feature_unknown`, exit 0 |
| `snapshot-state-invalid` | `watch --format json --once --feature state-invalid` | `snapshot` con `state_invalid`, exit 0 |
| `usage-dotdot` | `watch --format json --once --feature ..` | sin eventos; uso en la salida de error; exit 2 |
| `whitespace-id` | `watch --format json --once --feature " "` | `watch_stopped` `internal_error`, exit 2 (research W12 de la spec 002) |
| `approval-live` | `watch --format json --feature implemented` | ejecución en vivo mientras el script aprobaba `implemented` → `approved`, y luego SIGTERM: `snapshot`, `workflow_state_changed` con `human_gate`, otros eventos según el momento, `watch_stopped` `signal`; exit 0 |

`--once` solo se usa para capturar; NEO nunca lo pasa.

## `workflow-next/` (spec 004)

Cada caso ejecuta `workflow next --format json -- <caso>` en el proyecto desechable.

| Caso | Contenido |
|---|---|
| `draft`, `specified`, `planned`, `tasked`, `implemented` | `step_recommended`, exit 0 |
| `approved`, `abandoned` | `workflow_terminal`, exit 0 |
| `artifacts-inconsistent` | una feature `planned` cuyo `plan.md` borró el script: `artifacts_inconsistent`, exit 1 |
| `feature-unknown` | `feature_unknown`, exit 1 |
| `state-invalid` | `state_invalid`, exit 1 |
| `usage-whitespace-id` | id `" "`: sin salida, uso en la salida de error, exit 2 |

## `doctor/` (spec 004)

| Caso | Contenido |
|---|---|
| `not-a-repository` | `doctor --format json` en el proyecto desechable, que no es un repositorio Git: `not_ready`, exit 1 |
| `codex-integration-only` | `doctor --format json` en este repositorio, que solo tiene la integración de Spec Kit de Claude: `not_ready` y solo falla `codex-integration`, exit 1 |

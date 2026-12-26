# Fixtures reales de ai-dev: v0.7.0

Capturados de un ai-dev real con `scripts/capture-fixtures.sh` (research R16,
[contracts/fixtures-and-fake.md](../../../specs/001-notch-prototype/contracts/fixtures-and-fake.md)).
No edites estos archivos a mano; vuelve a capturarlos.

| Dato | Valor |
|---|---|
| Versión de ai-dev | v0.7.0 |
| Commit de ai-dev | c4e6b47951f765e4ec334934ad49338e08dab956 |
| Plataforma | darwin/arm64 |
| Fecha de captura (UTC) | 2026-12-22 |
| Comando | `scripts/capture-fixtures.sh ~/.local/bin/ai-dev` |

Cada directorio de caso contiene `argv` (los argumentos tras el ejecutable, uno por línea), `stdout`
y `stderr` (byte a byte) y `exit` (código de salida, en decimal, con salto de línea). Los comandos se
ejecutaron en un proyecto desechable con una feature por estado de workflow, avanzadas con
`workflow approve` y `workflow abandon` por el aprobador de fixtures `fixtures@example.invalid`; `state-invalid`
tiene un registro mal formado escrito por el script. El proyecto se borró tras la captura.

## `watch/` (specs 002 y 006)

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
| `project-snapshot` | `watch --format json --once` | un `snapshot` con todas las features del proyecto, exit 0 |
| `project-empty` | `watch --format json --once` | lo mismo en una carpeta vacía: sin features, exit 0 |
| `project-approval-live` | `watch --format json` | ejecución en vivo sobre todo el proyecto mientras el script aprobaba `waiting-review`, y luego SIGTERM; como `approval-live` |

`--once --feature` solo se usa para capturar. NEO pasa `--once` para todo el proyecto (spec 006).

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

La comprobación de agentes de código, `agents` y `setup-show` muestran los agentes encontrados en el
`PATH` de la terminal que ejecutó el script, así que cambian si cambian ese `PATH` o los agentes
instalados.

## spec 005: `workflow-guide/`, `setup-show/`, `agents/`, `agent-select/`, `agent-run/`, `workflow-approve/`, `workflow-abandon/`

Estos casos vienen de la spec 005 (research F2–F7 y F10).
- Los casos que necesitan una configuración, o que cambian un proyecto, se ejecutaron en copias del
  proyecto desechable, hechas antes de cualquier cambio.
- Las configuraciones se escribieron con el propio `setup apply` de ai-dev, salvo
  `configuration-invalid`, cuyo `.ai-dev/agents.json` escribió el script a mano en su copia.
- `factory-droid` es el primer agente que `agents` mostró como no disponible en el Mac de la captura.
- Ningún caso arrancó un agente de código. Todos los casos de `agent-run` fallaron antes de lanzar
  nada, y nunca se pasó una instrucción a un agente disponible.

### `workflow-guide/` (`workflow guide --format json -- <id>`)

| Caso | Contenido |
|---|---|
| `draft`, `specified`, `planned`, `tasked`, `implemented` | `step_recommended` con los roles de serie, `source` `built_in`, exit 0 |
| `approved`, `abandoned` | `workflow_terminal`, exit 0 |
| `artifacts-inconsistent` | `artifacts_inconsistent` con `missing_artifacts`, exit 1 |
| `feature-unknown` | `feature_unknown`, exit 1 |
| `state-invalid` | `state_invalid`, exit 1 |
| `agent-unavailable` | `tasked` con `implementation` asignado a `factory-droid`: `agent_availability` `unavailable`, sin plantilla `run`, exit 0 |
| `configuration-invalid` | `tasked` con una configuración inválida: `agent_availability` `configuration_invalid`, sin `agent`, exit 0 |
| `usage-whitespace-id` | id `" "`: sin salida, uso en la salida de error, exit 2 |

### `setup-show/` (`setup show --format json`)

| Caso | Contenido |
|---|---|
| `not-configured` | `not_configured`, `source` `built_in`, exit 0 |
| `configured-warning` | `configured` con `claude-code` y `factory-droid` elegidos: aviso `chosen_agent_unavailable:factory-droid`, exit 0 |
| `configured` | `configured` con `claude-code` y `codex-cli` elegidos, sin avisos, exit 0 |
| `configuration-invalid` | `configuration_invalid` con razones `{code, value}`, sin `source`, `roles` vacío, exit 1 |
| `usage-extra-argument` | `setup show --format json extra`: sin salida, exit 2 |

### `agents/`

| Caso | Contenido |
|---|---|
| `listing` | `agents --format json`: el catálogo con la disponibilidad de cada agente en el Mac de la captura, exit 0 |
| `usage-extra-argument` | `agents --format json extra`: sin salida, exit 2 |

### `agent-select/` (`agent select --format json -- <rol>`)

| Caso | Contenido |
|---|---|
| `role-selected` | `specification`: `role_selected`, exit 0 |
| `agent-unavailable` | `implementation` asignado a `factory-droid`: `agent_unavailable` con `mapped_agent_id`, exit 1 |
| `role-unsupported` | `Implementation`: `role_unsupported`, exit 1 |
| `configuration-invalid` | `planning` con una configuración inválida: `configuration_invalid`, exit 1 |
| `usage-whitespace-role` | rol `" "`: sin salida, exit 2 |

### `agent-run/` (`agent run --format json …`)

| Caso | Argumentos tras `--format json` | Contenido |
|---|---|---|
| `unsupported-agent` | `no-such-agent hi` | `execution_failed`, "unsupported agent", exit 1 |
| `unavailable-agent` | `factory-droid hi` | `execution_failed`, "agent unavailable", exit 1 |
| `missing-instruction` | `claude-code`, entrada estándar vacía | `execution_failed`, "instruction required", exit 1 |
| `usage-no-agent` | ninguno | sin salida, exit 2 |

### `workflow-approve/` y `workflow-abandon/`

Cada caso ejecuta `workflow approve` o `workflow abandon` como `workflow <verbo> --format json --approver fixtures@example.invalid [--reason "fixture capture"] -- <id> <destino>`.

| Caso | Argumentos tras las opciones | Contenido |
|---|---|---|
| `workflow-approve/transition-applied` | `approve-implemented approved`, con razón | `transition_applied`, decisión `approval`, exit 0 |
| `workflow-approve/transition-applied-no-reason` | `approve-draft specified` | `transition_applied` sin `reason`, exit 0 |
| `workflow-approve/transition-invalid` | `approved specified` | `transition_invalid`, exit 1 |
| `workflow-approve/artifacts-missing` | `planned tasked`, sin `tasks.md` | `artifacts_missing`, exit 1 |
| `workflow-approve/target-unsupported` | `draft reviewing` | `target_unsupported`, exit 1 |
| `workflow-approve/feature-unknown`, `state-invalid` | `<caso> specified` | ese resultado, exit 1 |
| `workflow-approve/usage-no-approver` | sin `--approver` | sin salida, exit 2 |
| `workflow-approve/usage-target-abandoned` | `draft abandoned` | sin salida, exit 2 (C-13 de ai-dev 006) |
| `workflow-abandon/transition-applied` | `abandon-draft abandoned`, con razón | `transition_applied`, decisión `abandonment`, exit 0 |
| `workflow-abandon/transition-invalid` | `approved abandoned` | `transition_invalid`, exit 1 |
| `workflow-abandon/feature-unknown`, `state-invalid` | `<caso> abandoned` | ese resultado, exit 1 |
| `workflow-abandon/usage-wrong-target` | `draft planned` | sin salida, exit 2 (C-13) |
| `workflow-abandon/usage-no-reason` | sin `--reason` | sin salida, exit 2 |

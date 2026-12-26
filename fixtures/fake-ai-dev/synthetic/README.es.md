# Casos sintéticos (escritos a mano)

**Estos casos están escritos a mano, no capturados de ai-dev.** Cubren respuestas que un ai-dev real no
puede producir a voluntad. Cada directorio tiene los mismos cuatro archivos que un caso real (`argv`,
`stdout`, `stderr`, `exit`; ver [contracts/fixtures-and-fake.md](../../../specs/001-notch-prototype/contracts/fixtures-and-fake.md)).

| Caso | Contenido |
|---|---|
| `version-too-old/` | la salida real de `version` de `fixtures/ai-dev/v0.5.2/version/` con `"version":"v0.3.0"` |
| `version-devel/` | lo mismo con `"version":"(devel)"` |
| `not-json/` | texto plano en la salida estándar, código 0 |
| `state-exit-mismatch/` | un informe `state_reported` para la feature `state-exit-mismatch`, con código 1 |

## `doctor/` y `workflow-next/` (spec 004)

Construidos a partir de las capturas reales de v0.7.0 en [`fixtures/ai-dev/v0.7.0/`](../../ai-dev/v0.7.0/);
solo se cambiaron los valores que necesita cada caso.

| Caso | Contenido |
|---|---|
| `doctor/all-pass/` | el informe real `doctor/codex-integration-only` con todas las comprobaciones en `pass` y textos vacíos, `overall: ready`, código 0 (uno real necesita todas las herramientas y ambas integraciones instaladas) |
| `doctor/both-integrations-fail/` | el informe real `codex-integration-only` con `claude-integration` también fallando (su texto viene del real `not-a-repository`), código 1 |
| `doctor/inconsistent/` | el informe real `codex-integration-only` con `overall: ready` aunque falla una comprobación, código 0 |
| `doctor/unknown-check-fails/` | `all-pass` más una comprobación fallida con id `future-check`, `overall: not_ready`, código 1 |
| `workflow-next/unknown-outcome/` | `{"feature_id":"unknown-outcome","outcome":"future_outcome"}`, código 0 |
| `workflow-next/extra-key/` | el informe real de `planned` para el id `extra-key`, más `missing_artifacts`, una clave que el contrato marca ausente para `step_recommended`; código 0 |

## Spec 005: el resto del adaptador

`workflow-guide/`, `setup-show/` y `agents/` son capturas reales de v0.7.0 con un solo cambio cada una.
`agent-select/`, `agent-run/` y `workflow-approve/` están escritos a partir de los contratos de ai-dev. *Regla*
es la línea de [contracts/adapter-consumption.md](../../../specs/005-adapter-fixtures/contracts/adapter-consumption.md) de NEO que comprueba el caso, y *Resultado*,
lo que da el decodificador de NEO.

| Caso | Contenido | Regla | Resultado |
|---|---|---|---|
| `workflow-guide/unknown-schema-version/` | el informe real de `planned` con `ai-dev.workflow-guide/v2`, código 0 | regla común 4 | ilegible |
| `workflow-guide/unknown-outcome/` | el mismo con `"outcome":"future_outcome"`, código 0 | regla común 2 | ilegible |
| `workflow-guide/outcome-exit-mismatch/` | el mismo informe `step_recommended` con código 1 | regla común 2 | ilegible |
| `workflow-guide/missing-statement/` | el mismo sin `statement`, código 0 | guide: `statement` siempre obligatorio | ilegible |
| `workflow-guide/extra-member/` | el mismo más un miembro desconocido `future`, código 0 | los miembros desconocidos se ignoran | informe |
| `workflow-guide/hostile-text/` | el mismo para el id `hostile-text`, con marcado, caracteres de control y saltos de línea en la actividad, una etiqueta, un comando y el cierre, código 0 (spec 006) | los textos se conservan tal cual | informe |
| `setup-show/unknown-schema-version/` | el informe real `not-configured` con `ai-dev.setup/v2`, código 0 | regla común 4 | ilegible |
| `setup-show/wrong-command/` | el mismo con `"command":"apply"`, código 0 | setup: `command` es `show` | ilegible |
| `setup-show/source-on-invalid/` | el informe real `configuration-invalid` más `source`, código 1 | tabla de setup | ilegible |
| `agents/unknown-availability/` | el listado real con `"availability":"unknown"` en el primer agente, código 0 | agents: `availability` | ilegible |
| `agent-select/selection-inconsistent/` | `selection_inconsistent` con `mapped_agent_id`, código 1; un ai-dev normal nunca lo da | tabla de agent select | informe |
| `agent-select/selected-with-mapped-id/` | `role_selected` con los dos ids de agente, código 0 | tabla de agent select | ilegible |
| `agent-select/missing-source/` | `role_selected` sin `source`, código 0 | agent select: `source` siempre obligatorio | ilegible |
| `agent-run/agent-succeeded/` | `agent_succeeded` con `explanation` vacía, código 0; no se ejecutó ningún agente | tabla de agent run | informe |
| `agent-run/agent-failed/` | `agent_failed`, código 1; no se ejecutó ningún agente | tabla de agent run | informe |
| `agent-run/outcome-exit-mismatch/` | `agent_succeeded` con código 1 | regla común 2 | ilegible |
| `agent-run/missing-explanation/` | `agent_failed` sin `explanation`, código 1 | tabla de agent run | ilegible |
| `workflow-approve/state-conflict/` | `state_conflict`, código 1 | tabla de approve/abandon | informe |
| `workflow-approve/persistence-failed/` | `persistence_failed`, código 1, con el aviso de ai-dev en la salida de error | tabla de approve/abandon | informe |
| `workflow-approve/committed-then-exit-2/` | un informe `transition_applied` completo y después un fallo al informar: código 2 | regla común 1 | resultado desconocido: volver a leer el estado |
| `workflow-approve/unknown-outcome/` | `"outcome":"future_outcome"`, código 1 | regla común 2 | ilegible |
| `workflow-approve/reason-without-request/` | `transition_applied` con una `reason` que nadie dio, código 0 | tabla de approve/abandon | ilegible |
| `workflow-approve/extra-member/` | `transition_applied` más un miembro desconocido `future`, código 0 | los miembros desconocidos se ignoran | informe |

Estas aprobaciones son datos de prueba del aprobador reservado `fixtures@example.invalid`; nadie aprobó nada.

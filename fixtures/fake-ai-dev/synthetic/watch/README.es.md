# Casos sintéticos de watch (escritos a mano)

**Estos casos están escritos a mano, no capturados de ai-dev.** Cubren secuencias de eventos que un
`ai-dev watch` real no produce a pedido. Cada evento copia los miembros de la captura real
[`approval-live`](../../../ai-dev/v0.5.2/watch/approval-live/), incluidos `setup`, `environment`,
`artifacts` y `next` del snapshot. Solo se cambiaron los valores que cada caso necesita; `time` y
`project` son valores fijos de relleno. Cada directorio tiene `argv`, `stdout` (NDJSON), `stderr` y
`exit`, como en
[contracts/fixtures-and-fake.md](../../../../specs/002-watch-manual-path/contracts/fixtures-and-fake.md).
Cada caso trata de la feature `implemented`, salvo `usage`, `next-step-changed` (`planned`) y
`environment-changed` (`approved`). Los casos de la spec 004 copian en cambio las capturas reales de v0.7.0
en [`fixtures/ai-dev/v0.7.0/`](../../../ai-dev/v0.7.0/), con todas las comprobaciones pasando (el informe
sintético `doctor/all-pass`) salvo que el caso trate del entorno.

NEO observa proyectos enteros desde la spec 006: el fake reproduce el directorio de caso que indica
`FAKE_AIDEV_PROJECT_WATCH_CASE`. Los tests que solo prueban la capa de procesos siguen copiando un
escenario en `FAKE_AIDEV_WATCH_CASES/<id de feature>/` (`stageWatchCase`).

| Caso | Contenido | Qué prueba |
|---|---|---|
| `seq-gap/` | snapshot (1) `tasked`, cambio (2) a `implemented`, cambio (4) a `approved`, snapshot (5) `approved` | un hueco en `seq` termina la sesión: NEO reinicia y lee el estado enseguida |
| `repeat-seq/` | snapshot (1), cambio (2), cambio (2) repetido, snapshot (3) | un `seq` repetido termina la sesión, como un hueco |
| `resync/` | snapshot (1), `resync_required` (2), cambio (3), snapshot (4) | el cambio en 3 se ignora; el snapshot en 4 restaura el estado |
| `no-snapshot-first/` | `heartbeat` (1) | un primer evento que no es `snapshot` es un fallo de protocolo |
| `other-schema/` | snapshot (1) con `schema_version` `ai-dev.watch/v2` | otra versión del esquema se rechaza |
| `not-json/` | snapshot (1) y luego una línea de texto plano | una línea ilegible se rechaza |
| `unknown-event-and-members/` | snapshot (1) con miembros extra, un evento de tipo `future_event` (2), cambio (3) con miembros extra | se ignoran miembros y tipos desconocidos |
| `feature-removed/` | snapshot (1), `feature_removed` (2) | el proyecto ya no tiene la feature |
| `other-feature/` | snapshot (1), cambio de `planned` (2), `feature_added` de `new-feature` (3) | un cambio de una feature que el proyecto no tiene es un fallo de protocolo (spec 006) |
| `watch-unavailable/` | `watch_stopped` (1) `watch_unavailable` con el `detail` y el `remedy` de ejemplo del contrato; exit 1 | modo no disponible con el texto de ai-dev sin cambios |
| `project-gone/` | snapshot (1), `watch_stopped` (2) `project_gone`; exit 1 | sin reinicio para el mismo proyecto |
| `internal-error/` | snapshot (1), `watch_stopped` (2) `internal_error`; exit 2 | reinicio con backoff |
| `approval-without-gate/` | snapshot (1) `implemented`, cambio (2) a `approved` con `human_gate: null` | un estado aprobado sin decisión registrada se muestra en Reposo como cualquier otro |
| `next-step-changed/` | feature `planned`: snapshot (1) `specified` con siguiente paso `plan`, cambio (2) a `planned` con un `human_gate` de aprobación, `artifacts_changed` (3), `next_step_changed` (4) a `tasks`; todas las comprobaciones pasan | el siguiente paso sigue al watch (spec 004) |
| `environment-changed/` | feature `approved`, todas las comprobaciones pasan (1); `environment_changed` (2) con `git-tool` fallando; `environment_changed` (3) con ella pasando de nuevo | el entorno sigue al watch (spec 004) |
| `approval-abandonment/` | feature `implemented`: snapshot (1), cambio (2) a `abandoned` con `human_gate.decision` `abandonment`, `next_step_changed` (3) | un abandono registrado nunca celebra (spec 004) |
| `next-malformed/` | snapshot (1) cuyo `next` es `step_recommended` sin `current_state` | un `next` mal formado rechaza la línea (spec 004) |
| `usage/` | sin `stdout`; la línea de uso real de `usage-dotdot` en `stderr`; exit 2 | se reproduce para los ids que ai-dev rechaza (`""`, `.`, `..`, ids con `/`) |

## Todo el proyecto (spec 006)

Parten del `project-snapshot` real de v0.7.0, con fechas fijas y todas las comprobaciones pasando salvo que se
indique. El ejecutable falso los reproduce para `watch --format json` y `watch --format json --once`.

| Caso | Contenido | Prueba |
|---|---|---|
| `project-several/` | 11 features: todos los estados, dos `implemented`, una `state_invalid`; los ids `étape` (é descompuesta) y `fin`, que Swift ordena al revés | orden, prioridad y nombre |
| `project-events/` | snapshot (1) y luego uno de cada evento: agentes (2), entorno (3), añadida (4), estado (5), artefactos (6), siguiente paso (7), eliminada (8), heartbeat (9), resync (10), snapshot (11), fin (12) | la sesión sigue cada evento |
| `project-unknown-feature-event/` | snapshot (1), `next_step_changed` (2) de una feature que no está en él | un fallo de protocolo |
| `project-malformed-setup/` | `setup` sin `roles` | se rechaza la línea |
| `project-malformed-feature/` | un artefacto sin `status` en una de tres features | se rechaza la línea |
| `project-repeated-id/` | la misma feature dos veces | se rechaza la línea |
| `project-hostile-text/` | marcado, un enlace, un salto de línea, un pitido, un cambio de dirección y códigos de formato en un id, una actividad, la etiqueta de un agente, un aviso y una comprobación que falla; un id muy largo | se muestra como texto plano |
| `project-once-stopped/` | `watch_stopped` (1) con `detail`; exit 1 | no se puede leer el proyecto |

Los casos cuya última línea no es `watch_stopped` salen con 0.

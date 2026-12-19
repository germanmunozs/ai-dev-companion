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

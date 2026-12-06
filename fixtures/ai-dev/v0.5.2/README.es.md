# Fixtures reales de ai-dev: v0.5.2

Capturados de un ai-dev real con `scripts/capture-fixtures.sh` (research R16,
[contracts/fixtures-and-fake.md](../../../specs/001-notch-prototype/contracts/fixtures-and-fake.md)).
No edites estos archivos a mano; vuelve a capturarlos.

| Dato | Valor |
|---|---|
| Versión de ai-dev | v0.5.2 |
| Commit de ai-dev | 6b0c92a684d10340c239f116e38481f29546393f |
| Plataforma | darwin/arm64 |
| Fecha de captura (UTC) | 2026-12-06 |
| Comando | `scripts/capture-fixtures.sh /Users/german/.local/bin/ai-dev` |

Cada directorio de caso contiene `argv` (los argumentos tras el ejecutable, uno por línea), `stdout`
y `stderr` (byte a byte) y `exit` (código de salida, en decimal, con salto de línea). Los comandos se
ejecutaron en un proyecto desechable con una feature por estado de workflow, avanzadas con
`workflow approve` y `workflow abandon` por el aprobador de fixtures `fixtures@example.invalid`; `state-invalid`
tiene un registro mal formado escrito por el script. El proyecto se borró tras la captura.

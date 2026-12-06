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

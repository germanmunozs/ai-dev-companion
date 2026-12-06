# ai-dev falso

`ai-dev` es aquí un script POSIX `sh` que reproduce casos de fixtures, para que los tests de integración
de NEO nunca ejecuten el ai-dev real (research R17). El contrato es
[contracts/fixtures-and-fake.md](../../specs/001-notch-prototype/contracts/fixtures-and-fake.md);
cambiarlo obliga a cambiar ese archivo y todas las suites de tests que usan el falso.

| Invocación | Comportamiento |
|---|---|
| `version --format json` | reproduce `$FAKE_AIDEV_VERSION_CASE` |
| `workflow state --format json -- <id>` | reproduce `$FAKE_AIDEV_CASES/<id>/`, o `$FAKE_AIDEV_CASES/feature-unknown/` si ese directorio no existe; un id vacío, `.`, `..` o que contiene `/` nunca nombra un caso |
| cualquier otra cosa | una línea de uso en la salida de error, código 2 |

| Variable | Obligatoria | Significado |
|---|---|---|
| `FAKE_AIDEV_CASES` | sí | directorio de casos de `workflow state`, normalmente `fixtures/ai-dev/v0.5.2/workflow-state` |
| `FAKE_AIDEV_VERSION_CASE` | sí | directorio de caso que se reproduce para `version` |
| `FAKE_AIDEV_DELAY` | no | segundos de espera antes de responder |
| `FAKE_AIDEV_ARGV_LOG` | no | archivo al que cada ejecución añade sus argumentos, uno por línea, y luego una línea vacía |

"Reproducir" significa: escribir sin cambios el `stdout` y el `stderr` del caso y salir con el código de
`exit`. El falso no escribe nada más, y nunca dentro del directorio de trabajo.

Los casos escritos a mano, que un ai-dev real no puede producir a voluntad, están en
[synthetic/](synthetic/).

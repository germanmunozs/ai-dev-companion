# ai-dev falso

`ai-dev` es aquí un script POSIX `sh` que reproduce casos de fixtures, para que los tests de integración
de NEO nunca ejecuten el ai-dev real (research R17). Los contratos son
[contracts/fixtures-and-fake.md](../../specs/001-notch-prototype/contracts/fixtures-and-fake.md) de la
spec 001 y, para las formas de watch,
[contracts/fixtures-and-fake.md](../../specs/002-watch-manual-path/contracts/fixtures-and-fake.md) de la
spec 002; las formas `workflow next` y `doctor` vienen de la spec 004
([research E10](../../specs/004-state-engine/research.md)); y las formas de argumentos exactos, de la spec 005
([contracts/adapter-consumption.md](../../specs/005-adapter-fixtures/contracts/adapter-consumption.md)). Cambiarlo obliga a cambiar ese archivo y todas las suites de tests que usan el falso.

| Invocación | Comportamiento |
|---|---|
| `version --format json` | reproduce `$FAKE_AIDEV_VERSION_CASE` |
| `workflow state --format json -- <id>` | reproduce `$FAKE_AIDEV_CASES/<id>/`, o `$FAKE_AIDEV_CASES/feature-unknown/` si ese directorio no existe; un id vacío, `.`, `..` o que contiene `/` nunca nombra un caso |
| `workflow next --format json -- <id>` | la misma búsqueda en `$FAKE_AIDEV_NEXT_CASES` (spec 004) |
| `doctor --format json` | reproduce `$FAKE_AIDEV_DOCTOR_CASE` (spec 004) |
| `workflow guide …`, `setup show …`, `agents --format …`, `agent select …`, `agent run …`, `workflow approve …`, `workflow abandon …` | reproduce el caso que indica la variable de la orden (abajo) si los argumentos son exactamente los del `argv` del caso; si no, la línea de uso, código 2 (spec 005). `agent run`, `approve` y `abandon` solo reproducen archivos: no se ejecuta ni se decide nada |
| `watch --help` | reproduce `$FAKE_AIDEV_WATCH_HELP_CASE` |
| `watch --format json` (exactamente estos 3 argumentos) | reproduce `$FAKE_AIDEV_PROJECT_WATCH_CASE` como la forma con `--feature` de abajo (spec 006) |
| `watch --format json --once` (exactamente estos 4 argumentos) | reproduce `$FAKE_AIDEV_PROJECT_ONCE_CASE` (spec 006) |
| `watch --format json --feature <id>` (exactamente estos 5 argumentos) | reproduce `$FAKE_AIDEV_WATCH_CASES/<id>/stdout` línea por línea, esperando `FAKE_AIDEV_LINE_DELAY` segundos antes de cada línea (una última línea sin terminar queda sin terminar). Después, con `FAKE_AIDEV_WATCH_HOLD` definida, sigue corriendo hasta recibir una señal; ante SIGTERM imprime una línea `watch_stopped` `signal` con el `seq` siguiente y sale con 0. Sin ella, escribe el `stderr` del caso y sale con su `exit`. Un id vacío, `.`, `..` o que contiene `/` reproduce `$FAKE_AIDEV_WATCH_CASES/usage/`; un id sin directorio de caso recibe la línea de uso, código 2 |
| cualquier otra cosa | una línea de uso en la salida de error, código 2 |

| Variable | Obligatoria | Significado |
|---|---|---|
| `FAKE_AIDEV_CASES` | sí | directorio de casos de `workflow state`, normalmente `fixtures/ai-dev/v0.5.2/workflow-state` |
| `FAKE_AIDEV_NEXT_CASES` | para `workflow next` | directorio de casos de `workflow next`, normalmente `fixtures/ai-dev/v0.7.0/workflow-next` |
| `FAKE_AIDEV_DOCTOR_CASE` | para `doctor` | directorio de caso que se reproduce para `doctor`, como `fixtures/ai-dev/v0.7.0/doctor/codex-integration-only` o [synthetic/doctor/all-pass](synthetic/doctor/all-pass/) |
| `FAKE_AIDEV_GUIDE_CASE` | para `workflow guide` | directorio de caso que se reproduce, de `fixtures/ai-dev/v0.7.0/workflow-guide/` o `synthetic/workflow-guide/` |
| `FAKE_AIDEV_SETUP_CASE` | para `setup show` | directorio de caso que se reproduce, de `fixtures/ai-dev/v0.7.0/setup-show/` o `synthetic/setup-show/` |
| `FAKE_AIDEV_AGENTS_CASE` | para `agents --format` | directorio de caso que se reproduce, de `fixtures/ai-dev/v0.7.0/agents/` o `synthetic/agents/` |
| `FAKE_AIDEV_SELECT_CASE` | para `agent select` | directorio de caso que se reproduce, de `fixtures/ai-dev/v0.7.0/agent-select/` o `synthetic/agent-select/` |
| `FAKE_AIDEV_RUN_CASE` | para `agent run` | directorio de caso que se reproduce, de `fixtures/ai-dev/v0.7.0/agent-run/` o `synthetic/agent-run/` |
| `FAKE_AIDEV_APPROVE_CASE` | para `workflow approve` | directorio de caso que se reproduce, de `fixtures/ai-dev/v0.7.0/workflow-approve/` o `synthetic/workflow-approve/` |
| `FAKE_AIDEV_ABANDON_CASE` | para `workflow abandon` | directorio de caso que se reproduce, de `fixtures/ai-dev/v0.7.0/workflow-abandon/`, que no tiene casos sintéticos |
| `FAKE_AIDEV_VERSION_CASE` | sí | directorio de caso que se reproduce para `version` |
| `FAKE_AIDEV_DELAY` | no | segundos de espera antes de responder |
| `FAKE_AIDEV_ARGV_LOG` | no | archivo al que cada ejecución añade sus argumentos, uno por línea, y luego una línea vacía |
| `FAKE_AIDEV_WATCH_HELP_CASE` | para `watch --help` | directorio de caso que se reproduce para `watch --help`, normalmente `fixtures/ai-dev/v0.5.2/watch/help` |
| `FAKE_AIDEV_WATCH_CASES` | para `watch --format json --feature` | directorio de casos de watch nombrados por id de feature; los tests copian un escenario de [synthetic/watch/](synthetic/watch/) o de `fixtures/ai-dev/v0.5.2/watch/` bajo el id que observan |
| `FAKE_AIDEV_PROJECT_WATCH_CASE` | para `watch --format json` | directorio del caso que se reproduce: un caso `project-*` de `fixtures/ai-dev/v0.7.0/watch/` o de [synthetic/watch/](synthetic/watch/) |
| `FAKE_AIDEV_PROJECT_ONCE_CASE` | para `watch --format json --once` | lo mismo, para una lectura |
| `FAKE_AIDEV_ONCE_DELAY` | no | segundos de espera antes de responder solo a `watch --format json --once` (0 si falta) |
| `FAKE_AIDEV_GUIDE_DELAY` | no | segundos de espera antes de responder solo a `workflow guide` (0 si falta) |
| `FAKE_AIDEV_LINE_DELAY` | no | segundos de espera antes de cada línea de watch (por defecto 0) |
| `FAKE_AIDEV_WATCH_HOLD` | no | si está definida, sigue corriendo tras la última línea de watch hasta recibir una señal |

"Reproducir" significa: escribir sin cambios el `stdout` y el `stderr` del caso y salir con el código de
`exit`. El falso no escribe nada más, y nunca dentro del directorio de trabajo.

Los casos escritos a mano, que un ai-dev real no puede producir a voluntad, están en
[synthetic/](synthetic/), y los de watch en [synthetic/watch/](synthetic/watch/).

`ignore-term` es un ayudante de tests aparte, no una forma de ai-dev. Ignora SIGTERM, imprime una línea y
luego duerme hasta que lo matan. `StreamingProcessTests` lo usa para comprobar el plazo antes de SIGKILL;
el test debe esperar su línea antes de detenerlo, porque un SIGTERM anterior a la instalación del trap lo
termina. Vive aquí, fuera de `macos/`, para que el gate G5 siga limpio.

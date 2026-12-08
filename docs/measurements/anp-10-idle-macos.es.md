# Consumo en reposo en macOS (ANP-10)

*English: [anp-10-idle-macos.md](anp-10-idle-macos.md)*

**Resultado: se cumple la meta.** En reposo, NEO y su `ai-dev watch` en vivo usaron en promedio
**0,027 % de CPU** y como máximo **24,5 MB** de memoria, contra una meta de CPU < 1 % y memoria < 150 MB.

## Meta

Según el ticket de Jira ANP-10 ("Medir consumo en reposo en macOS"): CPU en reposo bajo 1 % y memoria
bajo 150 MB, medidos en un Mac con Apple Silicon. El 2026-12-07 el owner eligió medir en su MacBook Pro
M1 Pro en lugar del MacBook Air M2 que nombraba el ticket ("Este MacBook Pro"). La medición en Linux es
ANP-37.

## Entorno

| Elemento | Valor |
|---|---|
| Fecha | 2026-12-08 00:48–01:00 UTC (2026-12-07, 21:48–22:00 hora local) |
| Mac | MacBook Pro (MacBookPro18,3), Apple M1 Pro, 16 GB, pantalla integrada con notch |
| macOS | 27.2.1 (26B131) |
| NEO | Build Release de `dev` en `37bed56` (spec 002 integrada), firmado ad hoc para correr en local |
| ai-dev | v0.6.0 (`67e92c3`), en `~/.local/bin/ai-dev`, encontrado por la búsqueda automática |
| Feature observada | `implemented` en un proyecto de ejemplo creado con `scripts/capture-fixtures.sh --keep-project` |
| Modo de actualización | En vivo: un proceso hijo `ai-dev watch --format json --feature implemented` |

Durante la medición nadie tocó NEO: ni clics, ni el menú, ni cambios de proyecto o de feature. El owner
siguió usando el Mac para otras cosas; solo se miden los procesos de NEO.

## Método

Se usó [`scripts/measure-idle.sh`](../../scripts/measure-idle.sh) con sus valores por defecto:

```bash
scripts/measure-idle.sh OUT 600 120 10
```

- Encuentra el único proceso `NEO` y sus procesos hijos.
- Espera 120 s desde que arranca NEO y luego toma una muestra cada 10 s durante 600 s.
- **CPU:** el tiempo de CPU que da `ps`, dividido por el tiempo transcurrido. 100 % es un núcleo
  completo, la escala de Monitor de Actividad. La cifra que se compara con la meta es el promedio de
  los 600 s; también se muestra el máximo de cada intervalo. `ps` cuenta el tiempo de CPU en pasos de
  10 ms, así que en 600 s la resolución es de unos 0,002 %.
- **Memoria:** el *footprint* físico de `footprint`, que es la columna "Memoria" de Monitor de
  Actividad, con el RSS de `ps` al lado. La meta se compara con el mayor footprint total de NEO y sus
  hijos en una misma muestra. El RSS se muestra como cifra más estricta; incluye bibliotecas del
  sistema compartidas.

## Resultados

| Proceso | CPU promedio | CPU máxima en 10 s | Footprint máximo | RSS máximo |
|---|---|---|---|---|
| NEO | 0,008 % | 0,100 % | 15,0 MB | 60,4 MB |
| `ai-dev watch` | 0,018 % | 0,200 % | 9,5 MB | 12,5 MB |
| **NEO con su hijo** | **0,027 %** | — | **24,5 MB** | **71,0 MB** |

- **CPU:** unas 37 veces por debajo de la meta. NEO usó unos 0,05 s de CPU en 10 minutos; en 54 de sus
  59 intervalos de 10 s no hubo tiempo de CPU medible.
- **Memoria:** unas 6 veces por debajo de la meta por footprint, y unas 2 veces por debajo incluso
  por RSS.
- **`ai-dev watch` consume más que NEO.** Por defecto envía un evento `heartbeat` cada 15 s y revisa el
  entorno con su propio intervalo (contrato de `watch` de ai-dev). Su footprint subió de 6,5 MB a 9,5 MB durante la medición; una medición más larga diría si se
  estabiliza.

Las 59 muestras de cada proceso están en [`anp-10-idle-macos/samples.csv`](anp-10-idle-macos/samples.csv).

## Límites de esta medición

- **Solo el modo en vivo.** Cuando las actualizaciones en vivo están apagadas, NEO ejecuta
  `ai-dev workflow state` cada 30 s. Cada ejecución es un proceso corto que el script no ve si empieza
  y termina entre dos muestras. Ese modo no se midió. Es el respaldo, no el reposo normal.
- **Un solo Mac y una sola medición.** Un M1 Pro tiene más núcleos que un MacBook Air M2. Las cifras de
  CPU usan la escala de un núcleo de Monitor de Actividad, así que deberían ser parecidas en otro Mac
  con Apple Silicon, pero no se comprobó.
- **No se midió la energía.** El gasto de batería (Impacto energético, `powermetrics`) queda fuera; la
  meta del ticket es CPU y memoria.
- **Diez minutos.** Una medición más larga (por ejemplo, una jornada de trabajo) confirmaría que la
  memoria se mantiene estable.

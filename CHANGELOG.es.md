# Registro de cambios

*English: [CHANGELOG.md](CHANGELOG.md)*

Aquí se registran todos los cambios importantes de NEO. El formato sigue
[Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/), y las versiones siguen
[Versionado Semántico](https://semver.org/lang/es/).

## [0.2.0] - 2026-12-20

NEO ahora muestra el más urgente de sus estados para la feature que observa.

### Añadido

- **Un motor de estados con un mapa de prioridades** (ANP-21, spec 004). Del más urgente al menos
  urgente: *Esperando tu revisión*, *Sugerente*, *Indispuesta*, *Celebración*, *Reposo*.
  *Desconocida* sigue ganando cuando el estado no se puede leer.
  - **Sugerente.** En `draft`, `specified`, `planned` o `tasked`, cuando `ai-dev workflow next` dice
    que el siguiente paso es del usuario. El menú lo muestra, por ejemplo "004-login — siguiente paso:
    plan".
  - **Indispuesta.** Cuando falla una comprobación de `ai-dev doctor`, por ejemplo "falla una
    comprobación del entorno: Project Constitution". Que falle `claude-integration` o
    `codex-integration` no cuenta mientras la otra pase.
  - **Celebración**, durante 10 segundos, cuando una persona registra una aprobación con
    `ai-dev workflow approve`. Terminar una feature no es aprobarla: cambiar el estado a `approved` a
    mano no celebra.
  - Cada estado nuevo tiene su propia cara, que se distingue por la forma y no por el color, y su texto
    en inglés y español.
- NEO lee el siguiente paso y el entorno desde `ai-dev watch` cuando la actualización en vivo está
  activa, y desde `ai-dev workflow next` y `ai-dev doctor` cuando consulta cada 30 segundos.
- Dos razones nuevas de *Desconocida*: no se pudo leer de ai-dev el siguiente paso o la comprobación
  del entorno.
- **Consumo en reposo medido** (ANP-10, spec 004): 0,012 % de CPU y 15 MB para NEO con actualización
  en vivo, más 0,025 % de CPU y 11 MB para su `ai-dev watch`, en un MacBook Pro M1 Pro.

### Cambiado

- La app se organiza en Model, ViewModels y Views (MVVM, ADR-007, ANP-38, spec 003), con una
  comprobación de CI que hace cumplir la regla de dependencias. No cambia nada visible.

### Corregido

- Un reinicio de la actualización en vivo en el momento equivocado podía dejar un proceso
  `ai-dev watch` en marcha que nadie usaba, hasta que NEO se cerraba (ANP-18, spec 002).

### Limitaciones conocidas

- La app está firmada ad hoc, no con un Developer ID, y no está notarizada (ANP-29). macOS pide
  confirmar la primera vez que se abre; ver el README.
- NEO observa una feature de un proyecto a la vez.
- NEO todavía no tiene panel, notificaciones ni acciones, así que los estados de agente
  (*Preocupada*, *Trabajando*, *Satisfecha*) existen en el motor pero nunca aparecen en la app
  (ANP-24).
- Las caras de NEO son provisionales hasta el diseño final.

## [0.1.0] - 2026-12-08

La primera versión de NEO para macOS.

### Agregado

- **NEO junto al notch** (ANP-7, spec 001).
  - Aparece en un ala negra a la derecha del notch.
  - En una pantalla sin notch, aparece como una píldora negra arriba, al centro.
  - Se ve en todos los Espacios y sobre las apps a pantalla completa, nunca roba el foco y no tiene
    icono en el Dock.
  - Se reubica cuando cambian las pantallas.
- **El estado real de una feature** (ANP-9, spec 001).
  - NEO lo lee con `ai-dev workflow state --format json`. Nunca usa una shell ni lee los archivos de
    ai-dev.
  - Hay tres caras, que se distinguen por la forma y no por el color: *Esperando tu revisión*,
    *Reposo* y *Desconocida*. *Desconocida* siempre viene con el motivo.
- **Actualización en vivo** (ANP-18, spec 002).
  - NEO sigue a `ai-dev watch --format json` (`ai-dev.watch/v1`), así que un cambio hecho en la
    terminal aparece en unos 2 segundos.
  - Si el proceso de `watch` se detiene, NEO lo reinicia con espera exponencial.
  - Sin actualización en vivo, NEO consulta cada 30 segundos.
- **Encontrar ai-dev** (ANP-15, specs 001 y 002).
  - Búsqueda automática en el `PATH`, `~/.local/bin`, `/opt/homebrew/bin` y `/usr/local/bin`.
  - Una ruta fijada a mano.
  - Una comprobación de que ai-dev es v0.4.0 o posterior y soporta `watch`.
  - Un ítem **Instalar o actualizar ai-dev…**, cuando ai-dev falta, es antiguo o no se puede usar.
- **Un menú**, que se abre con clic derecho o Control-clic.
  - Muestra el estado, el proyecto, el ai-dev en uso y el modo de actualización.
  - Permite elegir el proyecto y la feature, fijar la ruta de ai-dev, actualizar y salir.
- **Accesibilidad e idiomas.** NEO es un botón de VoiceOver cuyo valor es el estado completo; al
  pulsarlo se abre el menú. Todos los textos están en inglés y español, y los mensajes de ai-dev se
  muestran tal cual.
- **Consumo en reposo medido** (ANP-10): 0,027 % de CPU y 24,5 MB de memoria en un MacBook Pro M1 Pro.

### Limitaciones conocidas

- La app está firmada ad hoc, no con un Developer ID, y no está notarizada (ANP-29). macOS pide
  confirmar la primera vez que se abre; ver el README.
- NEO observa una feature de un proyecto a la vez.
- NEO todavía no tiene panel, notificaciones ni acciones.
- La cara de NEO es provisional hasta el diseño final.

[0.2.0]: https://github.com/germanmunozs/ai-dev-companion/releases/tag/v0.2.0
[0.1.0]: https://github.com/germanmunozs/ai-dev-companion/releases/tag/v0.1.0

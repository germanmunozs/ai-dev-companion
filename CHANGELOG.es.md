# Registro de cambios

*English: [CHANGELOG.md](CHANGELOG.md)*

Aquí se registran todos los cambios importantes de NEO. El formato sigue
[Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/), y las versiones siguen
[Versionado Semántico](https://semver.org/lang/es/).

## [0.1.0] - 2026-12-07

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

[0.1.0]: https://github.com/germanmunozs/ai-dev-companion/releases/tag/v0.1.0

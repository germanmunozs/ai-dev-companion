# NEO — ai-dev Companion

*English: [README.md](README.md)*

NEO es un pequeño robot que vive junto al notch de tu Mac y muestra, de un vistazo, el estado de una
feature de un proyecto que usa la CLI [ai-dev](https://github.com/germanmunozs/ai-dev). En una pantalla
sin notch aparece como una píldora negra arriba, al centro.

NEO es un **cliente** de ai-dev: toda la información sale de `ai-dev … --format json`. NEO nunca lee ni
escribe los archivos de ai-dev, y la v0.2.0 nunca cambia el estado de una feature. La próxima versión puede hacerlo, a
través de ai-dev y solo cuando tú lo confirmas.

## Qué hace la v0.2.0

- **Observa una feature de un proyecto.** Eliges ambos desde el menú de NEO.
- **Muestra la más urgente de sus caras,** que se distinguen por la forma y no por el color:
  - *Esperando tu revisión*, cuando la feature está `implemented`;
  - *Sugerente*, cuando `ai-dev workflow next` dice que el siguiente paso es tuyo, en `draft`,
    `specified`, `planned` o `tasked`. El menú dice cuál es;
  - *Indispuesta*, cuando falla una comprobación de `ai-dev doctor`. El menú dice cuál;
  - *Celebración*, durante 10 segundos, cuando una persona registra una aprobación con
    `ai-dev workflow approve`;
  - *Reposo*, cuando nada te necesita;
  - *Desconocida*, cuando el estado no se puede leer. El menú dice por qué.
- **Se actualiza en vivo.** Sigue a `ai-dev watch` (ai-dev v0.4.0 o posterior), así que un cambio
  hecho en la terminal aparece en unos 2 segundos. Cuando no hay actualización en vivo, consulta cada
  30 segundos.
- **Encuentra ai-dev solo.** Lo busca en tu `PATH`, `~/.local/bin`, `/opt/homebrew/bin` y
  `/usr/local/bin`, y también acepta una ruta fijada a mano.
- **Es silencioso.** No tiene icono en el Dock y nunca roba el foco. En reposo, con actualización en vivo,
  se midieron 0,037 % de CPU y 26 MB de memoria, contando su `ai-dev watch`
  ([medición](specs/004-state-engine/evidence.md#t041--idle-measurement-2026-12-19)).
- **En inglés y español,** según el idioma del sistema.

## En la próxima versión

Esto está en el código fuente, pero no en la descarga de la v0.2.0:

- **NEO observa todas las features del proyecto.** Su cara muestra la más urgente, por ejemplo una feature que
  espera tu revisión mientras trabajas en otra.
- **Una burbuja.** Deja el puntero sobre NEO para leer qué feature te necesita y por qué.
- **Un panel.** Haz clic en NEO para abrirlo. Tiene cuatro pestañas: *Ahora* (lo que ai-dev recomienda para la
  feature elegida, con sus comandos listos para copiar), *Features*, *Agentes* y *Entorno*.
- **Aprobar o abandonar desde el panel.** La pestaña *Ahora* tiene **Aprobar…**, para el siguiente paso de la feature
  elegida, y **Abandonar…**, que no se puede deshacer. Cada uno abre un diálogo con el comando exacto de `ai-dev`, y no se
  ejecuta nada hasta que eliges **Confirmar** (⌘Retorno). Después NEO muestra lo que respondió ai-dev; si la respuesta no
  es clara, dice que el resultado es desconocido.
- **Tú decides quién aprueba.** NEO propone el `user.email` de git para el proyecto. Puedes escribir otro en el diálogo, o
  con **Aprobador…** en el menú de NEO. ai-dev lo escribe en el proyecto, junto con tu motivo. No comprueba quién eres.
- **Un atajo global opcional** para abrir el panel. Se fija con **Fijar atajo del panel…** en el menú de NEO. Al
  principio no hay ninguno, y no necesita permisos.
- **Notificaciones.** NEO puede avisarte cuando una feature empieza a esperar tu revisión. Están desactivadas hasta que
  eliges **Activar notificaciones** en su menú, donde también puedes silenciarlas una hora. Un clic en un aviso abre el
  panel con esa feature. No tienen botones, así que desde un aviso no se aprueba nada.

El panel se maneja sin el puntero, y con VoiceOver:

| Tecla | Qué hace |
|---|---|
| ← → o ⌘1 a ⌘4 | Cambia de pestaña. |
| ↑ ↓, Tab, Inicio, Fin | Recorre las filas. ↑ y ↓ también desplazan una fila larga. |
| Retorno o Espacio | Hace lo mismo que el botón de la fila, como elegir una feature. |
| ⌘C | Copia el texto seleccionado, o el comando de la fila. |
| Escape | Cierra el panel y vuelve a la app que estabas usando. |

## Requisitos

- macOS 14 Sonoma o posterior, en Apple Silicon o Intel.
- [ai-dev](https://github.com/germanmunozs/ai-dev#installation-and-requirements) v0.4.0 o posterior,
  para la actualización en vivo.

## Instalación

1. Descarga `NEO-0.2.0-macos.dmg` o `NEO-0.2.0-macos.zip` desde la
   [página de Releases](https://github.com/germanmunozs/ai-dev-companion/releases). `SHA256SUMS` tiene
   sus sumas de verificación. Para comprobar una:

   ```bash
   shasum -a 256 -c SHA256SUMS --ignore-missing
   ```

2. **.dmg:** ábrelo y arrastra **NEO** a **Aplicaciones**. **.zip:** haz doble clic y mueve **NEO.app**
   a `/Applications`.

### Primera vez que lo abres

NEO v0.2.0 todavía no está firmado con un Developer ID de Apple ni notarizado (ANP-29). La primera vez
que lo abres, macOS dice que no puede verificar al desarrollador. Para abrirlo igual:

1. Abre NEO una vez y cierra el aviso que muestra macOS.
2. Abre **Ajustes del Sistema → Privacidad y seguridad**. En *Seguridad*, junto al mensaje sobre NEO,
   haz clic en el botón para abrirlo igualmente (en inglés, **Open Anyway**) y confirma con tu contraseña o Touch ID.
3. Abre NEO otra vez y elige **Abrir**.

En macOS 14 también puedes hacer Control-clic en **NEO.app** en el Finder, elegir **Abrir** y confirmar.

macOS recuerda tu decisión; las siguientes veces NEO se abre directamente.

## Uso

Haz clic derecho en NEO, o Control-clic, para abrir su menú:

| Ítem | Qué hace |
|---|---|
| **Actualizar ahora** | Vuelve a leer el estado de la feature. |
| **Elegir proyecto…** | Elige la carpeta del proyecto. |
| **Feature…** | Fija el id de la feature a observar, por ejemplo `004-login`. |
| **Fijar ruta de ai-dev…** / **Usar búsqueda automática** | Elige un ai-dev a mano, o vuelve a la búsqueda automática. |
| **Instalar o actualizar ai-dev…** | Abre la página de instalación de ai-dev. Aparece solo cuando ai-dev falta, es antiguo o no se puede usar. |
| **Salir de NEO** | Cierra NEO y detiene su `ai-dev watch`. |

El menú también muestra el ai-dev en uso y si la actualización en vivo está activa.

Con VoiceOver, NEO es un botón llamado "NEO" cuyo valor es el estado completo. Al pulsarlo se abre el
menú.

## Privacidad

NEO no envía nada por la red. La única excepción es **Instalar o actualizar ai-dev…**, que abre una
página fija en tu navegador cuando la eliges. NEO guarda su configuración en sus propias preferencias:
el proyecto, la feature y la ruta de ai-dev. No pide ningún permiso. La próxima versión guarda también el aprobador que
fijes para cada proyecto, y pide un permiso, el de las notificaciones de macOS, solo cuando las activas.

## Compilar desde el código

Necesitas Xcode con el SDK de macOS.

```bash
xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' build
```

```bash
scripts/ci-gates.sh
```

`scripts/package-macos.sh OUT` genera el `.zip` y el `.dmg` de la release. El flujo de desarrollo está
descrito en [CLAUDE.md](CLAUDE.md), y las especificaciones están en [`specs/`](specs/).

## Cambios

Ver [CHANGELOG.es.md](CHANGELOG.es.md).

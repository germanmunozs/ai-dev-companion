# ADR-007: Arquitectura MVVM de la app macOS

*English: [adr-007-mvvm-app-architecture.md](adr-007-mvvm-app-architecture.md)*

- **Estado:** Aceptado
- **Fecha:** 2026-12-08
- **Decide:** el owner, el 2026-12-08 ("Sí, apruébalo"; aserción declarada, no autenticada)
- **Jira:** epic ANP-38; historias ANP-39 a ANP-44
- **Copia:** [Confluence, espacio ANP](https://germanmunoz.atlassian.net/wiki/spaces/ANP/pages/1277953).
  Este archivo es la versión normativa; la página de Confluence se mantiene igual que él.

## Contexto

El modelo de NEO ya está bien separado (ADR-005, `CLAUDE.md` §6):

- `NEOCore` es el dominio puro: `NEOStatus`, `StateEngine`, `LiveSession`, `UpdateMode`, `NotchLayout`.
  No tiene E/S.
- `AIDevClient` es la capa de datos: ubicación del binario, ejecución de procesos, cliente de `watch` y
  sondeo de respaldo.

Una revisión de `dev` en `e6c0e5a` (2026-12-07) encontró que la capa de app, `macos/NEO/`, no sigue un
patrón explícito:

1. **No hay un ViewModel único.** El estado que se ve está repartido y duplicado:
   - `StatusRefresher` guarda `status`, `mode` e `inUse`;
   - `NotchViewModel` guarda `status` y `placement`;
   - `NEOHostingView` guarda el valor de accesibilidad;
   - el menú lee `ObservationSettings` directamente.

   Los cambios se empujan con callbacks (`onStatus`) en vez de observarse.
2. **`StatusRefresher` tiene dos papeles.** Orquesta el sondeo, las actualizaciones en vivo y los
   reintentos, que es un servicio, y además es el estado de presentación.
3. **Hay lógica de presentación en las vistas.** `StatusMenu` decide qué ítems aparecen y recibe 12
   parámetros.
4. **Las vistas llaman a servicios.** `TargetDialogs` llama a `StatusRefresher.updateTarget` y lee
   `ObservationSettings`.
5. **`AppDelegate` hace más que componer.** También conecta a mano cada acción del menú con el
   refresher.
6. **Hay código de plataforma mezclado en el modelo.** `StatusRefresher` importa AppKit solo para
   observar `NSWorkspace.didWakeNotification`, y el menú abre URLs y cierra la app con AppKit.

El panel, las notificaciones y las acciones con confirmación que vienen (epics ANP-4 y ANP-5) harían
crecer esta dispersión.

## Decisión

La capa de app sigue **Model-View-ViewModel**, con los frameworks de la plataforma y sin librerías de
terceros.

### Capas

| Capa | Tipos | Reglas |
|---|---|---|
| **Model** | `NEOCore` (dominio) y `AIDevClient` (datos). En el target de la app: `StatusRefresher` como servicio de observación sin estado de presentación, que publica un snapshot (estado, modo de actualización, ai-dev en uso, objetivo); las preferencias (`ObservationSettings`) detrás de un protocolo. | Sin AppKit ni SwiftUI. |
| **ViewModel** | `NEOViewModel`: el estado de la cara, la ubicación, la etiqueta y el valor de accesibilidad, el modo de actualización y el ai-dev en uso. `MenuViewModel`: los ítems del menú como valores (título, habilitado, acción tipada). Ayudantes de presentación como `StatusText`. | En el target de la app. Clases `@MainActor @Observable`. Las acciones del usuario son *intents*: métodos del ViewModel. Importa Foundation, Observation, `NEOCore` y `AIDevClient`; nunca AppKit ni SwiftUI. |
| **View** | `NEOFaceView` (SwiftUI); `NEOHostingView`, `NotchWindowController` y `NotchPanel` (puente con AppKit); `StatusMenu`, que solo convierte ítems en un `NSMenu`; `TargetDialogs`, que solo muestra diálogos y devuelve lo elegido; `ScreenReader`, que solo convierte `NSScreen` en valores de `NEOCore`. | Leen el ViewModel y le envían *intents*. Nunca importan `AIDevClient` ni llaman a un servicio del Model. |
| **Composition root** | `NEOApp` y `AppDelegate`. | Solo crean y conectan objetos. Sin lógica ni closures de menú. |

### Regla de dependencias

View → ViewModel → Model. Nada apunta hacia afuera:

- las vistas no importan `AIDevClient` ni llaman a servicios del Model;
- los ViewModel no importan AppKit ni SwiftUI;
- `NEOCore` importa solo Foundation;
- el composition root puede importar todo, y es la única excepción declarada.

Una puerta nueva de CI (G8, ANP-44) comprueba estas reglas y, cuando falla, nombra el archivo y la regla
rota.

### Eventos y efectos de la plataforma

El Model y los ViewModel quedan libres de AppKit gracias a adaptadores pequeños que crea el composition
root y les pasa:

- **Los eventos del sistema** (el Mac despertó, cambiaron las pantallas) llegan al Model o al ViewModel
  como llamadas o como un `AsyncStream`, desde un adaptador de AppKit. Por ejemplo, la observación del
  despertar sale de `StatusRefresher`.
- **Los efectos** que solo AppKit puede hacer (abrir la página de instalación, cerrar la app, mostrar un
  diálogo) son protocolos que el ViewModel llama y que implementa un adaptador de AppKit.

### Acciones que cambian estado

Cuando NEO tenga acciones que cambian estado (epic ANP-5, `CLAUDE.md` §3 regla 3), el ViewModel decide
que hace falta una confirmación y guarda el comando exacto que se mostrará. La vista solo muestra el
diálogo y devuelve la respuesta. Una vista nunca ejecuta un comando, y Aprobar y Abandonar siguen fuera
del menú.

### Pruebas

- Los ViewModel se prueban con Swift Testing en `NEOTests`, con servicios del Model y adaptadores falsos
  detrás de sus protocolos. Las pruebas no necesitan AppKit.
- El Model conserva sus pruebas: las de `NEOKit` para `NEOCore` y `AIDevClient`, y `StatusRefresherTests`
  para el servicio de observación.
- Las vistas conservan pruebas delgadas de renderizado: `StatusMenuTests` comprueba que los ítems se
  convierten en el mismo `NSMenu`, y `AccessibilityTests` comprueba los textos de VoiceOver.
- G8 se comprueba con una violación hecha a propósito antes de darlo por bueno.

### Sin cambios visibles

Pasar a MVVM no cambia ningún texto, el orden del menú, la salida de VoiceOver, las animaciones ni los
tiempos. Las pruebas actuales siguen pasando, o se reemplazan por pruebas equivalentes del ViewModel, y
después se repite la medición en reposo de ANP-10 (`scripts/measure-idle.sh`).

## Consecuencias

- Una sola fuente del estado de presentación, sin duplicados ni callback `onStatus`.
- Las reglas del menú y las acciones del usuario se prueban sin AppKit.
- El panel y las acciones de ANP-4 y ANP-5 tienen un lugar claro.
- Costo: dos tipos de ViewModel, un protocolo para las preferencias, algunos protocolos de adaptador y la
  migración de las pruebas actuales de la app. La constitución VI exige la aprobación del owner para
  esto; se dio el 2026-12-08.
- Hay que volver a medir la CPU y la memoria en reposo después del cambio (meta de ANP-10: CPU < 1 %,
  memoria < 150 MB).

## Alternativas consideradas

- **Mantener la arquitectura actual.** Funciona hoy, pero el estado duplicado y las vistas que llaman a
  servicios crecerían con el panel y las acciones.
- **The Composable Architecture (TCA) u otra librería.** Agrega una dependencia de terceros y una curva
  de aprendizaje. La constitución VI prefiere los frameworks de la plataforma, y `@Observable` ya cubre
  lo que NEO necesita.
- **MVC clásico de AppKit con controladores más grandes.** Lleva la lógica a clases que dependen de
  AppKit, más difíciles de probar.
- **ViewModels dentro de `NEOKit`.** Serían reutilizables, pero la versión Linux está escrita en otro
  lenguaje, así que nada los reutilizaría. Quedan en el target de la app.

## Referencias

- [`CLAUDE.md`](../../CLAUDE.md) §6 y §7.
- Constitución v1.0.0 (`.specify/memory/constitution.md`), principios III, VI y VII.
- Spec 003 (`specs/003-mvvm-architecture/`), que implementa esta decisión.
- ADR-001 a ADR-006, en el [índice de ADR en Confluence](https://germanmunoz.atlassian.net/wiki/spaces/ANP/pages/1048577).

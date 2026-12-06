# Data Model: NEO Notch Prototype (macOS)

**Feature**: [spec.md](spec.md) · **Research**: [research.md](research.md)

All types below are value types in `NEOCore` (no I/O) unless marked otherwise. Names are the intended
Swift names; fields are listed without implementation detail.

## WorkflowState

The seven canonical ai-dev workflow states, decoded from ai-dev's tokens.

| Case | ai-dev token | Terminal |
|---|---|---|
| `draft` | `draft` | no |
| `specified` | `specified` | no |
| `planned` | `planned` | no |
| `tasked` | `tasked` | no |
| `implemented` | `implemented` | no |
| `approved` | `approved` | yes |
| `abandoned` | `abandoned` | yes |

Validation: any other token is rejected (the report becomes unreadable → *Unknown*).

## SemanticVersion

`major`, `minor`, `patch` (non-negative integers), `preRelease` (optional string), `build` (optional,
ignored in comparisons). Parsed from `vMAJOR.MINOR.PATCH[-pre][+build]`; the leading `v` is required, as
ai-dev prints it. Ordering follows Semantic Versioning precedence (a pre-release sorts before its
release). `minimumSupported = v0.4.0`.

## AIDevVersionReport

Decoded from `ai-dev version --format json`: `schemaVersion` (must be `ai-dev.version/v1`), `version`
(string, parsed into `SemanticVersion`). Other members (`commit`, `go_version`, `platform`, …) are
ignored.

## WorkflowStateReport

Decoded from `ai-dev workflow state --format json -- <id>`.

| Field | JSON member | Presence |
|---|---|---|
| `featureID` | `feature_id` | always |
| `outcome` | `outcome` | always: `state_reported`, `feature_unknown` or `state_invalid` |
| `state` | `state` | only with `state_reported` |
| `terminal` | `terminal` | only with `state_reported` |

Validation (with the exit code, R10): `state_reported` ⇔ exit 0 and `state` present and canonical;
`feature_unknown` or `state_invalid` ⇔ exit 1; `featureID` equals the requested id. Anything else is
unreadable.

## ObservationTarget

What NEO observes; stored in preferences (R14).

| Field | Type | Rule |
|---|---|---|
| `projectPath` | absolute path string, optional | empty or missing → nothing chosen |
| `featureID` | string, optional | empty → nothing chosen; otherwise passed to ai-dev unchanged |

## AIDevInstallation *(AIDevClient)*

`executablePath` (absolute), `fileSize`, `modificationDate` (cache key, R9), `version`
(`SemanticVersion`).

## ProcessResult *(AIDevClient)*

Either `completed(exitCode, standardOutput, standardError)` or a failure: `launchFailed`, `timedOut`,
`outputTooLarge`. A child ended by a signal the runner did not send is `completed` with exit code
`128 + signal number`; after the child exits, reading stops within 1 s even if a grandchild keeps a pipe
open (R7, amended 2026-12-05).

## Observation (input of the state engine)

Swift type: `ObservationResult` (a type named `Observation` would hide Swift's `Observation` module,
which the app's `@Observable` macro needs; amended 2026-12-06, T034/T044).

What one refresh learned, in the order it is learned; the first failing step ends the refresh.

| Step | Possible results |
|---|---|
| Target | `nothingChosen` · `projectFolderMissing` · chosen |
| Locate | `notFound` · found(path) |
| Version | `unreadable` · `tooOld(found)` · supported(version) |
| Query | `report(WorkflowStateReport)` · `failed(exitCode)` · `unreadableOutput` · `timedOut` · `launchFailed` |

## NEOState

The prototype's subset of NEO's states (the other six arrive with ANP-21).

| Case | Meaning |
|---|---|
| `awaitingReview` | the observed feature is `implemented` |
| `idle` | the observed feature is in any other workflow state |
| `unknown` | the state cannot be read; carries an `UnknownReason` |

## UnknownReason

Status texts in English and Spanish (FR-024, amended 2026-12-05); see also the
[ui-surface contract](contracts/ui-surface.md). `<found>` is ai-dev's `version` string verbatim; `<id>`
is the feature id after plain-text sanitization.

| Case | When | English | Spanish |
|---|---|---|---|
| `nothingChosen` | no project or no feature chosen | Choose a project and a feature | Elige un proyecto y una feature |
| `projectFolderMissing` | the chosen folder does not exist or is not a directory | Project folder not found | No se encuentra la carpeta del proyecto |
| `aiDevNotFound` | no executable found (R8) | ai-dev was not found | No se encontró ai-dev |
| `aiDevTooOld(found:)` | version below v0.4.0 | ai-dev `<found>` is older than v0.4.0 | ai-dev `<found>` es anterior a v0.4.0 |
| `aiDevVersionUnreadable` | version report missing, invalid or unparseable; or the version run failed to start or timed out | Could not read the ai-dev version | No se pudo leer la versión de ai-dev |
| `featureUnknown(id:)` | outcome `feature_unknown` | `<id>` does not exist in this project | `<id>` no existe en este proyecto |
| `stateInvalid(id:)` | outcome `state_invalid` | The workflow state of `<id>` is invalid | El estado de workflow de `<id>` no es válido |
| `aiDevFailed(exitCode:)` | exit code 2 (`2`), or the query failed to start (`-1`) | ai-dev failed (exit code `<n>`) | ai-dev falló (código de salida `<n>`) |
| `unreadableOutput` | output undecodable or inconsistent with the exit code, any other exit code, or over 1 MiB | ai-dev returned output NEO cannot read | ai-dev devolvió una salida que NEO no puede leer |
| `timedOut` | no answer within 10 s | ai-dev did not respond | ai-dev no respondió |

## NEOStatus (output of the state engine)

`state` (`NEOState`), `featureID` (optional), `workflowState` (optional, shown verbatim),
`reason` (optional `UnknownReason`). Produced by the pure function
`StateEngine.status(for: Observation) -> NEOStatus`.

```text
nothingChosen | projectFolderMissing | notFound | unreadable | tooOld   -> unknown(reason)
report(state_reported, implemented)                                   -> awaitingReview
report(state_reported, any other state)                               -> idle
report(feature_unknown) / report(state_invalid)                       -> unknown(reason)
failed | unreadableOutput | timedOut | launchFailed                   -> unknown(reason)
```

## ScreenDescriptor and Placement (layout)

`ScreenDescriptor`: `id`, `frame`, `visibleFrame`, `safeAreaTop`, `auxiliaryTopLeft` (optional rect),
`auxiliaryTopRight` (optional rect), `isBuiltin`, `isPrimary`, `menuBarFallbackHeight`. Read from
`NSScreen` by the app; plain values in `NEOCore`. Rectangles are `LayoutRect` values (`Double` edges):
`CGRect` is not `Equatable` with Foundation alone (amended 2026-12-05, T011/T012).

`Placement`: `screenID`, `mode` (`notchWing` or `pill`), `windowFrame`, `cornerRadius`, `faceRect`.
Produced by the pure function `NotchLayout.placement(for: [ScreenDescriptor]) -> Placement?`
(nil only when there is no screen at all).

Invariants (unit-tested): exactly one placement; `windowFrame` lies inside the chosen screen's `frame`;
in `notchWing` mode the window's left edge equals the notch's left edge, its top equals the screen's top,
its height equals the notch height and nothing extends left of or below the notch; in `pill` mode the
window is horizontally centered. `cornerRadius` is `h / 3` for the wing and `h / 2` for the pill
(amended 2026-12-05, T021).

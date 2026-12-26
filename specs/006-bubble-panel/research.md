# Research: Bubble and Panel (macOS)

Checked on 2026-12-21 on the development Mac (macOS 27.3, ai-dev v0.7.0). Nothing was written in a
project.

## P1. One read for the whole project

- **Decision**: NEO learns everything except the guide from one ai-dev command:
  - live: `ai-dev watch --format json`, without `--feature`;
  - polling: `ai-dev watch --format json --once`, which prints one `snapshot` and exits.

  They replace `workflow state`, `workflow next` and `doctor` as reads of the app.
- **Facts**:
  - Both forms exist in v0.4.0, NEO's minimum version (`git grep` on the tag). The contract did not
    change up to v0.8.0.
  - `--once` took 0.02–0.04 s in ai-dev's own repository (20 features, 13.9 KB). At that rate 200
    features need about 140 KB, far below NEO's 1 MiB cap per line and per output.
  - In a folder that is not an ai-dev project, `--once` gives an empty feature list with exit 0. NEO
    then shows "no features", not a failure.
  - When the project folder cannot be read, `--once` prints only `watch_stopped` and exits 1.
- **Rationale**: one decoder and one shape for both paths, so they cannot disagree; one process per poll
  instead of three.
- **Alternatives considered**: polling each feature with `workflow state` and `workflow next` (two
  processes per feature every 30 s, and no way to list the features).
- **Consequence**: an ai-dev whose `watch` command fails altogether now gives Desconocida; before, NEO
  could still poll. Every supported version has `watch`, so this needs a broken installation.

## P2. Order of the features

- **Decision**: NEO keeps the snapshot's order and inserts a `feature_added` by comparing UTF-8 bytes.
- **Fact**: ai-dev sorts ids with Go's `slices.Sort`, which compares bytes
  (`internal/watch/picture.go`). Swift's `String` comparison is by Unicode canonical order and could differ.

## P3. The chosen feature stops being part of the observation

- **Decision**: the live process and the polls depend on the project only. Choosing a feature re-runs the
  engine at once on what NEO already knows, and requests one read (FR-003). It does not restart
  `ai-dev watch`.
- **Consequences**:
  - Results are matched with the current target by project path, not by project and feature. The rule of
    the 2026-12-21 bugfix (late results are ignored) stays, with that key.
  - A chosen feature missing from the snapshot is shown as `featureUnknown`, as `--feature` did.
  - An id such as `--help` or `..` no longer reaches `watch`. It is only compared with the listed ids,
    and passed to `workflow guide` after `--`.
  - An approval is forgotten when the project changes, not when the chosen feature does.

## P4. What counts as unreadable

- **Decision**:
  - *One feature* is unreadable when ai-dev says so: `state_invalid`, or `feature_unknown` for the chosen
    one.
  - *The project* is unreadable when NEO cannot trust the line: malformed JSON, another schema, a missing
    member, an exit code that does not match, a timeout. One malformed feature rejects the whole line, as
    in specs 002 and 004.
- **Rationale**: a broken contract says nothing reliable about the other features either.
- **Consequence**: the reasons `nextStepUnreadable` and `environmentUnreadable` cannot occur any more and
  are removed with their texts. `projectUnreadable(detail)` is added for `watch_stopped` in a `--once`
  read, with ai-dev's `detail` verbatim.

## P5. When the guide is read

- **Decision**: a Model class, `GuideReader`, runs `ai-dev workflow guide --format json -- <id>` only while
  the Now tab is shown. It reads when the tab appears, and again when the project, the ai-dev in use, the
  chosen feature, that feature's state, next step or artifact statuses, or the agent setup changes.
- **Details**:
  - "Refresh Now" reads it again too while the Now tab is shown, so a failed read can be retried.
  - Artifact size and modification time are ignored: otherwise each save of a file would start a process.
  - One read at a time. An answer for an older key is dropped, and the new key is read.
  - While a new answer is on its way for the same feature, the previous one is shown as "updating"; for
    another feature it is cleared. A failure replaces the content.
- **Alternatives considered**: reading every guide in advance (one process per feature, for text that is
  rarely open).

## P6. Windows

- **Decision**: two more `NSPanel`s, borderless and `.nonactivatingPanel`, at NEO's level and with its
  collection behavior.
  - **Bubble**: ignores the pointer (`ignoresMouseEvents`) and can never become key.
  - **Panel**: can become key, never main. It is made key only when the user opens it. Its content is
    created on opening and released on closing, so a closed panel costs nothing.
- **Rationale**: a non-activating panel can take the keyboard while the other app stays active. When it
  closes, that app's window has the keyboard again without NEO doing anything (FR-021).
- **Closing**:
  - Escape and a second click on NEO are NEO's own events.
  - A click elsewhere is seen with a global monitor for mouse-down events, installed only while the panel
    is open. AppKit's header requires Accessibility trust only for *key* events.
  - Losing the keyboard does not close the panel; the specification lists only the three ways above.
- **Dialogs**: the panel hides while one of NEO's dialogs is open and returns afterwards. Otherwise the
  dialog would appear under it, and a click in the system's file picker, which is another process, would
  count as a click outside. The shortcut is ignored until the dialog closes.
- **To verify on hardware first** (M24): the keyboard goes to the panel and back, over a normal and a
  full-screen app. **Fallback**: activate NEO on opening and reactivate the previous app on closing, as the
  menu's dialogs already do (spec 001 R6).
- *Outcome 2026-12-21 (T001)*: the keyboard goes to the panel and back, also over a full-screen app, and
  VoiceOver reads the panel's focused element. No fallback is needed.
- **VoiceOver** (M30): spec 001 found that VoiceOver stays in the front app and does not reach NEO's pill.
  The panel takes the keyboard, so it may be different. If it is not reached, the same fallback applies when
  VoiceOver is on (`NSWorkspace.isVoiceOverEnabled`, public).

## P7. Position and size

- **Decision**: a pure function in `NEOCore`, `PanelLayout`, places both windows from NEO's `Placement`:
  4 pt under NEO, centered on NEO's face, moved sideways to stay 8 pt inside the display's visible area.
  - Panel: 400 × 260 pt, smaller only when the display's visible area is.
  - Bubble: the width of its text, at most 400 pt, one line cut in the middle with "…", since the reason is at the end.
- **Rationale**: testable without hardware, as `NotchLayout`.

## P8. Keyboard inside the panel

- **Decision**: the ViewModel owns the selected tab and the highlighted row, and turns each key into an
  intent. The view forwards key presses and draws the highlight.
- **Rationale**: on macOS, SwiftUI buttons take the Tab key only when the user has turned on *Keyboard
  navigation* in System Settings. FR-018 must hold without that setting, and a key map in the ViewModel can
  be tested.
- Every tab is a list of rows, so one key map covers all: see [contracts/ui-surface.md](contracts/ui-surface.md).
- **Alternatives considered**: `@FocusState` per control (depends on the setting; not testable without UI
  tests).

## P9. The global shortcut

- **Decision**: `RegisterEventHotKey` with `kEventHotKeyExclusive`, in one file, `Views/PanelHotKey.swift`,
  behind the protocol `PanelHotKeyRegistering`. No other file may import Carbon: gate G8 gains rule A6.
- **Facts** (a small program without a window, run twice at once, using F19 so no real shortcut was
  touched):
  - it registers with status 0 and needs no permission, also with only Option or only Command;
  - a combination already registered *exclusively*, by the same or another process, gives −9878
    (`eventHotKeyExistsErr`);
  - without the exclusive option the second registration succeeds in silence.
- **Limit**: a shortcut that another app registered without the exclusive option, or one that macOS itself
  uses, such as ⌘Space, may not be reported. NEO can only report what the system refuses. The dialog tells
  the user to try the shortcut.
- **Order**: register the new one first, release the old one only after success, so a failure keeps the
  previous one (FR-020). At launch, a stored shortcut that cannot be registered stays stored and the menu
  says that it is not working.
- **Recording**: a dialog with a field that listens to NEO's own key events, so no permission is needed.
  The key is stored as key code, modifiers and the label shown when it was recorded.
- **Constitution**: principle IV asks for public, documented interfaces. This function is public,
  documented in the SDK header and not deprecated there, so no exception to the constitution is needed. The
  exception is to `CLAUDE.md` rule 8, which lists only AppKit, SwiftUI and Foundation.

## P10. Copying a command

- **Decision**: a template can be selected with the pointer, or copied with ⌘C or its Copy button. What is
  copied is exactly what is shown: the text after `PlainText.singleLine`.
- **Rationale**: a line break hidden in a command would run it when pasted into a terminal. With one line,
  the user always presses Return themselves.
- ai-dev's multi-line texts keep their line breaks through a new `PlainText.multiline`, which replaces every
  other control and bidirectional character, as `singleLine` does.

## P11. Forcing the polling path in manual checks

- **Decision**: a wrapper script outside the repository, set as the ai-dev path by hand, which answers
  `watch --format json` with one `watch_stopped` `watch_unavailable` line and passes everything else to the
  real ai-dev. It replaces spec 004's "ai-dev without `watch`", which now gives Desconocida (P1).

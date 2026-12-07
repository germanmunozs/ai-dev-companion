# Implementation Plan: Live Updates with `ai-dev watch` and a Manual ai-dev Path (macOS)

**Branch**: `feature/002-watch-manual-path` | **Date**: 2026-12-06 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/002-watch-manual-path/spec.md` (approved 2026-12-06).

**Jira**: ANP-18, ANP-15 (rest), epic ANP-3.

**Status**: Approved by the owner on 2026-12-06 ("Sí, apruebo"; declared, unauthenticated assertion).

## Summary

NEO keeps one `ai-dev watch --format json --feature <id>` process per observed target. It decodes the
NDJSON events in a pure module, follows `seq` and resyncs, and shows a change within 2 seconds. When live
updates fail or are unavailable, it falls back to spec 001's 30-second `workflow state` polling, with an
exponential-backoff restart. The user can set the ai-dev executable by hand. The menu shows which ai-dev
is in use and the update mode, and offers ai-dev's installation page when ai-dev is missing or unusable.

Pure logic (event decoding, the session state machine, the backoff, the mode) goes in `NEOCore`.
Processes (a streaming runner, the supervisor, the watch probe, the manual path) go in `AIDevClient`.
The app target wires the stream into spec 001's refresher and menu. Real ai-dev v0.5.2 watch output,
captured into fixtures, plus synthetic event sequences and an extended fake, drive the tests. Decisions
and the probe of the real ai-dev are in [research.md](research.md).

## Technical Context

**Language/Version**: Swift 6 language mode, strict concurrency (Swift 6.4, Xcode 27); package
`swift-tools-version: 6.0`. Unchanged from spec 001.

**Primary Dependencies**: Apple frameworks only:
- Foundation
- AppKit (`NSOpenPanel`, `NSWorkspace.open`)
- SwiftUI
- `os` (`Logger`, `OSAllocatedUnfairLock`)

No third-party packages.

**Storage**: `UserDefaults` in NEO's domain. Adds `aidev.manualPath`.

**Testing**: Swift Testing.
- Package (`swift test`):
  - decoder, session and backoff against real and synthetic NDJSON;
  - streaming runner, supervisor and probe through the fake ai-dev;
  - injected short timings.
- App bundle `NEOTests`:
  - refresher rules W6;
  - new menu items in both languages;
  - settings;
  - new strings.
- Manual checks M10–M17 ([quickstart.md](quickstart.md)).

**Target Platform**: macOS 14 or later, Apple Silicon and Intel.

**Project Type**: desktop agent app plus a local Swift package (unchanged).

**Performance Goals**:
- A change is shown within 2 s of ai-dev printing it.
- No `workflow state` polls while live.
- No process started in 5 idle minutes other than the live one.

**Constraints**:
- From spec 001: no shell; argv only, with the feature id as its own element; no ai-dev file access and no
  file watching by NEO; no network traffic of NEO's own.
- One live process at a time.
- 1 MiB per line.
- 45 s stall limit.
- Backoff from 1 s to 300 s.
- No orphan process after quit.

**Scale/Scope**:
- One project and one feature; three faces.
- About 8 new source files and 8 new test files.
- About 20 real and synthetic watch fixture cases.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-checked after Phase 1 design.*

| Principle | Status | How this plan complies |
|---|---|---|
| I. Specification First | Pass | The spec was approved 2026-12-06 and traces ANP-18 and ANP-15. The owner's answers Q1–Q3 are in the spec. Planning decisions are in research W1–W14. |
| II. ai-dev Owns Workflow State | Pass | Changes arrive only through `ai-dev watch` (CLAUDE.md rule 1). NEO adds only the read-only `watch --help` and `watch --format json --feature <id>` ([contract](contracts/ai-dev-watch-consumption.md)). It ignores unknown members and types, and every failure falls back to polling or *Unknown*. The `seq` and resync rules follow the contract. |
| III. Human Authority | Pass | No state-changing command. A recorded approval shows *Idle* (Q1), so NEO claims nothing. |
| IV. Security and Privacy | Pass | Argv only, with the id as its own element; no `--feature=<id>` concatenation. ai-dev's `detail`/`remedy` and paths go through `PlainText`. The only URL is a fixed constant, opened by the browser on the user's click (Q3). The new static gate shows no network API and no file-watching API. |
| V. Native, Quiet, Accessible | Pass, spec 001 exception unchanged | `NSOpenPanel`, menu lines, English and Spanish. The live process sleeps between events, and NEO skips polling while live. Spec 001's VoiceOver exception (ANP-32) still applies and gets no worse: the new information is menu text. |
| VI. Simplicity and YAGNI | Pass | No dependency and no new module. NEO decodes only the members it uses. The new streaming runner exists because `ProcessRunner`'s timeout and collect-until-exit model cannot serve a long-lived child (W3). A one-protocol seam (`LiveUpdating`) lets `NEOTests` drive the refresher without processes; the simpler alternative, real processes in app tests, would be slow and flaky. |
| VII. Testable by Design | Pass | The decoder, session and backoff are pure and tested against real captured events. The supervisor is tested through the fake with injected timings. Hardware and real-ai-dev behavior is covered by M10–M17. |
| VIII. AI-Assisted Engineering | Pass | Claude Code implements from tasks.md, and an independent `/code-review` runs before the single PR into `dev` (branch-per-spec). |

**Post-design re-check (after Phase 1)**: Pass. The design adds no dependency and no module. The only
ai-dev commands are the four of the [contract](contracts/ai-dev-watch-consumption.md), and the spec needed
no change. One contract discrepancy in ai-dev itself (W12) is reported to the owner; NEO handles it without
a special case.

**Post-implementation re-check (G10, T060, 2026-12-07)**: Pass, against the finished code.

- I: three owner decisions taken during implementation are in the spec's *Clarifications* (a rejected id is
  not retried by a poll; a read that finds the ai-dev unusable restarts live updates; a `seq` gap restarts
  the live process), each with research, data-model and contract updates, and listed in evidence.md.
- II: the only ai-dev commands in the code are `version`, `workflow state`, `watch --help` and
  `watch --format json --feature <id>` (T055 `grep`); G6 finds no ai-dev file and no file-watching API.
  Every failure ends in polling or *Unknown*.
- III: no state-changing command (G5).
- IV: argv only, the id its own element; ai-dev text and paths through `PlainText`; the installation page
  is the only URL; G5 finds no network API; the Release build has the hardened runtime, no App Sandbox
  entitlement and no usage-description key (T055).
- V: menu items are plain `NSMenuItem`s in English and Spanish; no polling while live. Idle CPU and memory
  were not measured in this feature (ANP-10 is out of scope); spec 001's VoiceOver exception is unchanged.
- VI: no dependency and no module. Additions beyond the plan: `PlainText.truncatedMiddle` and the injected
  `applyAIDevPath` closure (evidence.md *Deviations*).
- VII: 89 NEOCore and 81 AIDevClient tests, and the app tests, pass through `scripts/ci-gates.sh`; M10–M14
  were run on hardware with the owner, M15 and M17 remain.
- VIII: `/code-review` (G9) found six issues, all fixed with tests written first (evidence.md).

## Quality Gates

Gates G1–G10 are as in spec 001, run by `scripts/ci-gates.sh` (G1–G7) and by hand (G8–G10), with these
changes:

| Gate | Change |
|---|---|
| G3 Package tests | adds the watch decoder, `LiveSession`, `Backoff`, `StreamingProcess`, `LiveUpdater`, the probe and the manual locator; every real and synthetic watch case is covered |
| G5 No shell, no state-changing command | adds a check that no network API appears in `macos/` |
| G6 No ai-dev files | adds a check that no file-watching API appears in `macos/` |
| G7 App tests | adds the refresher's live rules, the new menu items and strings in English and Spanish, and the manual-path setting |
| G8 Hardware checks | M10–M17 of [quickstart.md](quickstart.md) |

New static checks (each must print nothing). They are added to `scripts/ci-gates.sh`:

```bash
grep -rnE 'URLSession|NWConnection|NSURLConnection|CFStream|URLRequest' macos/NEO macos/NEOKit/Sources
grep -rnE 'FSEvent|DispatchSource\.makeFileSystemObjectSource|kqueue|NSFilePresenter' macos/NEO macos/NEOKit/Sources
```

## Project Structure

### Documentation (this feature)

```text
specs/002-watch-manual-path/
├── spec.md
├── plan.md              # this file
├── research.md          # W1–W14, probe of the real ai-dev v0.5.2
├── data-model.md
├── quickstart.md        # M10–M17
├── contracts/
│   ├── ai-dev-watch-consumption.md
│   ├── fixtures-and-fake.md
│   └── ui-surface.md
├── checklists/requirements.md
├── evidence.md          # during implementation
└── tasks.md             # /speckit-tasks
```

### Source Code (changes only)

```text
scripts/
├── capture-fixtures.sh               # + watch cases (W13)
└── ci-gates.sh                       # + network and file-watching greps
fixtures/
├── ai-dev/v0.5.2/watch/<case>/       # real NDJSON (README.md / README.es.md updated)
└── fake-ai-dev/
    ├── ai-dev                        # + watch --help, watch --format json --feature <id>
    ├── README.md / README.es.md
    └── synthetic/watch/<case>/       # + README.md / README.es.md
macos/NEOKit/Sources/
├── NEOCore/
│   ├── WatchEvent.swift              # new: decoder (W2)
│   ├── LiveSession.swift             # new: seq/resync state machine (W4)
│   ├── Backoff.swift                 # new (W5)
│   ├── UpdateMode.swift              # new: UpdateMode, AIDevSource, AIDevInUse (W11)
│   ├── AIDevReports.swift            # + validation of a state object without an exit code
│   ├── Observation.swift             # + manualAIDevUnusable
│   ├── NEOStatus.swift               # + UnknownReason.manualAIDevUnusable
│   └── StateEngine.swift             # + mapping of the new reason
└── AIDevClient/
    ├── StreamingProcess.swift        # new (W3)
    ├── LiveUpdater.swift             # new: supervisor (W5)
    ├── ChildProcessRegistry.swift    # new (W10)
    ├── ProcessRunner.swift           # + registers its children (W10)
    ├── AIDevLocator.swift            # + manual path (W8)
    └── AIDevClient.swift             # + setManualPath, prepareLive, watch probe (W7)
macos/NEOKit/Tests/
├── NEOCoreTests/                     # + WatchEventTests, LiveSessionTests, BackoffTests
└── AIDevClientTests/                 # + StreamingProcessTests, LiveUpdaterTests, probe and manual locator tests
macos/NEO/
├── NEOApp.swift                      # + LiveUpdater wiring, terminateAll on quit
├── StatusRefresher.swift             # + live stream via a small `LiveUpdating` protocol, mode, poll rules (W6)
├── StatusMenu.swift                  # + ai-dev line, mode line, path items, install item
├── TargetDialogs.swift               # + ai-dev file picker
├── ObservationSettings.swift         # + aidev.manualPath
├── StatusText.swift                  # + new texts
└── Localizable.xcstrings             # + English and Spanish
macos/NEOTests/                       # + refresher live rules, menu items, settings, texts
```

**Structure Decision**: same layout as spec 001 (CLAUDE.md §7). Dependencies point inward: app →
`AIDevClient` → `NEOCore`. No new module or directory outside `fixtures/` subfolders.

## Risks

| Risk | Impact | Mitigation |
|---|---|---|
| A slow poll overwrites a newer live state | Medium | W6 discard rule, tested in `NEOTests` |
| Orphan `ai-dev watch` after a NEO crash | Low | ai-dev exits when its standard output closes, at the next heartbeat (≤ 15 s); W10 covers normal quit; M15 |
| Restart storm when ai-dev keeps failing (e.g. W12) | Low | backoff up to 300 s; polling keeps the face right |
| Fake timing makes tests flaky | Medium | injected timings with generous upper bounds; the latency is asserted against the fake's printed line, and hardware latency is checked by hand in M10 |
| Real capture of `approval-live` is timing-dependent | Low | the capture script waits for the snapshot line before approving and checks the expected event types, failing loudly otherwise |
| ai-dev's text for `detail`/`remedy` is long | Low | truncated in the menu like other lines; full text in the log |

## Complexity Tracking

No constitution violations; nothing to justify.

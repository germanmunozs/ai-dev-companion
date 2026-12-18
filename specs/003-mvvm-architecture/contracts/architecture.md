# Contract: App Architecture Rules and Gate G8 (spec 003)

This contract is what G8 enforces and what reviewers check. It implements ADR-007's dependency rule:
View → ViewModel → Model. The user-facing surface (menu, dialogs, VoiceOver, texts) is still defined by
`specs/001-notch-prototype/contracts/ui-surface.md` and spec 002's additions, and **does not change**.

## Layers by folder

Every `.swift` file under `macos/NEO/` MUST be in exactly one of the folders below (rule **A0**).

| Folder | Layer | Rules (G8 id) |
|---|---|---|
| `macos/NEO/App/` | Composition root | Any import; the declared exception. |
| `macos/NEO/Model/` | Model, app part | **A1**: no `AppKit`, `SwiftUI` or `Cocoa` import. |
| `macos/NEO/ViewModels/` | ViewModel | **A2**: no `AppKit`, `SwiftUI` or `Cocoa` import. |
| `macos/NEO/Views/` | View and AppKit adapters | **A3**: no `AIDevClient` import. **A4**: no reference to `StatusRefresher`, `ObservationSettings`, `ObservationPreferences`, `LiveUpdater` or `LiveUpdating`. |
| `macos/NEOKit/Sources/NEOCore/` | Domain | **A5**: the only import allowed is `Foundation`. |

An import is any line that matches, after optional attributes such as `@preconcurrency` or
`@testable`, one of these forms:

- `import M`;
- `import M.Sub`;
- `import <kind> M.Symbol`, where `<kind>` is one of `struct`, `class`, `enum`, `protocol`,
  `typealias`, `func`, `let` or `var`.

Comments are not imports. Test targets (`macos/NEOTests/`, `macos/NEOKit/Tests/`) are not checked.

## Messages

Each violation prints one line to standard output. The scripts exit with these codes:

```text
G8 FAIL: <path>:<line>: <rule id> <rule text> (ADR-007)
```

| Script | Exit 0 | Exit 1 | Exit 2 |
|---|---|---|---|
| `scripts/check-architecture.sh [ROOT]` | No violations; it prints `G8 architecture rules: OK`. | At least one violation. | Usage error, or `ROOT` has no `macos/NEO`. |
| `scripts/test-architecture-gate.sh` | Every deliberate violation added a new line with its own rule id, and the commented import added none. | At least one case was not caught as expected. | — |

These are the rule texts:

| Rule | Text |
|---|---|
| A0 | `file is outside App/, Model/, ViewModels/ and Views/` |
| A1 | `a Model file imports AppKit, SwiftUI or Cocoa` |
| A2 | `a ViewModel imports AppKit, SwiftUI or Cocoa` |
| A3 | `a view imports AIDevClient` |
| A4 | `a view refers to a Model service type` |
| A5 | `NEOCore imports something other than Foundation` |

## Deliberate violations (self-test)

`test-architecture-gate.sh` works on a temporary copy of `macos/NEO` and `macos/NEOKit/Sources/NEOCore`
and never edits the working tree.

1. It runs the checker on an untouched copy and keeps its output as the baseline.
2. On a fresh copy for each case, it adds one violation and runs the checker again. The case passes when
   the checker exits 1 and its output has a **new** line, not in the baseline, with the expected rule id
   and the modified file. The commented import passes when no new line appears.

The self-test therefore passes whether or not the real tree is clean. That the real tree is clean is
checked by `check-architecture.sh` itself, the second half of G8.

The cases:

| Case | Rule expected |
|---|---|
| `macos/NEO/Stray.swift` containing `import Foundation` | A0 |
| `import AppKit` appended to a `Model/` file | A1 |
| `@preconcurrency import SwiftUI` appended to a `ViewModels/` file | A2 |
| `import struct AppKit.NSColor` appended to a `ViewModels/` file | A2 |
| `import AIDevClient` appended to a `Views/` file | A3 |
| `let _: StatusRefresher? = nil` appended to a `Views/` file | A4 |
| `import os` appended to a `NEOCore` file | A5 |
| `// import AppKit` appended to a `ViewModels/` file | none: it must pass |

## In CI

`scripts/ci-gates.sh` runs **G8 Architecture rules** after G5/G6 and before G7. G8 runs the self-test
first and then `check-architecture.sh` on the real tree. CI (`.github/workflows/ci.yml`) already runs
the script on every pull request into `dev` or `main`, so the workflow needs no change. `CLAUDE.md` §8
documents G8.

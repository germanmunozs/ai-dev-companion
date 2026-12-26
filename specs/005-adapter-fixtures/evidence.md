# Evidence: Spec 005

Each task in [tasks.md](tasks.md) is marked `[X]` only with its evidence here.

## Phase 1: real fixtures (2026-12-20)

### T001 — seven new sections in `scripts/capture-fixtures.sh`

**What was added:**
- **The seven sections**: `agents/`, `setup-show/`, `workflow-guide/`, `agent-select/`,
  `agent-run/`, `workflow-approve/` and `workflow-abandon/`. They run after `doctor/` and before
  `watch/`, and every case is checked with `check_case` for its exit code and outcome.
- **Copies of the project**: `configured-warning`, `configured`, `configuration-invalid` and
  `gates`. They are made with `cp -R` before any spec 005 change, and removed by the `EXIT` trap.
- **Configurations**: written with `setup apply`. Only `configuration-invalid` writes
  `.ai-dev/agents.json` by hand, in its copy.
- **The unavailable agent**: taken from the `agents/listing` just captured. If there is none, the
  script stops.
- **Agent runs**: all three `agent run` cases fail before launch, and standard input is
  `/dev/null` for every case. `missing-instruction` passes no instruction to `claude-code`, and no
  case passes an instruction to an available agent.

**Helpers:**
- `build_to <id> <state>` generalizes `build_feature`.
- `transition` acts on `$work`, which is the throw-away project unless a section sets it to a copy.

**Check:** `sh -n scripts/capture-fixtures.sh` passed.

### T002 — the `~` path and the privacy check

- The README's command line shows `~/.local/bin/ai-dev`.
- The privacy check fails the capture if anything captured contains any of these:
  - `$HOME`;
  - the user name, matched as a whole word;
  - the path of the project copies;
  - an e-mail address other than `fixtures@example.invalid`;
  - a `-----BEGIN` line.
- It also fails on the throw-away project's path, except in `watch/`.
  - **Finding**: `watch/` events carry the throw-away project's path in `project`, a random
    temporary directory (`/private/var/folders/…/T/neo-fixtures.*`) with no personal data. Tests
    never compare it.
  - The check exempts `watch/` for that path only, and research F10 now records this.
- **Pre-existing, outside v0.7.0**: the command line in `fixtures/ai-dev/v0.5.2/README.md` and
  `README.es.md` showed a personal path, committed in spec 001. The owner approved the fix ("Sí,
  cámbiala", 2026-12-21), and both now show `~/.local/bin/ai-dev`. The old text stays in the public
  Git history.

### T003 — README generators

- The English and Spanish READMEs gain a spec 005 section, with one table per command.
- The doctor section now says that the coding-agent check's detail lists the agents installed on the
  capturing Mac.

### T004 — capture with ai-dev v0.7.0

The capture was run as:

```
scripts/capture-fixtures.sh "$HOME/.local/bin/ai-dev"
→ Captured ai-dev v0.7.0 into …/fixtures/ai-dev/v0.7.0   (exit 0; run twice)
```

The ai-dev used was `v0.7.0`, commit `c4e6b47951f765e4ec334934ad49338e08dab956`, `darwin/arm64`.

**New cases, all passing their `check_case`:**

| Folder | Cases |
|---|---|
| `workflow-guide/` | 13 |
| `setup-show/` | 5 |
| `agents/` | 2 |
| `agent-select/` | 5 |
| `agent-run/` | 4 |
| `workflow-approve/` | 9 |
| `workflow-abandon/` | 6 |

That is 44 cases in all. The unavailable agent used was `factory-droid`.

**The three `agent-run` results:**
- `execution_failed` `"instruction required"`;
- `execution_failed` `"agent unavailable: factory-droid not found on PATH"`;
- `execution_failed` `"unsupported agent: no-such-agent"`.

**Changes to existing cases** (`git diff --stat fixtures/`: 10 files):
- README date, and the new sections.
- `watch/*` time and project path, and `approval-live` timing. These are the documented variations.
- `doctor/*`: the coding-agent check's detail now lists `opencode` as well
  (`claude-code, codex-cli, gemini-cli, opencode`). The cause is the `PATH` of the shell that ran the
  capture, not a new installation (see T019). The README documents it.

**No other differences**, and no leftovers:
- `git status --short fixtures/` shows the seven new folders untracked and nothing else.
- No `neo-fixture*` directory was left in `$TMPDIR`.
- `grep -rlE "$HOME|<user>" fixtures/ai-dev/v0.7.0` found nothing.

**Existing tests with the new fixtures:** `swift test --package-path macos/NEOKit` passed.
- 151 tests in 13 suites.
- 93 tests in 7 suites.

## Phases 2 and 3: read-only decoders (2026-12-21)

### T005 — test support

`Fixtures.caseNames(_:_:)` lists the case directories of a command. `Fixtures.mutated(_:_:)` changes one
case's JSON object. The v0.7.0 root already existed (`Fixtures.realV070`).

### T006 — synthetic cases

Twelve cases, generated from the real v0.7.0 outputs with one change each (`selection-inconsistent` and the
other `agent-select` cases are written from the contract). T016 writes their README rows.

| Case | Contract line | Expected |
|---|---|---|
| `workflow-guide/unknown-schema-version` | common rule 4 | unreadable |
| `workflow-guide/unknown-outcome` | common rule 2 | unreadable |
| `workflow-guide/outcome-exit-mismatch` | common rule 2 | unreadable |
| `workflow-guide/missing-statement` | guide: `statement` always R | unreadable |
| `workflow-guide/extra-member` | unknown members are ignored | report |
| `setup-show/unknown-schema-version` | common rule 4 | unreadable |
| `setup-show/wrong-command` | setup: `command` is `show` | unreadable |
| `setup-show/source-on-invalid` | setup table, `configuration_invalid` | unreadable |
| `agents/unknown-availability` | agents: `availability` | unreadable |
| `agent-select/selection-inconsistent` | agent select table | report |
| `agent-select/selected-with-mapped-id` | agent select table, `role_selected` | unreadable |
| `agent-select/missing-source` | agent select: `source` always R | unreadable |

### T007, T008 — tests first

`GuideReportTests` and `SetupReportTests` were written before the decoders. The test build failed only
because the types did not exist (`cannot find 'SetupReport' in scope`, and the like). Both suites compare the
case directories with their expected-result tables, so a case without an expectation fails (SC-001).

### T009, T010 — decoders

- `GuideReport.swift` and `SetupReport.swift`. `jsonObject` in `AIDevReports.swift` is now internal, so
  both can use it; its behavior is unchanged.
- **Names**: the entry points are `<Report>.interpret(…)`, like specs 001 and 004, not the
  `decode…` functions the tasks first named. `tasks.md` and `data-model.md` were updated.
- **Gate G5 and the JSON member `agent`**: the reports have a member with that name, and G5 rejects the
  quoted word in NEO's sources. The decoders name it through an enum case, with a comment that says why.
  G5 exists to keep NEO from running the command, and no argument list was added.

`swift test --package-path macos/NEOKit`: 168 tests in 15 suites and 93 tests in 7 suites passed (151 and
93 before).

## Phase 4: action decoders (2026-12-21)

### T011 — synthetic cases

Ten cases written from the contracts. T016 writes their README rows.

| Case | Contract line | Expected |
|---|---|---|
| `agent-run/agent-succeeded` | agent run table; `explanation` may be empty | report |
| `agent-run/agent-failed` | agent run table | report |
| `agent-run/outcome-exit-mismatch` | common rule 2 | unreadable |
| `agent-run/missing-explanation` | agent run table, `explanation` R | unreadable |
| `workflow-approve/state-conflict` | approve/abandon table | report |
| `workflow-approve/persistence-failed` | approve/abandon table | report |
| `workflow-approve/committed-then-exit-2` | common rule 1, research F7 | outcome unknown |
| `workflow-approve/unknown-outcome` | common rule 2 | unreadable |
| `workflow-approve/reason-without-request` | `reason` R iff supplied | unreadable |
| `workflow-approve/extra-member` | unknown members are ignored | report |

`committed-then-exit-2` has ai-dev's report-failure line on standard error (`write workflow gate report:
…`), not the `committed, but …` warning the task first named: ai-dev's contract says that warnings never
change the exit code.

### T012 — tests first

`ActionReportsTests` was written before the decoders. The test build failed only because the types did not
exist (`cannot find 'AgentRunResult' in scope`, and the like).

### T013 — decoders

- `ActionReports.swift`, with `interpret(…)` entry points like the other reports.
- Found while reading ai-dev's 006 contract again: `artifacts_missing` is also reachable only by
  `approve`, so it is unreadable under `abandon`, like `target_unsupported`. NEO's contract says so now.
- `.failed` is not "not applied" either: an approval whose process died can have been committed. The doc
  comment of `GateResult` and the contract say that NEO must read the state again.

`swift test --package-path macos/NEOKit`: 177 tests in 16 suites and 93 tests in 7 suites passed.

## Phase 5: the fake ai-dev and its docs (2026-12-21)

### T014 — tests first

`FakeAIDevReplayTests` finds the cases by listing the seven folders, so a new case is covered without
editing the test. Before the fake changed, all 66 cases failed (44 real and 22 synthetic). The suite also
checks that:
- other arguments than the case's own get the usage line and exit 2;
- ids, roles and targets come after `--`, and only known options come before it;
- no real `agent-run` case gives an instruction to an agent the listing reports as available;
- no argument holds a home directory.

### T015 — seven forms in the fake

- One variable per command names the case directory. The fake replays it only when the arguments are exactly
  those in the case's `argv`.
- **Change from the task**: it first asked for a lookup by feature id or role for `guide` and
  `agent select`. That could not reach cases such as `agent-unavailable`, which asks for `tasked`.
  `tasks.md` was updated.

### T016 — READMEs

`fixtures/fake-ai-dev/README.md` and `synthetic/README.md`, with their Spanish versions. Each of the 22
synthetic cases has its row in both languages, with its rule and result.

### Result

- `swift test --package-path macos/NEOKit`: 177 tests in 16 suites and 98 tests in 8 suites passed. The 66
  cases replay byte for byte (SC-006).
- `swift format lint --strict` and `scripts/check-architecture.sh` passed.

## Phase 6: polish (2026-12-21)

### T017 — `CLAUDE.md` §4

Added `agent select`, the `{code, value}` reasons of `setup show`, and the meaning of exit 2 from
`approve` and `abandon`.

### T018 — gates

- **First run: failed in G3.** Three existing tests of `AIDevClientNextDoctorTests` and `AIDevClientTests`
  failed. Two reported `versionUnreadable`, all three after about 2 s, which is the time limit they give
  each fake process.
- **Cause not proven.** It did not happen again in 5 plain runs, nor in 14 runs under CPU load that
  alternated with and without the new replay suite (7 each).
- **Mitigation**: `FakeAIDevReplayTests` is now `.serialized`, so its roughly 80 processes no longer start
  in a burst next to those tests.
- **Second run: G1–G8 passed** with the script unchanged: 177 and 98 package tests, app build and app tests
  with 0 warnings.
- `git diff --stat dev -- macos/NEO macos/NEOTests macos/NEO.xcodeproj scripts/ci-gates.sh` is empty.

### T019 — quickstart C1 and C2

**C1.**
- Captured twice again with ai-dev v0.7.0. The privacy check passed, and the search for personal data
  printed `clean`.
- The first capture reported `opencode` as unavailable in `agents`, `setup-show` and `doctor`. It is
  installed in `~/.opencode/bin`, which that shell did not have on its `PATH`. The README text said
  "installed on the capturing Mac"; the script now says that the `PATH` decides.
- With that directory on the `PATH`, every new case is identical. Only `watch/` differs: `time`, `project`,
  `modified` and `decided_at`, with the same events in the same order.

**C2.**
- The published v0.2.0 app and a Debug build of this branch ran for 60 s each with the fake ai-dev, the same
  project folder and the feature `implemented`. Settings were passed as launch arguments; the owner's
  preferences did not change.
- Both logs hold the same arguments the same number of times, in 11 runs: `version` ×2, `workflow state`
  ×2, `workflow next` ×2, `doctor` ×2, `watch --help` ×1 and `watch` ×2.
- They were compared sorted: the fake processes that run at the same time interleave their log lines.
- States, texts and menu were not compared on screen. They follow from the empty diff of the app and the
  unchanged app tests.

### T020 — success criteria

| Criterion | Result | Evidence |
|---|---|---|
| SC-001 | met | the decoder tests compare the case folders with their tables; 66 cases |
| SC-002 | met | every synthetic violation is unreadable (or outcome unknown for exit 2) |
| SC-003 | met | C1, given the same installed agents and `PATH` |
| SC-004 | met | C1's search and the script's privacy check |
| SC-005 | met | C2, the empty app diff and G1–G8 |
| SC-006 | met | `FakeAIDevReplayTests` |

### T021 — `/code-review` (high)

- **Fixed (important, security)**: the capture script's privacy check for temporary project paths could
  never match on macOS, because it searched for the unresolved path. It now searches for the directory's
  own name. Checked with a simulated leak of each path (both caught) and a clean folder (passes), then with
  a new capture. No temporary path had leaked outside `watch/`.
- **Fixed before the review**: the fake ai-dev accepted an extra empty argument as exact. A test covers it.
- `scripts/ci-gates.sh` ran again after these changes: see the last line of this file.

**Final run, 2026-12-21, on the reviewed tree**: `scripts/ci-gates.sh` exit 0, G1–G8 passed; 177 and 98
package tests, app build and app tests with 0 warnings.

### T022 — pull request and Jira

- PR https://github.com/germanmunozs/ai-dev-companion/pull/16 into `dev`, one commit (`0b74c87`). CI passed.
  The owner merged it on 2026-12-21 (`23803bc`).
- Jira: evidence comments 10069 on ANP-16 and 10070 on ANP-17. Both tickets stay open for their Python
  halves.
- Later, the Python halves moved to their own tickets, ANP-46 and ANP-47.
- The CI run of the merge on `dev` (50896211586) failed in G3, in spec 002's `LiveUpdaterTests/newTarget`.
  The test took the number of updates already collected as the boundary, so an update published before the
  target change but received late counted as published after it. Reproduced with a collector 600 ms late. The
  boundary is now the second `starting` in the stream; the test passes with the same delay and still fails
  with an updater that leaks the old process's updates. `scripts/ci-gates.sh` passes. No app or package
  source changed.

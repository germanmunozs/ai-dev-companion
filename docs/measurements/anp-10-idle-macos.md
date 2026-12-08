# Idle consumption on macOS (ANP-10)

*Español: [anp-10-idle-macos.es.md](anp-10-idle-macos.es.md)*

**Result: the goal is met.** While idle, NEO and its live `ai-dev watch` used **0.027 % CPU** on average
and at most **24.5 MB** of memory, against a goal of CPU < 1 % and memory < 150 MB.

## Goal

From Jira ANP-10 ("Medir consumo en reposo en macOS"): idle CPU below 1 % and memory below 150 MB,
measured on an Apple Silicon Mac. On 2026-12-07 the owner chose to measure on their MacBook Pro M1 Pro
instead of the MacBook Air M2 the ticket first named ("Este MacBook Pro"). The Linux measurement is
ANP-37.

## Setup

| Item | Value |
|---|---|
| Date | 2026-12-08 00:48–01:00 UTC (2026-12-07, 21:48–22:00 local time) |
| Mac | MacBook Pro (MacBookPro18,3), Apple M1 Pro, 16 GB, built-in display with a notch |
| macOS | 27.2.1 (26B131) |
| NEO | Release build of `dev` at `37bed56` (spec 002 merged), signed ad hoc to run locally |
| ai-dev | v0.6.0 (`67e92c3`), at `~/.local/bin/ai-dev`, found by automatic search |
| Observed feature | `implemented` in a sample project built by `scripts/capture-fixtures.sh --keep-project` |
| Update mode | Live: one `ai-dev watch --format json --feature implemented` child process |

NEO was left alone during the run: no clicks on NEO, no menu opened, no change of project or feature.
The owner kept using the Mac for other work; only NEO's own processes are measured.

## Method

[`scripts/measure-idle.sh`](../../scripts/measure-idle.sh) was run with its defaults:

```bash
scripts/measure-idle.sh OUT 600 120 10
```

- It finds the single `NEO` process and its child processes.
- It waits 120 s after NEO starts, then samples every 10 s for 600 s.
- **CPU:** CPU time from `ps` over wall time. 100 % is one full core, the scale Activity Monitor
  uses. The figure compared with the goal is the average over the whole 600 s window. The
  per-interval maximum is shown too. `ps` counts CPU time in 10 ms steps, so over 600 s the
  resolution is about 0.002 %.
- **Memory:** the physical footprint from `footprint`, which is Activity Monitor's "Memory" column,
  with the RSS from `ps` alongside. The goal is checked against the largest total footprint of NEO
  plus its children in any one sample. RSS is also shown as a stricter figure; it includes shared
  system libraries.

## Results

| Process | Average CPU | Max CPU over 10 s | Max footprint | Max RSS |
|---|---|---|---|---|
| NEO | 0.008 % | 0.100 % | 15.0 MB | 60.4 MB |
| `ai-dev watch` | 0.018 % | 0.200 % | 9.5 MB | 12.5 MB |
| **NEO with its child** | **0.027 %** | — | **24.5 MB** | **71.0 MB** |

- **CPU:** about 37 times below the goal. NEO used about 0.05 s of CPU in 10 minutes; 54 of its 59
  10-second intervals used no measurable CPU time.
- **Memory:** about 6 times below the goal by footprint, and still about 2 times below by RSS.
- **`ai-dev watch` is the larger share.** By default it sends a `heartbeat` event every 15 s and checks
  the environment on its own interval (ai-dev's `watch` contract). Its footprint grew from 6.5 MB to 9.5 MB during the run; a longer run would show whether
  it levels off.

The 59 samples per process are in [`anp-10-idle-macos/samples.csv`](anp-10-idle-macos/samples.csv).

## Limits of this measurement

- **Live mode only.** When live updates are off, NEO runs `ai-dev workflow state` every 30 s.
  Each run is a short process that the script does not see if it starts and ends between two
  samples. That mode was not measured. It is the fallback, not the normal idle state.
- **One Mac and one run.** An M1 Pro has more cores than a MacBook Air M2. The CPU figures use
  Activity Monitor's one-core scale, so they would be about the same on another Apple Silicon Mac,
  but this was not checked.
- **Energy use was not measured.** Battery drain (Energy Impact, `powermetrics`) is out of scope; the
  ticket's goal is CPU and memory.
- **Ten minutes.** A longer run (for example a full working day) would confirm that memory stays
  flat.

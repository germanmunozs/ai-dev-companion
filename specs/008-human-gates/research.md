# Research: Approve and Abandon from the Panel (macOS)

**Date**: 2026-12-27. *Measured* means run on the owner's Mac (macOS 27.3) in a throw-away folder. ai-dev facts come from
`specs/006-human-gates/contracts/workflow-gate.md` and its source.

## H1. The dialog is a window of its own, not modal

- **Decision**: a titled, non-activating window with SwiftUI content, driven by `DecisionViewModel`. The panel hides while it is open, as
  with NEO's other dialogs. The window floats, so it is not lost behind the user's app, and opens in the space the user is
  in, also over an app in full screen, without leaving it.
- **When it closes**, the panel returns with the new state, as after NEO's other dialogs. The keyboard goes back to the
  user's app when the panel closes.
- **Why**: the dialog changes while it is open: git's answer arrives, the feature's state may change (FR-009), the command
  runs and its result appears. An `NSAlert` shows fixed content and blocks its caller until it closes.
- **Alternatives**: a page inside the panel closes with any click outside and gives its own meaning to the arrows, Tab and
  Return, which text fields need. A modal alert followed by a second one for the result leaves the running time blank.
- **Consequence**: another NEO dialog can now open on top of it, from the menu. `PanelViewModel` counts open dialogs
  instead of keeping one flag, so the panel does not come back too early.
  When the one on top closes, this one takes the keyboard again. A notification clicked meanwhile opens nothing (spec 007),
  but macOS makes NEO active: the last window to close gives the keyboard back.

## H2. Confirm with the keyboard

- **Fact**: with macOS's default settings, Tab moves only between text fields, not buttons.
- **Decision**: Confirm has the shortcut ⌘Return, written on the button. Return alone does nothing. Escape cancels. The
  initial focus is the reason, or the approver when it is empty; never Confirm.
- **Why**: FR-024 needs a way without the pointer that works for everyone, and FR-007 forbids Return alone. ⌘Return cannot
  be typed by accident while writing a reason.
- NEO has no Edit menu, which gives ⌘C, ⌘V, ⌘X, ⌘A and ⌘Z to text fields. The window answers them itself.

## H3. The command shown is the command run

- **Decision**: a pure value in `NEOCore`, `GateCommand`, holds the absolute path and the argument list, and is built from
  the decision. The dialog shows it and `AIDevClient` runs that same value. Nothing is located or rebuilt after Confirm.
- **Arguments**, in the order of spec 005's fixtures: `workflow approve --format json --approver A [--reason R] -- FEATURE
  TARGET`, and the same with `abandon`. ai-dev's option parser takes the element after `--approver` or `--reason` as its
  value even if it starts with `-`. `--` protects the feature.
- **The path** is the ai-dev in use in the current observation, whose version is already checked. If it is no longer there,
  the command does not start, and NEO says that it was not run.
- **What the user types** is cleaned before it enters the command (one line, no control or direction characters, no spaces
  at the ends), so the clean text is both shown and sent.
- **What comes from the project** (the feature's id and the paths) is never changed. The display quotes it as a POSIX
  shell would, and writes control, format and separator characters as visible codes, for example `\u{202E}`.

## H4. Running it

- **Decision**: the existing `ProcessRunner`: no shell, empty standard input, 10 s limit, output capped.
- **ai-dev does not wait**: its lock is tried once (`LOCK_NB`) and gives `state_conflict`. 10 s are therefore ample.
- A time-out, too much output or a signal is *unknown*, like exit code 2: ai-dev replaces the record in one step, and it
  may have done so before it ended.
- ai-dev's standard error is kept for the result: its warnings say, for example, why a decision was not persisted.
- One decision at a time: `DecisionViewModel` leaves the editing phase before it starts the command.

## H5. The result is followed by a reading that is really newer

- **Decision**: after every run, the ViewModel waits for one complete reading that starts after the command ended, and
  only then shows the current state. `StatusRefresher` can already do it: a request made during a reading causes another
  one. Its waiting method, used by tests today, becomes part of the service.
- Until then the result shows "Reading…" instead of the state NEO knew before. Afterwards that line follows the current
  observation until the result is closed, so a change that arrives a moment later is shown too.

## H6. One celebration

- **Facts**: spec 004 celebrates a recorded approval that arrives through live updates. Without them, nothing tells NEO
  about it. With this feature, the result is a second source.
- **Decision**: `transition_applied` to `approved` is given to the same place. A second approval of the same feature within
  60 s is the same one. `approved` is final, so a real second one needs the file to be changed by hand or by git.
- **Alternative**: ignoring the result and waiting for live updates would not celebrate without them.

## H7. Reading git's `user.email`

- **Decision**: `git config --null --get user.email`, in the project's folder. `--null` marks the end of the value.
- **Which git**: the first executable `git` in `PATH`, `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`, then the
  ones of Apple's Command Line Tools and of `/Applications/Xcode.app`. **Never `/usr/bin/git`**: it is a launcher that
  makes macOS offer to install the developer tools when they are missing (FR-020). An Xcode with another name or place is
  not found, and then the user types the approver.
- **Measured** with both Apple copies, called directly (git 2.54): the global value, the project's own value also from a
  subfolder, and a folder without a repository work. No value gives exit code 1, and a broken configuration 128.
- **Measured**: a project whose configuration defines a pager, a file monitor and an alias called `config` ran none of them.
- **Environment**: NEO's own without the `GIT_…` variables, which could point to another repository.
- Limit of 3 s. Anything but exit code 0 with one non-empty value means "no value". The value is cleaned like typed text,
  and is never logged.
- `git config get`, the new form, needs git 2.46; the old one works in every version.

## H8. Where the approver is kept

- **Decision**: a dictionary from the project's path to the approver, in NEO's preferences (`approver.byProject`). No value
  means git's.
- In the decision dialog, a changed approver is saved when Confirm is pressed. In the menu's own dialog, on Save.
- The menu item is "Approver…", without the value: showing git's would run git each time the menu opens.

## H9. Gates

- **G5** today forbids the strings `"approve"`, `"abandon"` and `"agent"` in NEO. It becomes:
  - `"approve"` and `"abandon"` only in `NEOCore/GateCommand.swift`;
  - `"agent"` nowhere, until spec 009;
  - `git` as a program only in `AIDevClient/GitIdentity.swift`, and `/usr/bin/git` nowhere;
  - the intent that runs a decision is called only from `Views/DecisionView.swift`.
- **G8** adds the new Model types to A4.
- Each new search is proved with a deliberate violation, as `test-architecture-gate.sh` does for G8.

## H10. Tests

- Fixtures of every outcome exist since spec 005, and the fake ai-dev already replays them only for the exact arguments:
  it proves SC-003 end to end. No new capture is needed.
- A fake git, a small script, answers each case of H7.
- Neither tests nor Claude ever run a real approval. The owner does it in M40–M46.

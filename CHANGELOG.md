# Changelog

*Español: [CHANGELOG.es.md](CHANGELOG.es.md)*

All notable changes to NEO are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

NEO now watches every feature of the project, has a bubble and a panel, can notify you, and lets you approve
or abandon a feature.

### Added

- **A bubble** (ANP-22, spec 006). Resting the pointer on NEO shows one line that says which feature needs
  you and why. It takes neither the keyboard nor clicks.
- **A panel with four tabs** (ANP-22, spec 006). A click on NEO, or **Open Panel** in its menu, opens it.
  - **Now** shows what `ai-dev workflow guide` says about the chosen feature: its state, the next activity, the
    agent for it, the missing artifacts and the commands, which you can copy.
  - **Features** lists every feature with its state and next step. Choosing one makes it the chosen feature.
  - **Agents** shows the agents, whether each is available, and who has each role.
  - **Environment** shows every check of `ai-dev doctor` and how to fix the ones that fail.
- **The panel works from the keyboard and with VoiceOver**, in English and Spanish.
- **An optional global shortcut** that opens and closes the panel from any app. None is set at first: choose it
  with **Set Panel Shortcut…** in the menu. It needs no permission.
- **Notifications** (ANP-23, spec 007). NEO can tell you when a feature starts waiting for your review. They are off at
  first: choose **Turn On Notifications** in the menu, and macOS asks for its permission then.
  - Only what starts waiting while NEO is open is notified, once. Several features at once make one notification.
  - A click on it opens the panel with that feature, which becomes the chosen one. It has no buttons: nothing can be
    approved from a notification.
  - It leaves Notification Center when its features stop waiting.
  - **Silence Notifications for 1 Hour** pauses them. What starts waiting meanwhile is not notified later.
- **Approve and abandon from the panel** (ANP-25, spec 008). The *Now* tab has **Approve…** for the chosen feature's next
  step, and **Abandon…**.
  - A dialog shows the project, the states and the exact `ai-dev` command. Nothing runs until you choose **Confirm** or
    press ⌘Return; Return alone does not confirm. Abandoning needs a reason and cannot be undone.
  - If the feature's state changes while the dialog is open, it can no longer be confirmed.
  - The result says *Applied* or *Not applied* only when ai-dev's answer proves it; otherwise, *Result unknown*. The
    feature's state is always read again.
  - Neither is available from notifications, the global shortcut or the menu.
- **The approver** (ANP-26, spec 008). NEO proposes git's `user.email` for the project, and **Approver…** in the menu saves
  another one or goes back to git's. It is a name written in the project, not a verified identity.

### Changed

- NEO's face shows the most urgent state among **all the features** of the project, not only the chosen one.
  *Suggesting* still looks only at the chosen feature. When a feature cannot be read, NEO shows *Unknown* and
  names it, unless another one waits for your review.
- *Celebrating* applies to a recorded approval of any feature of the project.
- A click on NEO opens the panel; before, it did nothing.
- When live updates are not available, NEO reads the whole project with `ai-dev watch --once` every 30 seconds.

### Fixed

- Opened from Finder, NEO could say that installed agents or Spec Kit were missing. ai-dev now also looks for
  them in `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`. Agents installed elsewhere, such as in the
  folders of `nvm`, are still not found.
- After changing the project or the feature, a late answer for the previous one could still be shown (ANP-18,
  spec 002).

## [0.2.0] - 2026-12-20

NEO now shows the most urgent of its states for the feature it watches.

### Added

- **A state engine with a priority map** (ANP-21, spec 004). From the most urgent to the least:
  *Waiting for your review*, *Suggesting*, *Unwell*, *Celebrating*, *Idle*. *Unknown* still wins
  when the state cannot be read.
  - **Suggesting.** In `draft`, `specified`, `planned` or `tasked`, when `ai-dev workflow next` says
    the next step is the user's. The menu shows it, for example "004-login — next step: plan".
  - **Unwell.** When a check of `ai-dev doctor` fails, for example "environment check failing:
    Project Constitution". A failing `claude-integration` or `codex-integration` does not count
    while the other one passes.
  - **Celebrating**, for 10 seconds, after a person records an approval with
    `ai-dev workflow approve`. Finishing a feature is not approving it: a manual edit of the state to
    `approved` does not celebrate.
  - Each new state has its own face, told apart by shape and not by color, and its text in English
    and Spanish.
- NEO reads the next step and the environment from `ai-dev watch` when live updates are on, and from
  `ai-dev workflow next` and `ai-dev doctor` when it checks every 30 seconds.
- Two new *Unknown* reasons: the next step or the environment check could not be read from ai-dev.
- **Measured idle use** (ANP-10, spec 004): 0.012 % CPU and 15 MB for NEO with live updates, plus
  0.025 % CPU and 11 MB for its `ai-dev watch`, on a MacBook Pro M1 Pro.

### Changed

- The app is organized as Model, ViewModels and Views (MVVM, ADR-007, ANP-38, spec 003), with a CI
  gate that enforces the dependency rule. Nothing visible changes.

### Fixed

- A restart of live updates at the wrong moment could leave an `ai-dev watch` process running that
  nobody used, until NEO quit (ANP-18, spec 002).

### Known limitations

- The app is signed ad hoc, not with a Developer ID, and is not notarized (ANP-29). macOS asks you to
  confirm the first launch; see the README.
- NEO watches one feature of one project at a time.
- NEO has no panel, notifications or actions yet, so the agent states (*Worried*, *Working*,
  *Satisfied*) exist in the engine but never show in the app (ANP-24).
- NEO's faces are placeholders until the final design.

## [0.1.0] - 2026-12-08

The first version of NEO for macOS.

### Added

- **NEO next to the notch** (ANP-7, spec 001).
  - It appears in a black wing to the right of the notch.
  - On a display without a notch, it appears as a black pill at the top center.
  - It shows on every Space and over full-screen apps, never steals focus, and has no Dock icon.
  - It moves to the right place when displays change.
- **The real state of a feature** (ANP-9, spec 001).
  - NEO reads it with `ai-dev workflow state --format json`. It never uses a shell and never reads
    ai-dev's files.
  - There are three faces, told apart by shape and not by color: *Waiting for your review*, *Idle* and
    *Unknown*. *Unknown* always comes with the reason.
- **Live updates** (ANP-18, spec 002).
  - NEO follows `ai-dev watch --format json` (`ai-dev.watch/v1`), so a change made in the terminal
    shows up within about 2 seconds.
  - If the watch process stops, NEO restarts it with exponential backoff.
  - Without live updates, NEO checks every 30 seconds.
- **Finding ai-dev** (ANP-15, specs 001 and 002).
  - Automatic search in the `PATH`, `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`.
  - A path set by hand.
  - A check that ai-dev is v0.4.0 or later and supports `watch`.
  - An **Install or Update ai-dev…** item, when ai-dev is missing, too old or unusable.
- **A menu**, opened with a right-click or Control-click.
  - It shows the status, the project, the ai-dev in use and the update mode.
  - It lets you choose the project and the feature, set the ai-dev path, refresh, and quit.
- **Accessibility and languages.** NEO is a VoiceOver button whose value is the full status; pressing it
  opens the menu. All texts are in English and Spanish, and ai-dev's messages are shown
  verbatim.
- **Measured idle use** (ANP-10): 0.027 % CPU and 24.5 MB of memory on a MacBook Pro M1 Pro.

### Known limitations

- The app is signed ad hoc, not with a Developer ID, and is not notarized (ANP-29). macOS asks you to
  confirm the first launch; see the README.
- NEO watches one feature of one project at a time.
- NEO has no panel, notifications or actions yet.
- NEO's face is a placeholder until the final design.

[0.2.0]: https://github.com/germanmunozs/ai-dev-companion/releases/tag/v0.2.0
[0.1.0]: https://github.com/germanmunozs/ai-dev-companion/releases/tag/v0.1.0

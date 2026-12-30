# NEO — ai-dev Companion

*Español: [README.es.md](README.es.md)*

NEO is a small robot that lives next to the notch of your Mac and shows, at a glance, the state of a
feature in a project driven by the [ai-dev](https://github.com/germanmunozs/ai-dev) CLI. On a display
without a notch it appears as a black pill at the top center of the screen.

NEO is a **client** of ai-dev: every piece of information comes from `ai-dev … --format json`. NEO never
reads or writes ai-dev's files, and v0.2.0 never changes a feature's state. The next version can, through ai-dev, and only
when you confirm it.

## What v0.2.0 does

- **Watches one feature of one project.** You choose both from NEO's menu.
- **Shows the most urgent of its faces,** told apart by shape and not by color:
  - *Waiting for your review*, when the feature is `implemented`;
  - *Suggesting*, when `ai-dev workflow next` says the next step is yours, in `draft`, `specified`,
    `planned` or `tasked`. The menu names the step;
  - *Unwell*, when a check of `ai-dev doctor` fails. The menu names the check;
  - *Celebrating*, for 10 seconds, after a person records an approval with `ai-dev workflow approve`;
  - *Idle*, when nothing needs you;
  - *Unknown*, when the state cannot be read. The menu says why.
- **Updates live.** It follows `ai-dev watch` (ai-dev v0.4.0 or later), so a change made in the
  terminal shows up within about 2 seconds. When live updates are not available, it checks every
  30 seconds.
- **Finds ai-dev by itself.** It searches your `PATH`, `~/.local/bin`, `/opt/homebrew/bin` and
  `/usr/local/bin`, and also accepts a path set by hand.
- **Stays quiet.** It has no Dock icon and never steals focus. Measured idle use with live updates is
  0.037 % CPU and 26 MB of memory, counting its `ai-dev watch`
  ([measurement](specs/004-state-engine/evidence.md#t041--idle-measurement-2026-12-19)).
- **English and Spanish,** following the system language.

## In the next version

This is in the source code but not in the v0.2.0 download:

- **NEO watches every feature of the project.** Its face shows the most urgent one, for example a feature that
  waits for your review while you work on another.
- **A bubble.** Rest the pointer on NEO to read which feature needs you and why.
- **A panel.** Click NEO to open it. It has four tabs: *Now* (what ai-dev recommends for the chosen feature, with
  its commands ready to copy), *Features*, *Agents* and *Environment*.
- **Approve or abandon from the panel.** The *Now* tab has **Approve…** for the chosen feature's next step, and
  **Abandon…**, which cannot be undone. Each opens a dialog with the exact `ai-dev` command, and nothing runs until you
  choose **Confirm** (⌘Return). NEO then shows what ai-dev answered; if the answer is not clear, it says that the result is
  unknown.
- **The approver is yours to set.** NEO proposes git's `user.email` for the project. You can type another in the dialog, or
  with **Approver…** in NEO's menu. ai-dev writes it, and your reason, in the project. It does not verify who you are.
- **An optional global shortcut** to open the panel. Set it with **Set Panel Shortcut…** in NEO's menu. There is
  none at first, and it needs no permission.
- **Notifications.** NEO can tell you when a feature starts waiting for your review. They are off until you choose **Turn On
  Notifications** in its menu, which can also silence them for one hour. A click on one opens the panel with that
  feature. They have no buttons, so nothing is approved from a notification.

The panel works without the pointer, and with VoiceOver:

| Key | What it does |
|---|---|
| ← → or ⌘1 to ⌘4 | Changes the tab. |
| ↑ ↓, Tab, Home, End | Moves through the rows. ↑ and ↓ also scroll a long one. |
| Return or Space | Does what the row's button does, such as choosing a feature. |
| ⌘C | Copies the selected text, or the row's command. |
| Escape | Closes the panel and returns to the app you were using. |

## Requirements

- macOS 14 Sonoma or later, on Apple Silicon or Intel.
- [ai-dev](https://github.com/germanmunozs/ai-dev#installation-and-requirements) v0.4.0 or later,
  for live updates.

## Install

1. Download `NEO-0.2.0-macos.dmg` or `NEO-0.2.0-macos.zip` from the
   [Releases page](https://github.com/germanmunozs/ai-dev-companion/releases). `SHA256SUMS` lists their
   checksums. To check one:

   ```bash
   shasum -a 256 -c SHA256SUMS --ignore-missing
   ```

2. **.dmg:** open it and drag **NEO** onto **Applications**. **.zip:** double-click it and move
   **NEO.app** to `/Applications`.

### First launch

NEO v0.2.0 is not signed with an Apple Developer ID or notarized yet (ANP-29). The first time you open
it, macOS says it cannot verify the developer. To open it anyway:

1. Open NEO once and close the warning macOS shows.
2. Open **System Settings → Privacy & Security**. Under *Security*, next to the message about NEO,
   click **Open Anyway**, then confirm with your password or Touch ID.
3. Open NEO again and choose **Open**.

On macOS 14 you can also Control-click **NEO.app** in Finder, choose **Open**, and confirm.

macOS remembers your choice; later launches open NEO directly.

## Use

Right-click NEO, or Control-click it, to open its menu:

| Item | What it does |
|---|---|
| **Refresh Now** | Reads the feature's state again. |
| **Choose Project…** | Picks the project folder. |
| **Feature…** | Sets the feature id to watch, for example `004-login`. |
| **Set ai-dev Path…** / **Use Automatic Search** | Chooses an ai-dev by hand, or goes back to the automatic search. |
| **Install or Update ai-dev…** | Opens ai-dev's installation page. It appears only when ai-dev is missing, too old or unusable. |
| **Quit NEO** | Quits NEO and stops its `ai-dev watch`. |

The menu also shows the ai-dev in use and whether live updates are on.

With VoiceOver, NEO is a button labeled "NEO" whose value is the full status. Pressing it opens the
menu.

## Privacy

NEO sends nothing over the network. The only exception is **Install or Update ai-dev…**, which opens a
fixed page in your browser when you choose it. NEO keeps its settings in its own preferences: the
project, the feature and the ai-dev path. It asks for no permissions. The next version also keeps the approver you save
for each project, and asks for one permission, macOS's notifications, only when you turn them on.

## Build from source

You need Xcode with the macOS SDK.

```bash
xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' build
```

```bash
scripts/ci-gates.sh
```

`scripts/package-macos.sh OUT` builds the release `.zip` and `.dmg`. The development workflow is
described in [CLAUDE.md](CLAUDE.md), and the specifications are in [`specs/`](specs/).

## Changes

See [CHANGELOG.md](CHANGELOG.md).

# Quickstart: validating live updates and the manual ai-dev path (feature 002)

Builds on spec 001's [quickstart.md](../001-notch-prototype/quickstart.md): same prerequisites, same build,
same sample project (`scripts/capture-fixtures.sh --keep-project DIR ~/.local/bin/ai-dev`).

## 1. Automated gates

```bash
scripts/ci-gates.sh
```

G1–G7 as in spec 001, with the new package and app tests. Expected: "All gates passed".

## 2. Refresh the real fixtures

```bash
scripts/capture-fixtures.sh ~/.local/bin/ai-dev
git status fixtures/
```

Expected: new `fixtures/ai-dev/v0.5.2/watch/<case>/` directories; spec 001's cases unchanged except for
timestamps, if any.

## 3. Manual checks (record results in `evidence.md`)

| Id | Covers | Steps | Expected |
|---|---|---|---|
| M10 | US1, SC-001 | Sample project; point NEO at `tasked`; in Terminal run `ai-dev workflow approve` to `implemented`, then to `approved`; repeat until 10 changes in all (rebuild the project when needed) | NEO's face changes within 2 s every time (log category `live` timestamps vs the command's end); the menu says "Live updates: on" |
| M11 | US1 scenario 4, SC-002 | While observing `implemented`, change other features, edit `spec.md` of the observed one, change `.ai-dev` setup with `ai-dev setup` — 20 changes | Face and status text never change |
| M12 | US2, SC-003 | `kill` the `ai-dev watch` child (Activity Monitor or `pkill -f "ai-dev watch"`); then move the sample project away and back; then change the feature id to `..` | After the kill, the menu shows "reconnecting" and live updates return within a few seconds; project moved → *Unknown* "project folder not found" and "stopped for this feature"; `..` → spec 001's reason, "stopped for this feature" |
| M13 | US3, SC-004 | Copy `~/.local/bin/ai-dev` to a folder outside every searched directory; "Set ai-dev Path…" to it; restart NEO; delete the copy; "Use Automatic Search" | The menu shows the copy's path "set by hand" and the state is read; after restart, same; after deleting it, *Unknown* naming the path and "Install or Update ai-dev…" appears; automatic search brings back `~/.local/bin/ai-dev` |
| M14 | US4 | Move `~/.local/bin/ai-dev` away; open the menu; choose "Install or Update ai-dev…" | The default browser opens ai-dev's installation page; NEO itself made no request (Little Snitch or `nettop -p NEO` if available, otherwise by code review: no network API) |
| M15 | SC-005, SC-007 | 10 cycles: start NEO with live updates on, quit from the menu; after each, `pgrep -fl "ai-dev watch"`. Then leave NEO idle 5 minutes and check NEO's log | 0 watch processes after each quit; during the 5 idle minutes only the one live process ran, no `workflow state` polls |
| M16 | SC-006 | Copy the sample project before M10–M12; compare after | Only changes made by your own `ai-dev` commands differ |
| M17 | FR-017, Spanish | Repeat the menu checks of M10–M14 with NEO in Spanish | Every new item and mode line reads naturally to the owner; ai-dev's texts verbatim |

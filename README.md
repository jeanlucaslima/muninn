![Muninn](docs/assets/banner.png)

# Muninn

A macOS menu bar app that records your clipboard history and makes it searchable, recallable, and reusable. Local-first and keyboard-driven.

Named after Muninn, Odin's raven that brings back everything it has seen.

---

## Installation

Muninn v2 is pre-release, and you build it from source (macOS 27, Swift 6.4):

```bash
scripts/build-app.sh          # release build → ~/Applications/Muninn.app (ad-hoc signed)
open ~/Applications/Muninn.app
```

To update, quit Muninn (right-click the menu bar icon → Quit Completely) and run `scripts/build-app.sh` again.

v2 keeps history in `~/Library/Application Support/Muninn/`. It doesn't read v1 history: if a v1 `muninn.db` is there, the helper refuses to start until you delete it (D41).

Not in this version, and planned: encryption at rest, approval for CLI access, and lock handling (see `docs/decisions.md`, D40). Until then, any process running as your user can read the history.

---

## First run

When you first launch Muninn:

- It appears as an icon in your menu bar
- The background helper starts automatically and begins recording clipboard history
- You are prompted to optionally:
  - Install the `muninn` CLI (via symlink to your PATH)
  - Enable launch at login

No manual setup required. Everything runs from the app.

---

## Usage

### Menu bar

The menu bar panel is the primary interface.

- `Cmd + Option + V` to open
- Type to search
- Arrow keys to navigate; older entries load as you reach the end
- `Enter` or a click to copy the selected entry, then paste it where you want
- `Cmd + P` to pin or unpin, `Cmd + Option + P` to show only pinned entries
- `Cmd + Delete` to delete the selected entry
- `Cmd + Shift + P` to pause or resume recording; a pause lasts until you resume, even across restarts
- `Escape` or `Cmd + Q` to close

Click the menu bar icon to toggle the panel. Right-click it for Launch at Login and Quit Completely, which also stops recording. No shortcut does, and neither does the Dock's Quit: they end only the Ledger window's app.

---

### CLI

The CLI is bundled inside the app. An optional symlink makes the `muninn` command available in your terminal.

```bash
muninn list
muninn search "stripe webhook"
muninn get <id>
muninn copy <id>
```

All commands support `--json` for structured output.

---

## Architecture

```text
Clipboard → Helper → SQLite
                ↓
     ┌──────────┴──────────┐
     │                     │
  Menu Bar              CLI
```

- **Menu bar app** — UI client, the primary interface
- **Helper** — background memory engine (clipboard monitoring, storage, search)
- **CLI** — optional client for scripting and agents

All components communicate through local IPC. No network required.

---

## Data and privacy

- All data is stored locally in Application Support
- No cloud sync
- No external data sharing
- No analytics or telemetry

---

## Commercial use

Muninn is licensed under Apache 2.0 and can be used commercially.

If you build on top of Muninn, avoid simply rebranding and reselling it.
Contributions and meaningful extensions are encouraged.

---

## License

See [LICENSE](LICENSE)

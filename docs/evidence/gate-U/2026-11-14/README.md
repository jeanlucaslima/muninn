# Gate U evidence: 2026-11-14

- **Commit:** `35cb2ec` (`v2/design`)
- **Machine:** macOS 27.2 (26B123), arm64
- **Build:** `scripts/build-app.sh /tmp/<build>/apps`, which runs `swift build -c release` and makes an ad-hoc signed `Muninn.app` (`build-app.log`)
- **Run:** `scripts/e2e-gate-u.sh /tmp/<build>/apps/Muninn.app` (`e2e.log`). **Result: 22 checks passed, 0 failed.** The same script also passed twice more in a row on the same build inputs, which were not recorded.

## What was run

Everything ran as the unmodified release binaries from the bundle, against the **real system pasteboard**. Data went to a **temporary home** (`CFFIXED_USER_HOME=/tmp/muninn-e2e.*`). That's a macOS mechanism, not a Muninn switch, so `~/Library/Application Support/Muninn/` was never touched (AGENTS.md rule 1).

| Gate U criterion (§7) | Checked by |
|---|---|
| The app starts the helper with `Process()` | menu bar app launched; helper answers within 10 s |
| Fresh history in the data directory | `muninn.db` created in the temporary home; `list` total 0 |
| Capture of text, rich text, images, file references | `pbcopy`, `pbcopy -Prefer rtf`, a PNG and a file set with `osascript`; each found by `search --type` |
| CLI `list`, `search`, `get`, `history`, `copy`, `paste`, `delete`, `pin`, `unpin`, `pause`, `resume`, `status`, `doctor` | each run against the helper; `paste` byte-identical for text and PNG; `copy` puts the text on the clipboard and records one self-copy, not a new item; nothing captured while paused; deleted item gone; `doctor` all ✓ or "not checked yet" |
| A crashed helper is restarted with history intact | `kill -9` of `muninnd`; a new helper answers within 10 s with the same item count, the same PNG bytes, and capture working |
| Quitting the app stops the helper | SIGTERM to the app; the helper exits within 5 s |

## Found and fixed during these runs

- `doctor` reported an FTS5 checksum mismatch from long-lived reader connections (a false positive; `f4e2b68`).
- The helper outlived an app that quit by signal or crash (`d3959d4`).
- The app restarted a crashed helper only once (`cacc214`).

## Not covered here (maintainer checks)

These are UI and system-registration behaviors that a script can't drive without Accessibility permission:
- ⌘⌥V opens the panel
- type-ahead search, and click or Return to copy
- ⌘P, ⌘⌫, ⇧⌘P and ⌘Q in the panel
- first-run setup
- launch at login (`SMAppService.mainApp` with an ad-hoc signed bundle)
- the CLI installer symlink

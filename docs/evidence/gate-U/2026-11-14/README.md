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

## UI run (later the same day, at `8fc83c7`)

The maintainer agreed to step away from the machine. Claude then drove the installed `~/Applications/Muninn.app` (release build, ad-hoc signed) with real HID-level keyboard and mouse events (`CGEvent` posted to the HID tap), on a temporary home (`CFFIXED_USER_HOME`). Claude checked results with the CLI, the accessibility tree and screenshots, and deleted the screenshots afterwards.

| Behavior | Result |
|---|---|
| First-run setup: tick both options, press Done | ✓ `/opt/homebrew/bin/muninn` → `~/Applications/Muninn.app/Contents/MacOS/muninn`; `sfltool dumpbtm` lists Muninn as `[enabled, allowed]` at `~/Applications/Muninn.app` |
| Clicking the menu bar icon toggles the panel | ✓ open, close, open (window count 1, 0, 1) |
| ⌘⌥V opens the panel | ✓ 4 out of 4 tries after the panel had been used, and on a cold start (first action after launch). The very first try in the session didn't open it, for a reason not identified; listed as a limitation. |
| Type-ahead search | ✓ typing "raven be" narrowed 3 items to "raven beta snippet" |
| Return copies the selected item and closes the panel | ✓ `pbpaste` = "raven beta snippet"; window count 0 |
| ⌘P pin and unpin | ✓ confirmed with `muninn search --pinned` |
| ⌘⌫ delete | ✓ the selected item is gone from `muninn list` |
| ⇧⌘P pause and resume | ✓ `status` shows paused and then active; nothing captured while paused |
| Escape closes the panel | ✓ |
| ⌘Q in the panel quits the app and stops the helper | ✓ no old helper left after relaunch |
| Right-click menu: Launch at Login off | ✓ after `cebf177` + `8fc83c7`, the tick (from `SMAppService.mainApp.status`) cleared |
| Right-click menu: Quit Muninn | ✓ app and helper both gone |

Bugs found in this run: there was no way to turn off launch at login (`cebf177`); setup closed even when an option failed (`cebf177`); the right-click menu opened only some of the time (`8fc83c7`).

Not tested: an actual logout/login with launch at login on. The registration was confirmed, and then removed again at the maintainer's request.

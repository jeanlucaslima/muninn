# Gate U evidence: 2026-12-24 (daily-use fixes)

- **Commit:** `15c84aa` (`main`)
- **Machine:** macOS 27.2.1 (26B131), arm64
- **Build:** `scripts/build-app.sh` into a temporary directory (`build-app.log`)
- **Run:** `scripts/e2e-gate-u.sh` on that build, twice (`e2e-2.log`, `e2e-3.log`). **Result: 26 checks passed, 0 failed, both times.** Same method as 2026-11-14: release binaries, the real system pasteboard, a temporary home.

## New checks

| Behavior | Checked by |
|---|---|
| Pause survives a helper restart | `pause`, `kill -9` the helper; the new one is still paused and captures nothing |
| An interrupted command doesn't take the helper down | 20 clients send `diagnostics` and disconnect at once; the same helper process still answers |

## Found and fixed

- **A client that disconnected before its reply killed the helper** with SIGPIPE. The first fix (`6e0e5a6`, `SO_NOSIGPIPE`) wasn't enough: the first run, at `b232995`, failed the new check (`e2e-1-failed.log`). The option can't be set once the client is gone. `15c84aa` ignores SIGPIPE in the helper. Both cases have unit tests that died with signal 13 before their fix.
- **A paused helper resumed recording after any restart** (`09c2402`).

## Panel run (later the same day, at `12a345a`)

The terminal had no Accessibility permission, so nothing could type or click system-wide. Instead `scripts/e2e-panel.sh` drives the production panel window with key and mouse events sent inside a test process, against a real helper (debug builds) on a temporary home with 130 synthetic items. **Passed twice** (`panel-1.log`, `panel-2.log`). The installed release build then passed the 26 end-to-end checks again (`e2e-4-installed.log`).

Covered: opening inside the display with focus in the search field; arrow keys past 50 items; type-ahead search; ⌘A, ⌘X and ⌘V; pin, ⌥⌘P and the pin button; Return and a row click copy and close; ⌘⌫; ⇧⌘P; Esc; quick close and reopen.

- **Found and fixed:** an empty 32-point strip above the search field (the hidden title bar).
- **Confirmed:** without the check added in `97fb756`, the panel closed itself in 20 of 20 quick close-and-reopen tries; with it, in none.

## Not covered

- ⌘⌥V itself and a click on the menu bar icon (last checked 2026-11-14), and a second display.
- **Denied clipboard access** (`b232995`) was tested with a simulated answer from macOS, not a real "Always Deny".
- **Launch at login** after a real logout and login.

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

## Not covered

- **The panel changes** (`02dad4d`, `97fb756`) have unit tests and gallery renders, but weren't driven with a real keyboard and mouse, or on two displays.
- **Denied clipboard access** (`b232995`) was tested with a simulated answer from macOS, not a real "Always Deny".
- **Launch at login** after a real logout and login.

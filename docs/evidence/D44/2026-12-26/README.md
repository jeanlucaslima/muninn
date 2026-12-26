# D44: the Ledger reads through the helper

Run on 2026-12-26 at `da6d7ac`, macOS 27.2.1 (26B131), on temporary homes. Raw output is in the logs.

| Log | Command | Result |
|---|---|---|
| `e2e-ledger.log` | `scripts/e2e-ledger.sh` (debug helper) | passed |
| `e2e-gate-u.log` | `scripts/e2e-gate-u.sh <Muninn.app>` (release build) | 28 checks, 0 failures |

**What they show**
- A text and a file copied on the real clipboard reach the Ledger's model through a real `muninnd`, without a reload. The timeline holds a 200-character preview and the reader the whole text.
- The Ledger waits while there's no helper, fills in when one starts, keeps its page when the helper stops, and recovers when it's back.
- In the release app, only `muninnd` links SQLite, and the app had no database file open when checked with `lsof`, about 3 s after launch.

**What they don't show**
- Anything on screen: no one looked at the window, the Dock or the menus. The checklist is in `docs/handoff.md`.
- A login launch. `LaunchReasonTests` covers only constructed events.

An earlier gate U run had 4 failures. The app was passed as `/private/tmp/…`, but `pgrep` lists the process under `/tmp/…`, so the script couldn't find the helper. The logged run used the `/tmp` path; nothing else changed.

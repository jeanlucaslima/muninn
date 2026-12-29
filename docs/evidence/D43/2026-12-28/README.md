# D43: the Ledger quits like any Mac app

Run on 2026-12-28, macOS 27.2.1 (26B131), on a temporary home: `scripts/e2e-quit.sh <Muninn.app>` with a release build of the commit that adds this file. Raw output is in `e2e-quit.log`: 0 failures.

**What it shows**
- The Ledger runs in its own process, as a Dock app shown as "Muninn"; the keeper is in the menu bar only.
- After a real quit request the Ledger's process ends, and macOS counts it as gone within 0.1 s. The keeper and the same helper go on. The same holds when the Ledger is killed with `kill -9`.
- Opening Muninn again brings the Ledger back, and twice keeps one.
- The Ledger's "Quit Completely" request stops the keeper, the helper and the Ledger. The same request for another copy of Muninn is ignored.

**What it doesn't show**
- Anything on screen: the icon leaving an open ⌘Tab switcher, the menus, or quitting with the Settings sheet open. The checklist is in `docs/handoff.md`.
- `scripts/e2e-gate-u.sh` and `scripts/e2e-ledger.sh` were updated for the split but not run: they write to the real clipboard, and the maintainer's Muninn was recording it.

# D45: a quit request doesn't stop the keeper (issue #16)

Run on 2026-12-28, macOS 27.2.1 (26B131), on temporary homes, with `scripts/e2e-quit.sh <Muninn.app>`. Raw output is in the logs.

| Log | Build | Result |
|---|---|---|
| `e2e-quit-before-fix.log` | a copy of the installed app (`0652b41` according to `docs/handoff.md`) | the first quit request stops the app and the helper: issue #16 reproduced |
| `e2e-quit-fixed.log` | a release build of the commit that adds this file | 0 failures |

**What they show**
- A quit request sent with `NSRunningApplication.terminate()` leaves the app and the same helper running, and the Ledger window closes. With no window open, nothing changes.
- The menus' "Quit Completely" item, sent through the responder chain with the real app delegate, ends the process, while `terminate` alone is refused. This step runs in a test process built from the current source, so in the before-fix log it says nothing about the old build.

**What they don't show**
- Nobody pressed ⌘Tab+Q, chose the Dock's Quit or clicked "Quit Completely" on screen (plan step AW-3).
- A real logout, restart or shutdown (AW-4). `QuitPolicyTests` covers only constructed events, with the reasons Apple's `AERegistry.h` lists.

# Handoff: where v2 stands and how to continue

Last updated: 2026-12-28. Everything is on `main`, including the Ledger rework (`ledger-through-helper` was merged into it and deleted, as `v2/design` was before). There are no releases yet.

Read this first when you resume. It records state and next steps, not design: the design is `docs/designs/muninn-v2.md`, and the decisions are in `docs/decisions.md`.

## Where we are

**Gate U (Usable, D40) is built and verified, except two things only the maintainer can do** (see *Open*). Gates A–D come after it and haven't started; every proof in `docs/proofs.md` is still *Proposed*.

What exists and works, with evidence in `docs/evidence/gate-U/` (2026-11-14, and 2026-12-24 for the daily-use fixes):
- **Release build:** `scripts/build-app.sh` produces `Muninn.app` (ad-hoc signed, no Xcode project).
- **Process model:** the menu bar app starts `muninnd` with `Process()`. It restarts the helper with backoff after any unexpected exit, and the helper exits when the app goes away.
- **Pause** is remembered in the data directory (a `paused` file), so a helper restart or a new login stays paused.
- **Capture:** text, rich text, HTML, PDF, images and file references go into the v2 store (plain SQLite, FTS5 trigram search).
- **Panel:**
  - ⌘⌥V or a click on the menu bar icon opens it; search is type-ahead; Return or a click copies.
  - Shortcuts: ⌘P pin/unpin, ⌥⌘P show only pinned, ⌘⌫ delete, ⇧⌘P pause/resume, Esc or ⌘Q close. No shortcut quits (D45). ⌘A/C/X/V edit the search text.
  - Older items load as you reach the end of the list.
  - Right-clicking the icon gives Launch at Login and Quit Completely.
- **CLI:** `list`, `search` (with filters), `get`, `history`, `copy`, `paste`, `pin`, `unpin`, `delete`, `pause`, `resume`, `status [--limits]`, `doctor` and `debug send`, plus `--json` with schemas in `docs/cli-schemas/`.
- **First-run setup:** installs the CLI symlink and registers launch at login (`SMAppService.mainApp`).
- **Old data:** the v1 and dev databases were deleted on 2026-11-14, and v1 history isn't migrated (D41).

## Open

1. **Launch at login after a real logout and login.** Registration was confirmed (`sfltool dumpbtm` showed it enabled) and then removed. It still needs one real logout and login. It must also start without opening the Ledger window.
2. **Daily use.** A build of `5f334e1` (2026-12-29, with the one-colour menu bar raven, `docs/brand.md`) is installed in `~/Applications` and running; the maintainer confirmed on screen that the new icon looks good and that it dims on the display that isn't in use. The build before it was `fabdfb2` (2026-12-28, with the Ledger as an app of its own; D43, evidence `docs/evidence/D43/2026-12-28/`). With the one before that (`4872f18`, the fix for issue #16; evidence `docs/evidence/D45/2026-12-28/`), the maintainer confirmed on screen that ⌘Tab+Q closes the window and recording goes on, but the icon stayed in the switcher, which is why the Ledger was split off. With `fabdfb2` installed, the maintainer reported that quitting works ("I was able to quit perfect"); the Ledger's process was gone, and the app and helper kept running with the same process ids. There is history from a run on 2026-11-21 (60 items); on a temporary copy, the 2026-12-24 build opened it and passed the database and index checks. Use it instead of v1, and note what hurts. That list should drive what comes next, together with the gates.
3. **The first ⌘⌥V of a session once didn't open the panel.** Every later try worked, including as the first action after a fresh launch, and the cause isn't known. If it happens in daily use, right-click the icon: the menu says so when the shortcut couldn't be registered. A race that could close the panel right after it reopened is fixed (`97fb756`); whether that was the cause isn't known.
4. **Image thumbnails (needs a decision).** Images and PDFs show only their kind, size, app and time. The design allows decoding only in the sandboxed worker (gate D, D17). Decoding in the app before then would be quicker to build, but changes that rule.
5. **Placement on a second display** has only unit tests.
6. **A helper can be orphaned** if the app dies within moments of starting it: the helper notices a missing parent only if it had one when it checked. Seen only when a test process quit at once.

## Known limitations (accepted for gate U, on the roadmap in D40)

- Plaintext database, so no SQLCipher or Keychain (gate A/B: PROOF-003, PROOF-004).
- Unauthenticated owner-only Unix socket, so no XPC (D21, PROOF-002). Any process running as the user can read history.
- No sessions, scopes or audit log (D36, PROOF-006), and no screen-lock handling (§4.4).
- No worker, OCR or processors (gate D).
- Not a signed or notarized app; no `SMAppService.agent` (gate C).
- The menu bar keeper shows recording, paused and attention (helper failed or not answering), and "no clipboard access" when macOS reports *Always Deny*. There's no pasteboard-privacy onboarding yet (§4.16, PROOF-001). Its art is drawn in code until the hand-drawn marks exist (docs/brand.md).

## The Keeper's Ledger (under development)

Muninn is moving from a menu bar utility to a window application, and isn't there
yet (D42, D43). The design is `docs/designs/keepers-ledger.md`; notes and findings
are in `apps/muninn-ledger/NOTES.md`.

- **Open it:** launch Muninn, right-click the menu bar icon → "Open the Ledger…",
  or press **⌘⌥L**. Launch at Login starts in the menu bar only.
- **It reads through the helper** (D44; evidence `docs/evidence/D44/2026-12-26/`).
- **Without the app:** `swift run muninn-ledger` shows synthetic data, and
  `scripts/ledger.sh` a read-only copy of the real history.

**Not verified yet, needs someone at the screen:**

- [ ] A manual launch opens the Ledger, with a Dock icon and Muninn in ⌘Tab.
- [ ] ⌘Tab+Q takes the icon out of the open switcher at once; the raven stays and
      recording goes on. The same for ⌘Q, ⌘W, the red button and the Dock's Quit, and
      with the Settings sheet open.
- [ ] Opening Muninn again, ⌘⌥L and the icon's menu each bring the Ledger to the front.
- [ ] "Quit Completely" stops Muninn from the raven's menu and from the app menu. It
      shows no shortcut.
- [ ] The episode gap set before the split is still set.
- [ ] With the window scrolled down, a new copy doesn't move the text. At the top,
      the new copy shows within about 2 s.
- [ ] Scrolling to the end loads older entries smoothly (needs more than 200 copies).
- [ ] Settings, Reload, Copy and Select All work from the menu bar's menus.
- [ ] After a real logout and login with Launch at Login on: the raven is there, and
      no window or Dock icon. Muninn didn't hold up the logout (D45).

Next for the Ledger: the Goldfish review (D42), the ⌘↩ bridge from the panel, and
tuning the episode gap on real history (10 min sits on the edge of a common pause).

## Suggested next steps

1. **Finish gate U:**
   - Install it (below), tick both setup options, log out and back in.
   - Use it daily for a while and keep a list of problems.
2. **Then start gate A:** PROOF-004 (SQLCipher + FTS5 trigram from the official package) first, because it decides whether the current store carries over behind the `Database` wrapper. Then PROOF-003 (Keychain), PROOF-002 (XPC caller identity) and PROOF-001 (pasteboard layout). Each proof needs a spike in `spikes/` and raw evidence in `docs/evidence/PROOF-NNN/<date>/`.
3. **Small items any time:** the remaining "◐ partly" and "☐ open" bullets in `docs/reviews/2026-11-11-drift-report.md`.

## Commands

```bash
scripts/check.sh                          # build + test with import rules; must pass before every commit
scripts/build-app.sh                      # release Muninn.app → ~/Applications (refuses if running)
scripts/build-app.sh /tmp/x/apps          # build somewhere else
scripts/e2e-panel.sh                      # drive the real panel window on a temporary home (shows it for a few seconds)
scripts/e2e-ledger.sh                     # a real copy through a real helper to the Ledger, on a temporary home (no window)
scripts/e2e-quit.sh /tmp/x/apps/Muninn.app     # quitting ends only the Ledger, on a temporary home (shows it a few times)
scripts/e2e-gate-u.sh /tmp/x/apps/Muninn.app   # end-to-end run on a temporary home (30 checks; pass a /tmp path, not /private/tmp)
open ~/Applications/Muninn.app            # start using it
```

To update after code changes: quit Muninn (right-click the menu bar icon → Quit Completely; in builds before 2026-12-28, Quit Muninn), then run `scripts/build-app.sh` again.

## Things learned the hard way

- **Testing a release build without touching real data:** set `CFFIXED_USER_HOME=<temp dir>`. The unmodified binaries then use `<temp>/Library/Application Support/Muninn/`. Keep the temp dir short (under `/tmp`), because a Unix socket path must fit in 104 bytes. `HOME=` does **not** work.
- **Driving the UI** needs the maintainer away from the keyboard. Posted events go to their session, and keys sent while the panel is closed land in the front app (⌘P once opened Chrome's print dialog). Check the panel's window count through System Events before every key.
  - The status item isn't in the accessibility tree on macOS 27, so click it at its screen position.
  - The panel's search field is in the tree; its rows aren't, so use screenshots for those, and delete the screenshots afterwards.
- **`sfltool dumpbtm`** can trigger an administrator password prompt. Never answer it. Prefer the app's own menu, whose Launch at Login tick reflects `SMAppService.mainApp.status`.
- **`PRAGMA quick_check` on a long-lived connection** falsely reports an FTS5 checksum mismatch after writes; an FTS read first fixes it (`f4e2b68`). Searches were never affected.
- **The store refuses a v1 database** (`clipboard_entries` table) and says to delete it.

## Rules that still apply

Follow `AGENTS.md`, in particular:
- Never run a helper against `~/Library/Application Support/Muninn/`.
- Evidence comes only from execution.
- Decision and design changes go in the same commit.
- Make small commits that each build and test.
- Don't push unless asked.

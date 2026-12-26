# muninn-ledger — vertical slice notes

A runnable prototype of the Keeper's Ledger (`docs/designs/keepers-ledger.md`):
a window that renders clipboard history as a **day-grouped, episode-ruled
timeline with a reader pane**. Built to *feel* whether the chronological spine
reads right, and structured so the good parts graduate without a rewrite.

Debug-only, synthetic data, never bundled (not built by `scripts/build-app.sh`).

## Run it

```bash
swift run muninn-ledger                   # window on synthetic data (10-min gap)
swift run muninn-ledger --gap 12          # start with a different episode gap
swift run muninn-ledger --export out.png  # render the window to PNG and quit
```

### See it on your real history (safely)

```bash
scripts/ledger.sh            # a read-only COPY of the real store
scripts/ledger.sh dev        # a copy of the dev store
scripts/ledger.sh synthetic  # the built-in synthetic data
```

The script snapshots the store with `sqlite3 -readonly ".backup"` (consistent
even while the helper writes), opens the source read-only, and launches the
Ledger on the copy — the prototype never opens a live store (AGENTS.md rule 1).
Validated against the real store on 2026-12-26: 170 capture events read and
rendered through `StoreLedgerSource` with no change to the episode math.

### From Muninn itself

**Right-click the menu bar icon → "Open the Ledger…"**, or press **⌘⌥L**. The
window opens **in-process**, inside Muninn, and reads the app's own store
**read-only** (`AppLedgerSource`, `LedgerWindowController`) — so the installed
release app shows your real history, and a dev build shows the dev store (or
synthetic when empty).

While the Ledger is open Muninn is a **regular Dock app** (D43, Dock-while-open);
closing the last Ledger window returns it to a menu-bar-only accessory. **⌘Q
closes the book**, **⌘W** closes the window, **⌥⌘Q** (and the menu bar menu →
Quit Muninn) quits Muninn. Closing the book never stops recording. Covered by
`LedgerWiringTests`; D43 proof in `docs/evidence/D43/2026-12-26/`.

The standalone `muninn-ledger` executable and `scripts/ledger.sh` stay for
synthetic iteration and for viewing a read-only copy without opening the live
store.

In the window: **↑↓** move by entry, **⌥↑↓** by episode, **Space** toggles the
reader, **⌘,** opens Settings, **⌘R** reloads, and **`[` / `]`** nudge the
episode gap live (an undocumented accelerator; Settings is the real control).
The reader never decodes images or PDFs — gated (design §7).

## Hardened for daily use (2026-12-26)

The slice was taken from a prototype to something trustworthy to run daily. What
changed, by the flaw it fixes:

- **Muninn is a window app.** Launching it opens the Ledger window (a regular
  Dock app); closing it drops to menu-bar mode (raven always present) without
  stopping the keeper; relaunching reopens the window.
- **⌘Q closes the book, the keeper lives — app-wide.** ⌘Q and ⌘W close the
  window; the **panel** closes on ⌘Q too (was: quit); with nothing open ⌘Q is a
  no-op. Recording keeps running; **⌥⌘Q** (and menu bar → Quit) quits. Enforced
  in the window's own responder (`LedgerWindow.performKeyEquivalent` → the pure
  `LedgerCommand.forKey` map), the panel's shortcut map, and a main menu that
  stays set even in menu-bar mode — so ⌘Q can never reach `terminate`.
- **Never silently synthesize.** `AppLedgerSource` / `StoreLedgerSource` no longer
  fall back to synthetic data. A missing or empty store shows an explicit **empty**
  state; a read error shows an explicit **error** state with the message; the model
  carries a `LedgerLoadState` the window renders. Standalone uses synthetic only
  when chosen, and the window labels it **"Synthetic data"**.
- **The N+1 is gone.** The timeline loads with a **bounded number of queries**
  (`ItemQueries.ledgerEvents`, five statements per batch of items) instead of
  `detail` + `history` per item (~2500 for 500 items). Covered by `LedgerReadTests`.
- **Settings (⌘,).** A real pane with a labelled `episodeGap` control (1–30 min),
  persisted across launches (`GapStore` protocol in the pure library,
  `UserDefaultsGapStore` in the app layer) and re-ruling the timeline live.
- **Honest recording eye.** Wired to the helper's real state (the same one the
  menu bar resolves, via `MenuBarStatusMonitor.pose`), injected as a
  `RecordingStatusProviding`. Red only while actually recording; standalone shows
  "Not recording".
- **Honest chrome.** The toolbar dropped the duplicated window title and the
  permanent "[ / ] to tune" note; it keeps the gap readout next to a Settings
  button. The app menu is standard (About, Settings…, Hide, Close ⌘Q, Quit ⌥⌘Q)
  with no Cut/Paste into a read-only window.
- **Reader stops echoing itself.** A short text/code clip is the body alone (no
  title repeating it); a link's host is the header title, not repeated in the body.

Structure note: the store-backed sources and gap persistence moved into a new
`MuninnLedgerStore` target (MuninnStore + MuninnLedger), so the read lives in one
place and `MuninnLedger` stays MuninnCore-only and pure.

Still deferred (unchanged): live auto-refresh (⌘R is manual), `readerOpen`
persistence per window, and everything in the list below.

A read-only store path is proven but off by default:

```bash
MUNINN_LEDGER_DB=/path/to/a/COPY.db swift run muninn-ledger
```

It refuses Muninn's own data directory (AGENTS.md rule 1). Point it at a copy.

## How it's structured to graduate

The episode math and view models are a **pure library** (`MuninnLedger`), with
no I/O and no store coupling. One `LedgerEntry` is one `capture_events` row
joined to its `content_items` row; `EpisodeGrouping.days(...)` is a pure
function with 14 unit tests. The executable is a thin window host plus a
`LedgerSource` (synthetic here; `StoreLedgerSource` shows the production read).
Production lifts `MuninnLedger` whole and swaps the source.

- `packages/MuninnLedger/Sources/EpisodeGrouping.swift` — the boundary (pure)
- `packages/MuninnLedger/Sources/Models.swift` — entry / episode / day models
- `packages/MuninnLedger/Tests/EpisodeGroupingTests.swift` — the boundary, nailed down
- `packages/MuninnLedgerStore/Sources/LedgerStoreSources.swift` — the graduation path (`AppLedgerSource`, `StoreLedgerSource`)

## What's wired, and what's deferred

Wired now:

- **In-process, inside Muninn** — the menu item opens the Ledger window in the
  menu bar app's own process (`LedgerWindowController`), not a subprocess.
- **Real data** — `AppLedgerSource` reads the app's own store read-only via the
  existing queries (WAL lets this run while the helper writes, §4.2). The menu
  bar app now links `MuninnStore` and `MuninnLedger`. Capture is never affected:
  it only reads. `scripts/ledger.sh` covers the same on a copy.

- **Dock while open (D43, accepted 2026-12-26).** Opening a Ledger window puts
  Muninn in the Dock with an app menu; closing the last one returns it to the
  menu bar. ⌘Q closes the book, ⌥⌘Q quits. Proof in
  `docs/evidence/D43/2026-12-26/`.

Still **not** done, left for the maintainer:

- **A Goldfish review and formal adoption of the Ledger as a second interface
  (D42)**, and the **⌘↩ bridge from the panel** to a clip's episode.
- A **"Keep in Dock" setting** (deferred; the Dock currently only shows while a
  window is open).
- Choosing, for the long term, read-only `StoreReader` vs. a new IPC query for
  the in-app read; the prototype uses the direct read-only reader, which gate U
  already permits (any user process can read the plaintext store today).

## Findings

### Does the chronological spine read right?

**Yes.** Time-first, newest at the top of each day's page, episodes as ruled
blocks with a derived header, strays as plain rows — this reads like a diary,
not a file list. You recognise a scene by *its apps and its hour* before you
read a single clip: `14:01–14:19 · Safari, Xcode, Terminal · 5 seen` is the
FTS5 debugging session at a glance. The derived header is doing the work the
design hoped it would.

Two things that proved important to the feel:

- **Strays with no frame** keep the page from becoming wall-to-wall boxes. A
  lone copy is just a line; only real runs get a rule. Without this the timeline
  felt over-structured in early drafts.
- **Day is the outer grouping, episode the inner.** A run across midnight splits
  at midnight (a new day is a new page). Clean, and never produces an episode
  with two dates in its header.

### What did `episodeGap` feel like?

**10 min is a good default, but it lives right on the edge of a common human
pause, and it must be tuned on real history (§9).**

- Inside a task, copies arrive 1–9 min apart; 10 min holds those together
  without merging across a real context switch. The debugging burst stays one
  scene; the scattered day (copies ~55 min apart) correctly fragments into
  strays. Both read as they actually felt.
- The failure mode is the **border case**: Slack message at 10:52, then acting
  on it (GitHub) at 11:03 — an 11-minute gap. At 10 min these split into two
  strays that obviously belong together ("review the PR"); at 12 min they merge
  into one episode. Compare `--gap 10` with `--gap 12` (or press `]` once): the
  difference is one real moment of work being whole or broken in half.
- My read: **10 min slightly over-splits** around natural reading/thinking
  pauses. 12–15 min merged the border cases without visibly over-merging the
  synthetic set. But this is exactly the call the design reserves for the
  maintainer's own history — the synthetic data can show the *shape* of the
  trade-off, not the right number. The live `[`/`]` tuning is there to make that
  judgement on real data quick.
- `episodeMaxSpan` (3 h) is unit-tested only; it needs a dense all-day dataset
  to feel, which the synthetic set deliberately doesn't have.

## Deliberately out of scope (deferred, per the design)

Density strip, the margin block, search, Kept/Tags/Collections, *since you last
looked*, the Dock/activation-policy switch (D43), light mode, image/PDF
decoding. This slice is only the spine.

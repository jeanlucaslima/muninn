# muninn-ledger — vertical slice notes

A runnable prototype of the Keeper's Ledger (`docs/designs/keepers-ledger.md`):
a window that renders clipboard history as a **day-grouped, episode-ruled
timeline with a reader pane**. Built to *feel* whether the chronological spine
reads right, and structured so the good parts graduate without a rewrite.

Debug-only, synthetic data by default, never bundled (not built by `scripts/build-app.sh`).

## Run it

```bash
swift run muninn-ledger                   # window on synthetic data (10-min gap)
swift run muninn-ledger --gap 12          # use another episode gap for this run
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

Launch Muninn, **right-click the menu bar icon → "Open the Ledger…"**, or press
**⌘⌥L**. The window opens in Muninn's own process and reads history **through the
helper** (`HelperLedgerSource`, D44); it never opens the database. For the window,
Dock and ⌘Q behavior see `docs/designs/keepers-ledger.md` §8.

This executable and `scripts/ledger.sh` stay for synthetic iteration and for
viewing a copy of a database.

In the window: **↑↓** move by entry, **⌥↑↓** by episode, **Space** toggles the
reader, **⌘,** opens Settings, **⌘R** reloads, and **`[` / `]`** nudge the
episode gap live (an undocumented accelerator; Settings is the real control).
The reader never decodes images or PDFs — gated (design §7).

## State (2026-12-26)

**Under development** (D42, D43). What works is in `docs/designs/keepers-ledger.md`:
§2 (episodes and the gap setting), §3.1 (reading, refreshing, older entries), §4
(reader) and §8 (window and ⌘Q). Three things worth knowing here:

- **Never silently synthesize.** Loading, waiting for the helper, empty and failed
  are separate states. Synthetic data is only ever shown under a "Synthetic data"
  label.
- **The timeline is a lazy stack, not a `List`.** A `List` keeps its offset when
  rows arrive above, so the text slides away while you read. `LedgerScrollTests`
  compares the pixels.
- **`--gap`** applies to one run and leaves the saved gap alone.

Known gap: capture stores a copied web address as text, so the reader's link view
only ever shows on synthetic data.

A read-only store path is proven but off by default:

```bash
MUNINN_LEDGER_DB=/path/to/a/COPY.db swift run muninn-ledger
```

It refuses Muninn's own data directory (AGENTS.md rule 1). Point it at a copy.

## Structure

- `packages/MuninnLedger`: the episode math, model, views, window and shared menu
  items. Depends only on `MuninnCore`; history comes in through `LedgerSource`.
- `apps/muninn-menubar/Sources/HelperLedgerSource.swift`: the app's source.
- `packages/MuninnLedgerStore`: `StoreLedgerSource`, a copy of a database, for
  this executable only. `scripts/check.sh` fails if the app depends on it.

Not done: the Goldfish review and adoption (D42), the ⌘↩ bridge from the panel, a
"Keep in Dock" setting, and remembering `readerOpen` per window.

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
looked*, light mode, image/PDF decoding. This slice is only the spine.

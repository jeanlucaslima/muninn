# The Keeper's Ledger — Design

Status: **Under development** (maintainer-directed 2026-12-26) · Started 2026-12-25 · Not yet reviewed: a Goldfish review is still required before adoption (D42)

Muninn is moving from a menu bar utility to a full window application, and isn't there yet. **Built:** the day and episode timeline (§2), the reader for text, code and file references (§4), the episode gap setting, and the window's launch and quit behavior (§8). **Everything else here is a plan.**

A windowed companion to the menu bar panel. This document is **what a windowed Muninn would be and why**. It works with:

| Document | Holds |
|---|---|
| `docs/designs/muninn-v2.md` | the system: architecture, invariants, interfaces, gates |
| `docs/brand.md` | the ravens and the palette this window uses |
| `docs/decisions.md` | D42 (this interface), D43 (Dock / activation policy), D44 (reads through the helper) and D45 (what may stop the keeper) |

This is a **product and UI** direction, not new platform work. It adds a second reader over the history that already exists. It does not change capture or the security model: like the panel, it sees data only through the helper (§3.1). Where it would touch those (the Dock, image decoding), it stops at a decision and a proof.

---

## 1. The idea

The raven holds a key, so it keeps a book. Muninn already has **the beak** — the ⌘⌥V panel that finds one thing in seconds. The Ledger is **the book**: a resizable window, in the Dock, where you recover the *scene* around a clip in minutes.

| | The beak (panel) | The book (Ledger) |
|---|---|---|
| Purpose | Retrieval | Exploration |
| Interaction | Seconds | Minutes |
| Intent | Find something | Rediscover something |
| Organization | Search | Time, then collections |

They are one product, not two. The bridge is a single keystroke (§5.6): ⌘↩ on any panel row opens the Ledger on that clip's episode.

**Time is the spine.** The Ledger is chronological first; kinds, tags and collections are lenses over the same history.

### 1.1 Non-goals

Muninn is where you **recover** what you have already encountered, not where you write. The Ledger has **no editor, no notes field, no canvas, no titles, no summaries**. The risk that sinks this feature is becoming a second brain — each of tags, then collections, then "just a title," then "just a note" is reasonable alone, and together they turn a self-writing ledger into an app that needs tending. The guard is the rule in §3: the Ledger is a *reader*, and nothing a user does in it is required for capture or recall to work.

No LLM, no embeddings, no semantic search. Every derived thing below (episodes, headers, the margin) is computed from timestamps and existing columns, and is explainable.

---

## 2. The episode

The central idea. You rarely remember the clip; you remember what you were doing. At 14:01 you copied a URL in Safari, at 14:02 a line of Swift in Xcode, at 14:03 an error in Terminal — three independent clips that are one recognizable **episode** of work.

**Definition.** An episode is a run of capture events with no silence longer than `episodeGap`. It is computed at read time from `capture_events.captured_at` and **never stored**.

| Tunable | Default | Why |
|---|---|---|
| `episodeGap` | **10 min** | Copies come in bursts inside a task. 5 min splits a debugging session at every think-pause; 30 min merges lunch into the morning. |
| `episodeMaxSpan` | 3 h | A hard cut, so an all-day trickle isn't one episode. |
| stray | 1 event | A lone copy is not an episode; it renders as a plain row with no frame. |

Because episodes are derived, changing `episodeGap` in Settings re-rules the whole book instantly and loses nothing. **This is built:** a Settings pane (⌘,) carries a labelled gap control (1–30 min) that persists across launches and re-rules the live timeline; the hosts inject persistence through a small `GapStore` protocol (`UserDefaultsGapStore`). **App-focus signals stay out of v1**: `capture_events` records the app copied *from* (`source_app_name`), and the time gap alone is honest and explainable. The default must be tuned against the maintainer's real history before anything is built on top of it (§9).

**Display.** Inside a day, an episode is a ruled block: a hairline rule down the left, a one-line derived header, then its rows. The header is never generated:

```
14:01–14:19 · Safari, Xcode, Terminal · 7 seen
```

You recognize an episode by its apps and its hour.

**In the density strip** (§5.3): each dark band is an episode, its height its duration. Click to land on it; drag to scrub.

**In search** (§5.5): results are flat rows; each hit carries its episode header as a quiet second line. Press → on a hit and the results fall away — the timeline scrolls to that episode with the hit selected and the term still highlighted. ← returns to the results exactly as they were. *Search is the entry point; the episode is the expansion.*

**"Since you last looked."** The Ledger stores one watermark: when its window last closed. On reopening, the timeline is at *now*, and one line of secondary text sits at the top — *Since you last looked: 6 episodes, 41 things seen.* A labelled hairline rule (*last looked, Tuesday 16:40*) sits in the timeline at the watermark; ⌘↑ jumps to it. No Dock badge, no notification, no unread count.

**Seen again.** A clip copied on several occasions (`content_items.capture_count > 1`) shows `seen ×4`. In the reader, the provenance block lists every sighting; selecting one jumps to *that* episode. The same snippet in three scenes is three memories — only an event log can show that.

---

## 3. The log and its projections

One finding shapes the whole design: **the store is already an append-only log.**

- **The log** is `capture_events`: "at 14:03, from Terminal, the raven saw item 812." Capture only ever appends an event (and inserts the item if its hash is new).
- **The things** are `content_items` and their `representations`, deduplicated by `content_hash`.
- **Projections** are everything else, all derived or layered on top: days, episodes, the density strip, the margin, kinds, search (FTS), Kept (`is_pinned`), tags, collections, the *last looked* watermark.

**Why capture is never blocked.** Organizing writes go to their own tables (or a single flag), never to `capture_events`. The Ledger is a reader. If the window crashes or a tag write fails, the helper keeps appending.

**The one honest exception: Forget.** Forgetting truly erases the content and its events — it is not a tombstone that keeps the text (`ON DELETE CASCADE` already does this). "Append-only" describes *capture*, not a promise that nothing can be removed; the immutable-log framing must never weaken deletion. Stated here because D42 leans on the framing.

### 3.1 Reading (D44)

The window reads through the helper and never opens the database.

- **`timeline`** returns one page of capture events, newest first, each with its item's preview. The next page starts at the last event's cursor. Paging by event means no sighting is skipped.
- **`get`** returns the full text when a clip is selected and its preview was cut.
- **Older entries** load as the end of the timeline comes into view. While older ones exist, an episode they could still extend is marked partial: `…–14:19 · Safari · 3+ seen`.
- **New captures** appear within about 2 s while the window is open. ⌘R, and coming back to the window, re-read everything loaded. A refresh keeps the scroll position and the selection, or moves the selection to its nearest neighbour if the clip is gone.
- **No helper** is its own state, not an empty ledger: the window waits and fills in when the helper answers. If the helper goes away later, the page stays and says it may be out of date.

---

## 4. The reader and content kinds

The detail pane is a **reader**, not an inspector. Each kind is shown as itself:

- **Text** at a comfortable reading measure.
- **Code** in SF Mono with line numbers.
- **A link** as its title and host.
- **A colour** as a large swatch with hex, RGB and HSL, each copyable. (Swatches are parsed from text — no decoding — so Colours works in phase 1.)
- **An image or PDF** on a neutral mat with dimensions — **gated** (§7): until gate D (D17), images and PDFs show kind, size, app and time only, exactly as the panel does today.

Beneath every clip, a **provenance line** in ledger voice: *Copied from Xcode, 14:02. Seen ×3.*

The reader never **echoes itself**: a short text or code clip is shown as the body alone (no header title repeating it), and a link's host appears as the header title, not again in the body.

---

## 5. The window

### 5.1 Stable spine, the user's toggles

At rest the window is **toolbar and timeline, nothing else** — the timeline alone is a complete app. Accessory panes are toggled **by the user** and persist per window; nothing rearranges on inferred intent (that instability is the file-manager feel this avoids).

| Pane | Key | Behaviour |
|---|---|---|
| Shelves (left) | ⌘1 | Slides in. Never opens itself. |
| Reader (right) | Space / ⌘2 | Opens for the selection and stays as selection moves, until closed. If the user closed it, selecting does not reopen it. |
| Contact sheet | ⌘3 | A **view toggle of the timeline column**, remembered per shelf. Images and Colours default to it; every other shelf defaults to list. Same entries, same day/episode grouping, drawn as tiles. |

A search does not open the reader; an image does not switch the view.

### 5.2 Shelves (the sidebar)

Shelves, not a filter builder: **Everything**, **Kept**, then **Kinds** (Text, Code, Links, Images, Colours, Files), then source apps, then **Tags** (phase 2) and **Collections** (phase 3). An entry appears in the main timeline exactly once, whatever it belongs to.

### 5.3 The density strip

A thin vertical strip on the timeline's trailing edge, where a scrollbar would be. Each day is a segment; each dark band is an episode, height = duration. Two zooms (days, months). The current episode's band is outlined in the **system accent**, never red.

### 5.4 The margin

The margin has two forms:

- **Unfiltered timeline:** neighbours are the rows around you; the margin is implicit.
- **A lens is on** (search, Kept, a tag, a kind): neighbours are hidden by the filter, so the reader grows an **In the margin** block — what came just before and after, across apps. One keystroke (→) turns it into the full episode.

### 5.5 Search

⌘F, or just start typing. Results are flat, ranked as in the panel. → expands a hit into its episode; ← returns. Esc clears the lens and returns you to where you were.

### 5.6 Keyboard (keyboard-first)

Every key the panel has means the same thing here.

| Key | Does |
|---|---|
| ↑ ↓ / j k | Move by entry |
| ⌥↑ ⌥↓ | Move by episode |
| ⇧⌥↑ ⇧⌥↓ | Move by day |
| ⌘↑ / ⌘↓ | Jump to *last looked* / to *now* |
| → / ← | Expand a hit into its episode / back to results |
| Return | Copy (and paste, if that's the panel's setting) |
| Space | Reader open / closed |
| ⌘P | Keep / unkeep |
| ⌘T | Tag (phase 2) |
| ⌘⌫ | Forget |
| ⌘F / typing | Search; Esc clears the lens |
| ⌘1 ⌘2 ⌘3 | Shelves · Reader · list/contact-sheet |
| ⇧⌘P | Pause / resume |

### 5.7 Sketches

Main window, shelves and reader both on:

```
┌──────────────────────────────────────────────────────────────────────────────────────┐
│ ● ● ●   ◧   ☰ ▦          🔍 Search the ledger                 (◉) Recording     ◨   │
├──────────────┬────────────────────────────────────────────┬─┬────────────────────────┤
│ LEDGER       │ Since you last looked: 6 episodes, 41 seen │ │ let store = try Store( │
│  Everything  │                                            │█│   path: dbURL,         │
│  Kept     12 │ THURSDAY · 24 DECEMBER                     │█│   mode: .readWrite)    │
│              │ ┃ 14:01–14:19 · Safari, Xcode, Terminal · 7│ │                        │
│ KINDS        │ ┃ 14:01  Safari    sqlite.org/fts5.html    │█│                        │
│  Text        │ ┃ 14:02  Xcode   ▸ let store = try Store(… │ │ ─────────────────────  │
│  Code        │ ┃ 14:03  Terminal  FTS5 checksum mismatch  │ │ Swift · 3 lines · 71 B │
│  Links       │ ┃ 14:09  Safari    PRAGMA quick_check      │█│ Xcode · Thu 14:02      │
│  Images      │ ┃ 14:19  Xcode     try db.ftsRead()  ◆ ×3  │█│ seen ×3                │
│  Colours     │                                            │ │   Thu 24 Dec 14:02  ›  │
│  Files       │   11:40  Mail      Rua das Flores 212, …   │ │   Mon 21 Dec 09:31  ›  │
│              │                                            │█│   Fri 11 Dec 17:05  ›  │
│ TAGS         │ ┃ 09:12–09:31 · Figma, Safari · 4          │ │                        │
│  # sqlite    │ ┃ 09:12  Figma     #E8DFC8                 │ │ # sqlite  # gate-a     │
│  # gate-a    │ ┃ 09:14  Figma     image · 1.2 MB · PNG    │█│                        │
│              │ ── last looked, Tuesday 16:40 ──────────── │ │ ↩ Copy ◆ Keep ⌫ Forget │
│ COLLECTIONS  │ TUESDAY · 22 DECEMBER                      │ │                        │
│  FTS5 hunt   │ ┃ 16:02–16:40 · Terminal, Notes · 9        │█│                        │
└──────────────┴────────────────────────────────────────────┴─┴────────────────────────┘
  shelves (⌘1)        timeline: the spine, always here    strip      reader (Space)
```

The margin, from a search hit expanded into its episode (shelves closed):

```
┌──────────────────────────────────────────────────────────────────────────────────────┐
│ ● ● ●   ◧   ☰ ▦     🔍 checksum                 ‹ 3 of 5 results   (◉) Recording  ◨ │
├─────────────────────────────────────────────────────┬─┬──────────────────────────────┤
│ THURSDAY · 24 DECEMBER                              │ │ FTS5 checksum mismatch       │
│ ┃ 14:01–14:19 · Safari, Xcode, Terminal · 7 seen    │ │ in search_index              │
│ ┃ 14:01  Safari    sqlite.org/fts5.html             │█│ ───────────────────────────  │
│ ┃ 14:02  Xcode     let store = try Store(…          │ │ Text · 1 line · Terminal     │
│ ┃ 14:03  Terminal ▸FTS5 ‹checksum› mismatch in se…  │█│ Thu 24 Dec 14:03             │
│ ┃ 14:09  Safari    PRAGMA quick_check               │ │ IN THE MARGIN                │
│ ┃ 14:19  Xcode     try db.ftsRead()            ◆    │ │  ↑ 14:02 Xcode   let store…  │
│                                                     │ │  ↓ 14:09 Safari  PRAGMA qu…  │
│   ← back to results      ⌥↑ ⌥↓ previous / next episode │ │                           │
└─────────────────────────────────────────────────────┴─┴──────────────────────────────┘
```

`(◉)` is the eye — the only red in the window. `◆` marks Kept, drawn in the label colour. `▸` is the selection.

---

## 6. Kept, Tags, Collections

Three distinct primitives, laddered by store cost (which sets the build order in §7). None may interrupt automatic capture.

| | Kept | Tags | Collections |
|---|---|---|---|
| Is | A flag: "this matters" | Many-to-many labels | Ordered, curated sets |
| Store cost | Exists today (`is_pinned`) | One join table | Two tables, with order |
| Mark in a row | `◆` trailing | Quiet `#name` chips, reader by default | None in rows; listed in the reader |
| Gesture | ⌘P | ⌘T, type-ahead | Drag to a shelf, or *Keep the episode* |
| Shelf order | Chronological | Chronological | **The author's order** — the only non-chronological shelf |
| Extra effect | Exempt from retention pruning (D18) | — | Named, reorderable |

Kept is a signal, tags are associations, collections are arrangements. Kept also renames the panel's "pin" in the UI; the column stays `is_pinned` (D37). Collections and retention are among the open candidates in D1.

---

## 7. Roadmap

| Phase | Ships | Needs |
|---|---|---|
| **1 — the text-and-time Ledger** (buildable now) | Window + Dock policy (D43); timeline by day; episodes; density strip; the margin; *since you last looked*; search with expand-to-episode; reader for text, code, links, file refs; Kept; `seen ×N` with sightings; the eye; closed-book states; ⌘↩ from the panel; Kinds shelves; **Colours contact sheet** (swatches parsed from text). | Read queries over existing tables; D43 resolved; one watermark value, no schema change otherwise |
| **2 — Tags** | Join table; ⌘T; tag shelves; `tag:` in search and the CLI | One migration |
| **3 — Collections** | Ordered sets; drag to shelf; *Keep the episode*; reorder | One migration |
| **Waits on gate D (D17)** | Image/PDF thumbnails in rows; the reader's image/PDF view; the **Images contact sheet**; OCR text in search | The sandboxed worker |

Until gate D, the Images shelf opens in list view and its contact-sheet toggle is disabled with a one-line reason. **Do not decode in the app to get the image wall early** — that is `docs/handoff.md` open item 4, the maintainer's call, not a design convenience.

Phase 1 inherits the store's gate-U limits (plaintext DB, unauthenticated socket, no screen-lock handling). A window that shows weeks of history at once raises the cost of the missing screen-lock handling (§4.4, PROOF-011); noted in D43.

---

## 8. Dock and activation policy

**Under development** (D43, maintainer-directed 2026-12-26).

- **The Ledger is an app of its own**, inside Muninn.app and shown as "Muninn". Its process holds the window and nothing else. ⌘Q, the Dock's Quit, ⌘Tab+Q and closing the window end it, as in any Mac app.
- **Muninn.app is the keeper's face**: raven, panel and helper, in the menu bar only. **A manual launch opens the Ledger; Launch at Login shows only the raven.** Opening Muninn again brings the Ledger back, and opening the Ledger alone starts the keeper.
- **No shortcut and no quit request stops the keeper** (D45), and neither does a crash of the Ledger. There is no ⌥⌘Q.
- **"Quit Completely"** stops Muninn, recording included. It is in the menu bar icon's menu and the app menu, with no key equivalent.
- **Logout, restart and shutdown** are never held up.
- A "Keep in Dock" setting is deferred.

`docs/evidence/D43/2026-12-28/` covers the split and quitting. The proof in `docs/evidence/D43/2026-12-26/` covers an earlier model (in the Dock only while a window is open, never opened by launching) and the activation-policy calls. The shortcut mappings and login detection have unit tests; the on-screen behavior still needs the checks in `docs/handoff.md`.

---

## 9. What matters most, and open questions

**Get the episode boundary right.** If episodes match how a session of work actually felt, the strip, the margin, search expansion and *since you last looked* all work. If they are wrong — ten fragments for one task, or a whole afternoon in one block — every feature on top looks arbitrary. **Tune `episodeGap` against real history before building anything on it.**

**Settings exposes `episodeGap` (resolved).** It is a labelled, persisted control in the Settings pane (⌘,), not a fixed constant — the maintainer tunes it against real history and the value sticks. The live `[` / `]` nudge stays as an undocumented accelerator. Persistence is injected via `GapStore`.

Open for the maintainer (→ Goldfish review, then decisions):
- **D42** — adopt the Ledger as a second interface, and the scope line Kept / Tags / Collections (intersects D1).
- **D43** — Dock / activation policy: under development with D42; what's left is on-screen verification. What ⌘Q may do is settled by D45.
- The *last looked* watermark is the only new stored state in phase 1 — where it lives (a small key-value row vs. app preferences).

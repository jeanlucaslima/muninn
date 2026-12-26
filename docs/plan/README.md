# Muninn — Plan

Started 2026-12-26. This folder holds **what there is to build, in what order, and what each step waits on**. It records the plan, not the design: the design is `docs/designs/`, the decisions are `docs/decisions.md`, and current state is `docs/handoff.md`.

| File | Holds |
|---|---|
| `steps.json` | Every step: its track, what it depends on, what it gives, what it needs from the maintainer |
| `steps/<id>-goal.txt` | A step's done-conditions, lettered; each needs recorded proof. Plain text, so it can be pasted after `/goal` |
| `steps/<id>-prompt.md` | The prompt that starts a session on that step |
| `steps/<id>-note.md` | What a step taught, when its prompt asks for a note |
| `board.html` | The board, written by `swift run muninn-board` (§4). Not committed |

To start a step in a new session:

1. Set the goal: `/goal` followed by the text of `steps/<id>-goal.txt`.
2. Then send:

> Read `docs/plan/steps/<id>-prompt.md` and do it; the goal is `docs/plan/steps/<id>-goal.txt`.

A goal and prompt are written when a step is about to start, not for all steps ahead of time.

## 1. What the maintainer stated on 2026-12-26

These came out of one discussion. **None is in `docs/decisions.md` yet**; step AW-1 records the first group. Until then this section is the only record.

### 1.1 The keeper never stops by accident

- Muninn lives on the Mac and keeps watching. **Stopping it is always possible, and always deliberate.** The test for any control is "could someone trigger this without meaning to?", not "is it the keyboard?".
- **The keeper is the system.** It watches, stores and answers. The Ledger app, the panel and the CLI are clients. A client's lifetime never decides the keeper's.
- **⌘Q and its equivalents govern only the Mac app.** They behave as on any app: the window and Dock icon go. They never reach the keeper.

| Action | Deliberate? | Effect |
|---|---|---|
| The raven's menu → the stop item | Yes | Stops the keeper |
| The app menu → the same item, with no key equivalent | Yes | Stops the keeper |
| `muninn stop` | Yes | Stops the keeper |
| ⌘Q, the Dock's Quit, ⌘Tab+Q | No | Quit the app only |
| ⌥⌘Q | No | Removed |
| Closing a window; a client crashing | No | Nothing happens to the keeper |

The trigger was GitHub issue #16. The maintainer called it "a horrible problem", not a minor bug.

**Not settled:** the stop item's wording ("Quit Completely" was the maintainer's phrase; "Stop Watching and Quit…" was proposed), and whether it asks for confirmation.

### 1.2 Priority

Safety and consistent behavior come first. Tracks, in order:

1. **Always watching**: Muninn does the same thing every time and never stops by accident.
2. **Safety**: gates A to D (encryption, caller identity, lock handling, the worker).
3. **Experience**, then **Understanding**, then **Organizing**: parked until the first two are well advanced.

Every feature built before encryption has to be verified again after it, and adds to what the plaintext store holds.

### 1.3 Product direction (a draft, not accepted)

> Muninn remembers what passed through my clipboard, and knows what it is looking at. It keeps everything without being asked. It recognizes what each thing is and sorts it without me filing anything. When I want something back, it is already where I'd look for it. And it helps me keep the history worth having: what matters stays close, what shouldn't be there goes.

This is the candidate answer to D1. It waits on four answers:

- Does "understands" mean recognizing kinds, or grasping meaning? (UN-1)
- Is deletion asked each time, or set once as rules? (UN-3)
- What is a macro: snippets, transformations, sequences or templates? (OR-1)
- "Simple and advanced, one more industrial and one more futuristic": two modes, or two looks? (EX-2)

Settled the same day: **pinning is enough.** No separate saved, kept or favorite state (D37 stands). Folders and macros are wanted later.

### 1.4 What the maintainer said about the interface

- Settings has one setting (the episode gap), and a user doesn't understand it.
- The reader is "good, but not nice".
- No animations, and no visual spine. `docs/brand.md` currently says the character lives in the icons and not in custom widgets; this asks for the opposite (EX-1).

## 2. The board

The maintainer wants to see what needs building, what is built and the current status, and to know what to hand the coding agent next. A board in another of the maintainer's projects does this; the approach here takes its model and leaves its machinery.

**Taken:** a goal per step with lettered conditions and proof; a prompt per step; dependencies with ready and queued, and one sentence on why a step can't start; what each step gives, in plain words; "needs you" as a state of its own; one headline naming the next step.

**Left out:** live session telemetry, buttons that start terminals, a web server.

**The rule:** status is derived, not maintained. `docs/decisions.md`, `docs/proofs.md`, `docs/evidence/`, GitHub issues and `git log` already record most of it. `steps.json` adds the one missing thing, the steps and their dependencies. A decision is a step like any other, because decisions block more here than code does.

Built in layers, each of which has to earn the next:

1. `steps.json` (this folder)
2. A static page generated from it (PL-1)
3. `/next` and `/step` project skills (PL-2)
4. Hooks and a status line (PL-4, only if status drifts)

## 3. `steps.json`

```
tracks[]  id, name, state ("active" | "parked"), gives
steps[]   id          track prefix and a number; never reused
          track
          kind        build | docs | proof | decision | human | review
          title
          gives       what the maintainer has once it is done, in plain words
          deps        ids that must be done first
          status      todo | doing | done
          needs_you   what only the maintainer can do (optional)
          extra_mile  true when nothing depends on it and it can be skipped (optional)
          refs        decision, proof or issue this step is recorded by (optional)
          evidence    where the proof of a done step is kept (optional)
          goal, prompt  paths, once written (optional)
          note        (optional)
```

- Tracks are in priority order. **The next step** is the first ready step of the first active track, in file order.
- A step is **ready** when it isn't done and every dependency is. Otherwise it is **queued**.
- Where `refs` names a decision, a proof or an issue, that record's status is the truth and `status` here is only a fallback.
- Gates B to D are one step each. They are split when their gate starts, as `muninn-v2.md` §7 requires.

## 4. The board page

```
swift run muninn-board
open docs/plan/board.html
```

Run it from the repository root. It reads `steps.json`, the Registers of `docs/decisions.md` and `docs/proofs.md`, the goal and prompt files, and the repository's issues through `gh issue list`. It writes one HTML file holding its own CSS, SVG and script, with no outside address, no library and no font from the network, so it opens from disk with the network off. The code is `packages/MuninnBoard/` and `apps/muninn-board/`; its tests run in `scripts/check.sh`.

| Option | Does |
|---|---|
| `--out <file>` | Writes the page somewhere else |
| `--root <dir>` | Reads another checkout |
| `--no-github` | Doesn't ask GitHub |

### What is on it

- **The map** is the page: a lane per track, a mark per step, and a line from each step to the steps that come after it. Lines run left to right. Pointing at a step or selecting it lights everything it comes after and everything that waits on it.
- **Next**, on the left and as the eye on the map. It is the only place the red of the eye is used.
- **Needs you**, in two lists: *Blocking now* (active tracks) and *Later* (parked tracks and extra miles). The number beside each entry is how many steps can't be done until it is, counting the ones behind the ones behind it; each list has the largest first.
- **Tracks**, as lists under the map, and the open step in their place when one is selected.

| Mark | State |
|---|---|
| Filled disc with a tick cut in it | done |
| Heavy ring | ready |
| Small dashed ring | queued |
| Filled triangle, ember | waiting on you |
| Diamond, ember | decision |
| A dotted ring around any of these | extra mile |
| The eye around the mark, with a red pupil | the next step |

A dotted line comes from a step that is done; a solid one from a step that isn't. A done step says when it was done: the date in its deciding record, or the date of its evidence folder (the newest dated folder inside it when its own name has no date). When neither exists the page says no record gives it.

### Copying

Every step has buttons for its start line, its `/goal` command with the goal's text, its prompt, its id and its evidence path. A step with no goal or prompt copies a line asking the coding agent to write them, and not to start the step. The page says what it copied.

### Keys

| Key | Does |
|---|---|
| arrows, or `h` `j` `k` `l` | Move between steps on the map |
| `enter` | Open the step |
| `n` | Go to the next step |
| `s` `g` `p` `i` `e` | Copy its start line, `/goal` command, prompt, id, evidence path |
| `/` | Filter by text |
| `y` `x` `c` | Needs you only; hide extra miles; clear filters |
| `v` | Switch the look |
| `esc` | Close the step, or leave the filter |
| `?` | The list of keys |

Filters narrow the map and the lists together: text, state (the legend's buttons), track, needs you only, hide extra miles.

### The two looks

Both use only the dark palette of `docs/brand.md`. The choice is kept in the browser and survives a reload.

| | **Forge** (industrial) | **Aether** (futuristic) |
|---|---|---|
| Type | DIN Condensed and DIN Alternate: narrow, heavy, stamped | Futura and Avenir Next: wide, light, letter-spaced |
| Edges | Square corners, 2px rules, a scratched hatch behind the left column | 18px corners, hairlines, a soft glow on what is live |
| Lines on the map | Right angles, run along the gutters between columns and the edges of lanes | Curves |
| Motion | 0.2s in five steps, like a ratchet | 0.5s, eased |
| Next | A red bar down the card's edge | A thin red outline with a faint red glow |

The fonts are ones macOS ships; nothing is downloaded. With "reduce motion" set in the system, neither look animates.

**Which record decides a step's status** (accepted by the maintainer, 2026-12-26). When a step names several records, the first of issue, proof and decision decides:

| Record | Done | Not done | Doesn't say |
|---|---|---|---|
| Issue | closed | open | — |
| Proof | Passed | every other status | an unknown status |
| Decision | Accepted, Deferred, Rejected | Open, Pending proof, Under development | Revised, an unknown status |

When the record doesn't say, or GitHub can't be reached, the page shows the record's words, uses `status` from `steps.json`, and marks the step. When the record and `steps.json` disagree, the page shows the record and marks the disagreement.

**It stops instead of guessing.** A missing or invalid `steps.json`, a misspelled field, an unknown dependency, a duplicate id, a cycle, or a named decision or proof that isn't in its Register ends the command with a message naming the problem, and no page is written.

When the first active track has no ready step, Next is the first ready step of the next active track.

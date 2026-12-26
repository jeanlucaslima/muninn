# Muninn — Plan

Started 2026-12-26. This folder holds **what there is to build, in what order, and what each step waits on**. It records the plan, not the design: the design is `docs/designs/`, the decisions are `docs/decisions.md`, and current state is `docs/handoff.md`.

| File | Holds |
|---|---|
| `steps.json` | Every step: its track, what it depends on, what it gives, what it needs from the maintainer |
| `steps/<id>-goal.txt` | A step's done-conditions, lettered; each needs recorded proof. Plain text, so it can be pasted after `/goal` |
| `steps/<id>-prompt.md` | The prompt that starts a session on that step |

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

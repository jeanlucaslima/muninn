# PL-1 — Static board page: prompt

Task: build the command that turns Muninn's plan into one static HTML page showing what is next, what waits on the maintainer, and the state of every track.

Read first:
- `docs/plan/README.md`: the plan, why the board exists, and the `steps.json` format
- `docs/plan/steps.json`: the data
- `docs/plan/steps/PL-1-goal.txt`: the conditions that make this done (also set with `/goal`)
- `AGENTS.md`, and `docs/brand.md` for the palette

Constraints:
- Status is derived wherever a record exists (goal G). Never show a state the records don't support (goal H).
- No server, no package dependency, nothing installed.
- The page is for one reader, the maintainer, who wants to know at a glance what to hand the coding agent next. Next and Needs you come before everything else.

Choices to settle with the maintainer before building; propose, then wait for a yes:
1. **What the generator is written in.** Suggested: a debug-only Swift executable target beside `apps/muninn-gallery` (`swift run muninn-board`), so its tests run in `scripts/check.sh` with the rest. The alternative is a single-file script using only a standard library.
2. **How it looks.** Suggested: the dark palette tokens from `docs/brand.md` (bone on ink, the red eye marking the next step) as a first trial of the identity. The alternative is a plain page.
3. **Where the page is written**, and the `.gitignore` entry for it.

Done when: every condition in the goal is proven, with the evidence in `docs/evidence/plan/<date>/`, and `scripts/check.sh` passes.

Out of scope:
- The `/next` and `/step` skills (PL-2), hooks and the status line (PL-4)
- Any live or interactive behavior: buttons that run commands, polling, session tracking
- Changing `docs/decisions.md`, `docs/designs/` or the steps themselves, beyond marking PL-1 done. If the data or its format looks wrong, say so and propose the change.

Leave for the maintainer: looking at the page and saying whether it answers "what do I do next". List anything you noticed and didn't do.

Don't commit until asked. One commit per finished piece, each building and passing on its own.

# PL-5 — The visual board: prompt

Task: turn the plan board from a page of text into a visual instrument. The maintainer should read the state of the whole plan from shapes and colour in a second, see how the steps depend on each other, and copy whatever the next session needs with one click. Make it bold.

Read first:
- `docs/plan/steps/PL-5-goal.txt`: the conditions that make this done (also set with `/goal`)
- `docs/plan/README.md` and `docs/plan/steps.json`
- `packages/MuninnBoard`, `apps/muninn-board` and `docs/evidence/plan/`: what PL-1 built and proved. Build on it as it stands in the working tree, committed or not.
- `docs/brand.md`: the palette and the two ravens

What the maintainer said about the first board (2026-12-26):
- "It doesn't give me visual status well, just text."
- "It doesn't give me even options to copy."
- The next step it named had no prompt, so there was nothing to start.
- Needs you was 20 flat rows, with parked decisions and extra miles mixed in with what blocks work today.
- The tracks and the dependencies were below the fold, or visible one step at a time.
- About Muninn's interface in general: no animations, no visual spine; it "could be so much more", with one look more industrial and one more futuristic. This page is the first place to try that.

Direction:
- The map is the page. Lists support it; they are not the page.
- Go far on the look. This is a private tool for one reader, so it can be denser, stranger and more expressive than the app. Two looks, switchable, are part of the goal: treat them as a trial of the identity, and say afterwards what each taught you.
- If a frontend design skill is available in the session, use it.
- Wild in how it looks and moves; strict in what it claims. The page still never shows a state the records don't support.

Constraints:
- One HTML file, self-contained: inline CSS, JavaScript and SVG. No libraries, no fonts or anything else from the network, no server.
- Copy must work from a `file://` address. Check it in a real browser; the clipboard API behaves differently there than on a served page.
- Add PL-5 to `steps.json` (track PL, kind build, after PL-1) and move the AW track ahead of PL.

Done when: every condition in the goal is proven, with the evidence in `docs/evidence/plan/<date>/`, and `scripts/check.sh` passes.

Out of scope:
- The `/next` and `/step` skills (PL-2), hooks and the status line (PL-4)
- Anything that runs a command from the page, a server, live updating
- Changing the app's own interface, `docs/brand.md`, `docs/decisions.md` or `docs/designs/`. What this page teaches about the identity goes in a note for the maintainer, as input to steps EX-1 and EX-2.

Leave for the maintainer: which look they prefer and what feels wrong. List anything you noticed and didn't do.

Don't commit until asked.

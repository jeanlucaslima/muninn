# PL-5 — The visual board: evidence (2026-12-26)

The goal is `docs/plan/steps/PL-5-goal.txt`. The command is still `swift run muninn-board`. Pictures were taken in Chrome from a `file://` address through chrome-devtools, at 1500×1000 unless said. Logs hold what was read back from the page or printed by a command. Tests are named as in `check.log`; PL-5's are in `packages/MuninnBoard/Tests/VisualBoardTests.swift`, PL-1's in `BoardTests.swift`.

## Conditions

| | Proof |
|---|---|
| A | `first-screen-forge.png`, `first-screen-aether.png`. `first-screen.log`: the page doesn't scroll, 46 of 46 marks and all 6 lanes are in view, each lane shows its count, and each state has its own element and colour. Tests "Each state has its own shape, shown in the legend, with an extra mile and the next step marked on top" and "A done step shows when it was done…" (the header's bars). |
| B | `step-selected-chain-lit.png`, `step-selected-chain-lit-aether.png`, `step-pointed-chain-lit-aether.png`. `chain.log`: the lit steps and lines for a selected and a pointed-at step, checked by hand against `steps.json`. Suite "The map" (4 tests): lanes, columns, one line per dependency, inline SVG. `single-file.log`: nothing is loaded, so no library. |
| C | `first-screen-*.png`. `first-screen.log`, "whereTheRedIs": the Next card, the Next mark on the map, and the small eye beside the word Next and the next step's own rows; nothing else. The card's buttons: test "The page's buttons carry those lines, the id and the evidence path". |
| D | `first-screen-*.png`, `narrow-full.png`. Test "Needs you is split into blocking now and later, each with the most waited-on first"; "The count follows the whole chain behind a step and leaves out done steps". `run.log`: 9 blocking now, 11 later. |
| E | `clipboard.log`: real mouse clicks and key presses on the `file://` page, each followed by `pbpaste`: start line, `/goal` command, prompt, id, evidence path, and the request for a step with no goal or prompt. `copy-confirmation.png`. Suite "What the copy buttons copy" (5 tests). |
| F | `keyboard.log`: real key presses for moving, opening, copying the start line and the goal, filtering, closing, and the list of keys. `keys.png`. |
| G | `filters.log`: track, state, needs-you only, hide extra miles and text, with the map and both lists counted after each; the empty result. `filter-applied.png`, `filter-empty.png`. |
| H | `first-screen-*.png` (the figure and bars in the header; "Done, recorded …" in the track lists). Test "A done step shows when it was done, from its evidence or its record, or says nothing records it" (the date, the link, the header). `single-file.log` lists the evidence links in the real page. |
| I | `first-screen-forge.png`, `first-screen-aether.png`. `looks.log`: switched, reloaded, still there, both ways. Test "Two looks, the filters, the keys and reduced motion are in the page…" also checks every colour in the stylesheet is one of the palette's. Names and differences: `docs/plan/README.md` §4, "The two looks". Every condition was run in both looks. Forge: the logs and pictures named in the other rows. Aether: `first-screen.log` (A, C, D, H), `chain.log` (B), `motion.log` (J), and `aether.log`, which repeats E, F and G with the look set to Aether: every copy button clicked and every copy key pressed with `pbpaste` after each, the keys for moving, opening, filtering, closing and the list of keys, and each filter with the map and lists counted. Pictures: `aether-copy-confirmation.png`, `aether-copy-start-line.png`, `aether-keys.png`, `aether-filter-applied.png`, `aether-filter-track-and-state.png`, `aether-filter-empty.png`. |
| J | `motion.log`: with motion allowed, selecting and switching looks animate; with reduce motion set, nothing does. `motion-after-switch.png`, `motion-reduced-switch.png`. |
| K | `run.log`, and the hand check below. |
| L | `run.log` (one command, one file); `single-file.log`; `network-off.log` and `network-off.png`; `invalid-plans.log`; `disagreement-and-no-github.log`; `check.log`: exit 0, MuninnBoardTests 41 tests in 9 suites (PL-1's 27 and 14 new). |
| M | First screen in each look: `first-screen-forge.png`, `first-screen-aether.png`. Step selected, chain lit: `step-selected-chain-lit.png`. Filter applied: `filter-applied.png`. Copy confirmation: `copy-confirmation.png`. Narrow: `narrow.png`, `narrow-full.png`. |

## The next step, checked by hand (K)

`steps.json` lists the tracks AW, PL, SF, EX, UN, OR; AW is first and active. Its steps in file order:

- AW-0: `done`, no record named, so it is done.
- AW-1: `todo`, no dependencies. Ready.

So the next step is **AW-1**, which is what `run.log` prints and what the eye marks. PL-5 is in `steps.json` as `done`, after PL-1, with `docs/evidence/plan/2026-12-26/PL-5/` as its evidence.

## What changed in PL-1's tests

One line: `expectSelfContained` refused any `<script`; it now refuses `<script src`, because the page has an inline script. Every other PL-1 test is unchanged and passes.

## Limits of this evidence

- **One browser.** Everything was checked in Chrome. Safari was not opened; copying, the remembered look and the map were not tried there.
- **Narrow means 500px.** Chrome's window would not go narrower. At that width every mark is on screen, about 10px across.
- **Motion is shown as figures,** not as film: animation counts and durations read from the page in each setting.
- **Network off is Chrome's emulation,** not the machine's network. The log shows it took effect.
- **The clipboard is the Mac's real one.** The copy checks overwrote it; its text was saved first and put back afterwards. If Muninn was recording, those test lines are in its history.
- **In `aether.log` the filter buttons were pressed by script** (`element.click()`), not by the mouse; the copy buttons were clicked with the mouse and the keys were real key presses. Its first block reports "keysOpen: false" throughout because the check read the wrong property; the corrected reading and `aether-keys.png` are at the end of the log.
- **The start line in Aether was copied from a page written from a copy of the plan** in a temporary directory with PL-5 set back to todo, since no step in the real plan has a prompt and isn't done.
- **PL-5 was still `doing` during `clipboard.log`,** so that it had a start line to copy; the pictures and every other log are from the page after it was marked done.
- **Done dates are the record's or the evidence folder's.** AW-0 shows 2026-12-24 because that is the newest dated folder in `docs/evidence/gate-U/`.

## Bounds

Reads `docs/plan/`, `docs/decisions.md`, `docs/proofs.md`, the goal, prompt and evidence paths `steps.json` names, and `gh issue list`. Installs nothing; no package dependency; no font or anything else from the network. `docs/plan/board.html` is ignored by git. `docs/decisions.md` and `docs/designs/` are unchanged. Nothing was committed.

## Files

- `aether-copy-confirmation.png`
- `aether-copy-start-line.png`
- `aether-filter-applied.png`
- `aether-filter-empty.png`
- `aether-filter-track-and-state.png`
- `aether-keys.png`
- `aether.log`
- `chain.log`
- `check.log`
- `clipboard.log`
- `copy-confirmation.png`
- `disagreement-and-no-github.log`
- `filter-applied.png`
- `filter-empty.png`
- `filters.log`
- `first-screen-aether.png`
- `first-screen-forge.png`
- `first-screen.log`
- `invalid-plans.log`
- `keyboard.log`
- `keys.png`
- `looks.log`
- `motion-after-switch.png`
- `motion-reduced-switch.png`
- `motion.log`
- `narrow-full.png`
- `narrow.png`
- `network-off.log`
- `network-off.png`
- `run.log`
- `single-file.log`
- `step-pointed-chain-lit-aether.png`
- `step-selected-chain-lit-aether.png`
- `step-selected-chain-lit.png`

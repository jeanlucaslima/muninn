# PL-1 — Static board page: evidence (2026-12-26)

The goal is `docs/plan/steps/PL-1-goal.txt`. The command is `swift run muninn-board`; the code is `packages/MuninnBoard/` and `apps/muninn-board/`. Tests are named as they appear in `check.log`, all in `packages/MuninnBoard/Tests/BoardTests.swift`.

| File | Holds |
|---|---|
| `run-before-marking-done.log` | The command on `steps.json` while PL-1 was still `todo` |
| `run.log` | The command on `steps.json` as it stands now (PL-1 done) |
| `board-top.png`, `board-full.png` | The page from `run.log`: as it opens, and whole |
| `board-step-selected.png` | AW-2 selected: two records, a dependency and a dependent |
| `board-step-with-goal-and-prompt.png` | PL-1 selected: its evidence, goal and prompt |
| `network-off.log`, `board-network-off.png` | The page reloaded from disk with Chrome's network off: complete, and requesting only itself. The picture was taken with a step selected and the page scrolled, still offline |
| `offline-browser.log` | The first attempt at the same check; superseded by `network-off.log` |
| `invalid-plans.log` | Five broken plans: the message, exit 1, and no page |
| `disagreement-and-no-github.log` | A copy where `steps.json` contradicts a record and GitHub can't be reached |
| `check.log` | `scripts/check.sh`, exit 0 |

## Conditions

| | Proof |
|---|---|
| A | `run.log`: one command, one file. `network-off.log` and `board-network-off.png`: with Chrome's network off (an outside request fails with `ERR_INTERNET_DISCONNECTED`), the page reloads from disk complete, and its only request is the `file://` page itself; no resources, scripts, stylesheets or images. Tests "Text from the plan is escaped, and the page asks for nothing else" and "The page is written from docs/plan/steps.json as it stands" check the same on the HTML. |
| B | `board-top.png`. Tests "Next is the first ready step of the first active track, in file order", "It opens on Next, with the title, what it gives and the line that starts it", "It says so when the next step has no prompt file, or names one that doesn't exist". `run-before-marking-done.log` is the case with a prompt file (PL-1); `run.log` and `board-top.png` the case without (PL-2). |
| C | `board-full.png`. Tests "Needs you lists undone steps that need the maintainer, ready ones first", "Needs you shows what is needed, ready steps first". |
| D | `board-full.png`. Test "Active tracks show every step and a count; parked tracks are one line that opens". |
| E | `board-full.png`. Test "The why-not sentence names the dependencies that aren't done"; "The page is written from docs/plan/steps.json as it stands" checks every queued step of the real plan has one. |
| F | `board-step-selected.png`, `board-step-with-goal-and-prompt.png`. Test "Selecting a step shows what it comes after, what waits on it, its note, records, goal and prompt". |
| G | Suite "Status comes from the record" (6 tests). `run.log`: 16 issues read from GitHub. `board-step-selected.png`: AW-2 takes its status from issue #16. `disagreement-and-no-github.log`: SF-2 is `done` in the copy, D9 is Open, the page shows the record and marks it. |
| H | `invalid-plans.log`. Suite "Invalid plans stop the command" (12 cases, each also checked for "No page is written"). GitHub unreachable: `disagreement-and-no-github.log`, and test "When GitHub can't be reached, steps.json is used and the page says so". |
| I | `check.log`: the five MuninnBoardTests suites, 27 tests, run with the rest; exit 0. Real records: suite "The repository's own records". |
| J | `run.log`, the four pictures, and the hand check below. |
| K | `AGENTS.md` rows for `docs/plan/` and `apps/muninn-board/`; `docs/plan/README.md` §4; PL-1 in `steps.json` is `done` with this folder as its evidence. |

## The next step, checked by hand

Tracks in `steps.json`, in order: PL (active), AW (active), SF (active), EX, UN, OR (parked). The first active track is PL. Its steps in file order:

- PL-1: `done` (no record named, so `steps.json` decides).
- PL-2: `todo`, depends on PL-1, which is done. Ready.

So the next step is **PL-2**, which is what `run.log` prints. It has no `prompt` field, and the page says no prompt file has been written.

Before PL-1 was marked done it was `todo` with no dependencies, so it was the first ready step of PL: `run-before-marking-done.log` prints PL-1.

## Limits of this evidence

- The network was turned off for the browser page (Chrome's network emulation), not for the whole machine. `network-off.log` shows it took effect: `navigator.onLine` was false and an outside request was refused.
- The pictures were taken in Chrome at 1500×1000. The page was not looked at in Safari, or in a narrow window.
- GitHub being unreachable was produced by running outside a git checkout, not by cutting the network.
- Whether the page answers "what do I do next" is the maintainer's to say.

## Bounds

The command reads `docs/plan/`, `docs/decisions.md`, `docs/proofs.md`, the goal, prompt and evidence paths that `steps.json` names (paths that leave the repository are refused), and `gh issue list`. It adds no package dependency. `docs/plan/board.html` is in `.gitignore`. `docs/decisions.md` and `docs/designs/` are unchanged. Nothing was committed.

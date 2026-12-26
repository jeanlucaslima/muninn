# PL-1 — Static board page: goal

Done when every condition below is proven. A proof is a command and its output, or a test by name, recorded in `docs/evidence/plan/<date>/`.

**A. One command, one file, no server.** One documented command reads the plan and writes a single HTML file. Opened from disk with the network off, the page is complete: no requests, no server, no build step.

**B. Next.** The page opens on one step: the first ready step of the first active track, in file order (`docs/plan/README.md` §3). It shows the title, what the step gives, and the line that starts it. When the step has no prompt file yet, the page says so.

**C. Needs you.** One list of every step that isn't done and has `needs_you`, or whose kind is `decision` or `human`, with what is needed. Ready ones come first.

**D. Tracks.** Active tracks show every step with its state: done, ready, queued, waiting on you, decision, extra mile. Each shows how many of its steps are done. Parked tracks show one line with their counts, and can be opened.

**E. Why not.** Every queued step says in one sentence why it can't start: which steps it comes after, or what it needs.

**F. Step detail.** Selecting a step shows its dependencies and what depends on it, its note, its references, and its goal and prompt when those files exist.

**G. Derived status.** For a step whose `refs` names a decision, its status comes from `docs/decisions.md`; for a proof, from the register in `docs/proofs.md`; for an issue, from GitHub when it can be reached. When `steps.json` disagrees with that record, the page shows the record and marks the disagreement.

**H. It never guesses.** A missing or invalid `steps.json`, an unknown dependency, a duplicate id or a cycle stops the command with a message naming the problem, and no page is written. When GitHub can't be reached, the page is still written and says the issues couldn't be read.

**I. Tests.** Tests cover: which steps are ready, the next step, the why-not sentence, the invalid cases in H, and reading statuses from the real `docs/decisions.md` and `docs/proofs.md`. They run as part of `scripts/check.sh`, which passes.

**J. Run on the real plan.** The command is run on `docs/plan/steps.json` as it stands. Its output and a picture of the page are kept as evidence. The next step it names is checked by hand against the file.

**K. Findable.** `AGENTS.md` "Where things live" has a row for `docs/plan/` and one for the command. `docs/plan/README.md` says how to run it. `steps.json` marks PL-1 done with its evidence path.

## Bounds

- Reads only files in this repository and `gh issue list`. It never reads or opens anything under `~/Library/Application Support/Muninn/`.
- Adds no package dependency (AGENTS.md rule 7) and installs nothing.
- The generated page is not committed.

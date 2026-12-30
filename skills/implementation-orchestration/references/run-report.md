# Run record (phase-landing.md §Closeout)

From the repo, `bin/run-report.sh <run-id> <owner/repo> RUN_DIR/ledger.md
>RUN_DIR/run-report.md` writes the whole record from the run's files. Never
fill it in by hand: a wrong cell means a missing `status-set.sh` call, so fix
that and run it again. Record as it happens:

- on each agent: `node`, `role`, `transport` (`direct`, `headless`,
  `native`, `delegate`), and `pin`;
- on each node: `findings`, what review caught and who caught it
  (`vendor-a 2, vendor-b 1, both 1`), and `landing`: the mode, the
  authorization, and a flag's enable and disable commands. Fix rounds are
  counted from its moves into `fix`;
- in the ledger: any worktree kept on purpose, and why.

**Add prose only when something went wrong:** a defect that reached the
trunk, work killed or reverted, a gate or reviewer that misled you, a rule in
these skills that cost a round-trip. Append `## What went wrong`: what
happened, the cause, and the change that prevents it. If it belongs
in a skill, environment.md, a trust profile, or a checklist, make it or open its
PR before closing; park a product change.

**The closing message to the human** says what landed, with PR links, "parked
N ideas" if any, and the record's path. No highlights, next steps, or
questions.

# Run record (phase-landing.md §Closeout)

`bin/run-report.sh <run-id> <owner/repo> RUN_DIR/ledger.md
>RUN_DIR/run-report.md` writes the whole record from the run's own files:
PRs by run marker, nodes with fix rounds and elapsed time, agents with
transport and pin, gate time, and what teardown left behind. Do not
rewrite it or fill it in by hand; a wrong cell means a missing
`status-set.sh` transition, so fix that and run it again.

What the script cannot know goes into status.json as it happens:

- each agent row carries `node`, `role`, `transport` (`direct`,
  `headless`, `native`, `delegate`) and `pin`; headless reviewers get a
  row too;
- a node's `findings` holds what review caught and by whom, in a few words
  (`vendor-a 2, vendor-b 1, both 1`); fix rounds are counted from its
  transitions into `fix`;
- a node's `landing` holds the mode, the authorization relied on, and a
  flag's enable and disable commands;
- a worktree kept on purpose, and why, is a ledger line.

**Write prose only when something went wrong:** a defect that reached the
trunk, work killed or reverted, a gate or reviewer that misled the run, a
rule in these skills that cost a round-trip. Append a `## What went wrong`
section: what happened, the cause, the change that would prevent it. If
the change belongs in a skill, `environment.md`, a trust profile or the
repo's checklists, make it or open its PR before closing; a lesson that
stays in the record is lost.

**The closing chat message is not the record.** It says what landed (PR
links), "parked N ideas" when N > 0, and the record's path. No
highlights, next steps, or questions.

---
name: independent-review
description: >-
  The review phase of implementation-orchestration: before committing a diff
  past the light lane, or on any done-report, re-run the gates, inventory
  and triage the diff, read the risk ranges, mutation-check new tests, and
  run fix rounds. The reviewer is never the author and starts from a fresh
  context.
---

# Independent review

**Whoever wrote the diff does not review it, and the reviewer does not see
the author's reasoning.** If you wrote it, that means a fresh reviewer, not a
fork of your session. Verdicts are always yours; reading and running can be
delegated.

Helpers are in `${CLAUDE_SKILL_DIR}/bin/`, and each header is the contract.
Per-repo policy is in `references/review-checklists.md`, per-agent experience
in `references/agent-trust-profiles.md`.

## Order of work

1. **Check the report's facts.** Exit codes, `not run` lines, that every named
   log exists and is not empty, that the files match the inventory. A missing
   log or an unexplained `not run` is a failed gate.
2. **Rerun the gates yourself:** `run-gates.sh <worktree> "NAME:COMMAND" …`.
   Set `RUN_GATES_RECORD=<run folder>/gates.tsv` so the record shows where the
   time went. Your rerun is the acceptance. Green is necessary, not enough:
   look for hardcoded expected values, weakened assertions, and bypassed
   requirements.
3. **Inventory:** `review-inventory.sh <worktree> <base>` lists everything
   changed since the base, untracked files included. A plain working-tree
   diff is not the inventory.
4. **Triage** by someone who did not write it: *"Classify every path in
   `<inventory file>` against base `<sha>` as mechanical, routine, or
   risk-bearing (auth, data, contracts, concurrency). Write to `<triage file>`
   one line per file (`<file> <tier> <reason>`), and for risk-bearing files
   one line per range in new-side line numbers (`<file>:<start>-<end> risk
   <reason>`, or `<file>:all` for a deletion, rename, mode or binary change).
   Edit nothing."* A headless reviewer cannot write files or run git: have it
   print the triage as its answer, and give it the diff as a file. Match it to the inventory path by path, not by count.
5. **Read every risk range line by line:** `diff-hunks.sh <worktree> <base>
   <file> <start>-<end>|all`. Spot-check the routine files. Accept the
   mechanical ones on green gates, a clean type-check, and the sweep. Triage
   may raise a file's tier, never lower one you would call risky.
6. **Mutation-check every new test** that pins something: break the code and
   see the test fail. If it does not, find out what really holds the
   invariant.
7. **Run the repo's checklists** on a reviewer, never on the implementer
   (§Checklists).

Run steps 4 and 7 on a settled tree: pause reviewers during a fix round, then
start new ones that are told what changed. For several risk surfaces, use one
reviewer each. With three or more reports, have a cheap fresh reviewer merge
them into one list with sources, keeping every disagreement.

## Who reviews

- **Checks with an exit code** need no reviewer.
- **Routine diffs:** a fast reviewer from any vendor, headless or a native
  subagent.
- **Risk surfaces** (implementation-orchestration §Routing): your own
  line-by-line read, **and** a reviewer from a different vendor than the
  author when a wrong "clean" would be expensive. If none is available, use
  another model family, or the same model with a fresh context, and record
  which. A same-vendor "no findings" here is weak evidence.
- **UI, visual, and accessibility judgment:** delegates collect the evidence
  (screenshots, recordings); you or one named judge give the verdict. Your
  own UI check runs on a local build. Request a preview deployment only as
  the repo's rules allow; where they reserve it for the human, never.
- Record per node who reviewed, which model, and what it was given.

## Briefing a reviewer

By path, one file, containing:

- the role, leaf rule, and read limits from `delegation-briefs` §Reviewers and
  scouts;
- the tree, the base SHA, and what to read. A headless reviewer may have no
  shell, so give it the diff as a file;
- for a spec review, the accepted plan and its amendments;
- never the implementer's report, pane, or self-assessment;
- *"Report only actionable findings with file:line, or 'no findings'. Do NOT
  edit anything, even if a checklist tells its reader to auto-fix."*

Ask for demonstrations. "Not sure this always mounts" is the most useful thing
a reviewer says: settle it by reading the source or making it fail. After a
fix round, start a new reviewer that gets the earlier report.

## Checklists

`references/review-checklists.md` maps each repo to its checklists, escalation
domains, and verification matrix. For an unmapped repo, look for them and add
an entry. Brief: *"Read `<doc>` and apply it to the changes in `<worktree>`
(`git -C <worktree> diff <base>` plus untracked files; the tree is dirty on
purpose)."* For a headless reviewer, name the diff file instead of the command.
Rerun the affected ones after each fix round. A security or auth
checklist, or a "no findings" on such a diff, also gets your own read or the
stronger reviewer the entry names.

## Fix rounds

Send the first relevant error verbatim, what must not change (no weakened
proof, no touched baseline, no unsafe cast), and the rerun you expect. First
ask whether the flagged thing should exist at all. If a fix changed a pinned
test, send it back with the test restored.

## Plan drift

If an accepted change contradicts the repo's plan or ADR, amend that document
in the same PR.

## Review threads

Reply to every addressed comment with the fix commit, then resolve it. Resolve
only what is fixed or shown to be wrong, and say which. Leave deferred ones
open.

`resolve-thread.sh <owner/repo> <pr> <comment-id> $'Fixed in <sha>: <one line>.\n\n🤖 Agent: <harness> (<model>)'`

`--no-resolve` replies only. The signature is required, because the comment is
posted from the human's account.

## Heavy runs take a lock

A full gate run, and anything that needs the real display or input, takes a
machine-wide lock: `RUN_GATES_LOCK=heavy` on `run-gates.sh`, or
`heavy,desktop`, in that order, when it drives the desktop. For anything else
use `with-lock.sh <name> -- <command>`. Name the same lock in the implementer's
brief. The checklist entry says which gates are heavy.

`run-gates.sh` holds a lock for at most an hour (`WITH_LOCK_MAX_HOLD`), then
stops the command and exits 124. `with-lock.sh` has no limit unless you pass
`--max-hold <seconds>`, so pass it.
`with-lock.sh --status <name>` shows the holder. A `STALE` holder is a question
for its owner. Never delete lock files.

## Record

On the node: `findings` by reviewer and the fix rounds. In
`agent-trust-profiles.md`: what you saw an agent do well or badly, never what
its vendor claims. A new agent starts at zero.

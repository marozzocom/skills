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

Verdicts never move: gates, security semantics, design conformance, and
adjudication stay with you. Everything else about review is I/O you may
delegate. The one rule above all others: **whoever wrote the diff does not
review it, and the reviewer does not share the author's context.** When
you implemented directly, that means a fresh reviewer that has not seen
your reasoning, not a fork of your session.

Helpers are at `${CLAUDE_SKILL_DIR}/bin/`; each header comment is its
contract. Per-repo policy lives in `references/review-checklists.md`;
per-agent calibration in `references/agent-trust-profiles.md` (both
local, created from the templates beside them).

## Who reviews — pick the reviewer, then the transport

- **The author never reviews.** Not the implementer, not a fork of your
  own context if you implemented. Fresh eyes are the point: a reviewer
  starts from an empty context, with the author's reasoning withheld.
- **The role picks the model, not the rank.** Each role gets the model its
  job needs; an overseer may direct a stronger implementer or reviewer,
  and nothing about the hierarchy requires a different model.
- **Deterministic checks need no reviewer:** the verdict is the exit code.
- **Routine diffs:** a fast reviewer of any family, briefed by path with a
  read fence (below). A native subagent is the cheapest transport; a
  pane-hosted CLI when the environment pins one or the human asked.
- **Risk-bearing surfaces** (the spine §Routing risk-surface list:
  auth, permissions, data integrity, concurrency, money, and the
  rest): your own line-by-line read, **and** where a
  confidently wrong "clean" is the expensive failure, a reviewer from a
  **different vendor** than the diff's author whenever one is available —
  different training decorrelates blind spots, so its read is the more
  useful one. When none is, a different model family or the same model
  with a fresh context is acceptable, and the record says which.
  Independence is measured against the author of the diff, not the
  orchestrator. A same-vendor "no findings" on these surfaces is weaker
  evidence than a cross-vendor one: your own line-by-line read carries
  more of the weight.
- **Light-lane changes** (spine §Routing) take no skill run: the repo's
  gates, your own read of the diff, and a mutation check on any new test.
  Everything past that lane gets a reviewer that is not its author.
- Record per node in the ledger or notes: who reviewed, which vendor and model,
  what they were fenced to. "Who verified this?" must always be
  answerable.

## Verification ownership — the verdict decides the runner

- **Deterministic checks** (tests, type-check, lint, gate runners): the
  runner is interchangeable, so run them twice. The implementer runs them
  in its own loop; you re-run at the gate via
  `${CLAUDE_SKILL_DIR}/bin/run-gates.sh <worktree> "NAME:COMMAND" ...`,
  and that re-run is the acceptance. Each verdict line carries the
  gate's seconds; set `RUN_GATES_RECORD=<run folder>/gates.tsv` on your
  re-runs so the run report shows where gate time went. Green is necessary, not sufficient:
  never let "tests pass" clear work that hardcoded an expected value,
  weakened an assertion, or bypassed a requirement — spot-check the diff
  for exactly that.
- **Heavy runs queue.** A full gate run, and anything that needs the
  real display or input, takes a machine-wide lock so sessions and
  agents do not run them at once: `RUN_GATES_LOCK=heavy` on
  `run-gates.sh` (`heavy,desktop` when a gate drives the desktop, always
  in that order), or `bin/with-lock.sh <name> -- <command>` for anything
  else. Waiting is reported apart from gate time. Record which of a
  repo's gates are heavy in its `references/review-checklists.md` entry,
  and name the same lock in a brief's verification floor so implementers
  queue too.
- **A lock is never held forever.** `run-gates.sh` holds its locks at most
  `WITH_LOCK_MAX_HOLD` seconds (default 3600; `0` disables); for
  `with-lock.sh` pass `--max-hold <seconds>`. The deadline is absolute and
  inherited by nested locks, so nesting never resets it. At the deadline
  the holder's own supervisor terminates the whole command (TERM, then
  KILL after `WITH_LOCK_KILL_GRACE`, default 5 seconds) before the lock
  is released, and the run exits 124 with its usual last lines. When
  `desktop` suites need longer to close windows, set the grace on the
  outermost call (`RUN_GATES_LOCK=heavy,desktop WITH_LOCK_KILL_GRACE=30`):
  an inner lock always clamps its KILL to before its outer holder's, so a
  larger grace given only to an inner lock is cut short. A
  waiter's message shows the holder's age and whether it is idle
  (`STALE`) or waiting on another lock; `bin/with-lock.sh --status <name>`
  prints the same as one line. Treat a stale holder as a question for
  whoever owns it, never as a reason to delete lock files.
- **A test written in the same run gets no verdict from its own exit
  code.** For any test that pins something (a default, an invariant, a
  regression guard): mutate the implementation and confirm the test
  fails — the only evidence it is load-bearing. When it does not fail,
  ask which layer actually holds the invariant.
- **Judgment checks** (UI, visual QA, semantic review, a11y beyond scans)
  split three ways: the **standard** is written and centralized; the
  **evidence** is delegable (screenshots, preview URLs, recordings); the
  **verdict** is yours or one named judge per domain. Delegates produce
  evidence, never clearance.
- **Report facts are checked, not read.** Before judging a done-report,
  confirm its deterministic facts directly: each check's exit status and
  `not run` lines, that every cited log exists and is non-empty, that
  the files-changed list matches the inventory. A missing log or an
  unexplained `not run` is a red gate, whatever the narrative says.

## Tiered review — you keep judgment, delegate I/O

Every diff is triaged; risk-bearing code you read line-by-line;
mechanical code passes on tooling plus a delegated sweep.

1. **Inventory.** The review snapshot is everything changed since the
   task's base SHA — committed, staged, unstaged, untracked:
   `${CLAUDE_SKILL_DIR}/bin/review-inventory.sh <worktree> <base>`. A bare
   working-tree diff is never the inventory.
2. **Triage** by a reviewer who did not write the diff: *"Classify every
   path in `<inventory file>` against base `<sha>` — mechanical
   (rename/generated/lockfile/snapshot), routine, or risk-bearing (auth,
   data, contracts, concurrency). Write to `<triage file>` one line per
   file (`<file> <tier> <one-line reason>`); for a risk-bearing file add
   one line per risk range in NEW-side line numbers
   (`<file>:<start>-<end> risk <reason>`); use `<file>:all` for a
   deletion, rename, mode or binary change. Edit nothing."* Reconcile the
   manifest against the inventory **by path identity**, never by count.
3. **Deep-read the risk ranges** via
   `${CLAUDE_SKILL_DIR}/bin/diff-hunks.sh <worktree> <base> <file>
   <start>-<end>|all` (exits 3, never silently, when a range selects
   nothing). Spot-check the routine set; accept the mechanical set on
   gates green plus type-check green plus a clean sweep. Never a bare
   `git diff` once the manifest exists.
4. **Asymmetry, non-negotiable:** triage and any classifier may
   *escalate* a hunk to your read, never demote one you would call risky.

Triage lands before your deep read; routing your attention is its whole
purpose. Checklist and aspect passes run on a **settled** tree — park
reviewers during fix rounds and re-brief with what changed. Where the
frame names several risk surfaces, fan one read-only reviewer per
surface. Three or more reviewer reports on one tree → a cheap fresh
reviewer merges them into one deduplicated, source-cited list keeping
every dissent; you adjudicate the merged list.

## Reviewer briefs — by path, read-fenced, write-forbidden

Brief every reviewer by path to a file, never inline past a few lines.
Every reviewer brief carries:

- the tree, the base SHA, and the files or checklist it is to read —
  **never** the implementer's report, pane, transcript, or
  self-assessment, so the verdict is its own;
- *"Report only actionable findings with file:line, or 'no findings'.
  Do NOT edit anything, even if a checklist tells its reader to
  auto-fix."* The reviewer is read-only in a tree it does not own; fixes
  route to the implementer or to you — never two writers in one tree;
- for a spec reviewer, the accepted task or plan and its amendments,
  named by you. Independence is kept by withholding the implementer's
  self-assessment, not the requirement being checked.

Ask for demonstrations, not opinions: a hedge ("not sure this always
mounts after the cache is warm") is an unsettled claim and the
highest-yield thing a reviewer says. Settle it by reading the installed
source or making it fail.

## Checklists — centralized with you, run on a reviewer

Implementers never run the repo's review skills or checklists; one
centralized reviewer configuration gates every implementer consistently.
Repo → checklist map, escalation domains, and the verification matrix:
`references/review-checklists.md`; for an unmapped repo, discover (rules
file, skill directories) and add an entry. Brief the reviewer per
checklist (batch small ones): *"Read `<doc>` and apply it as a review
checklist to the changes in `<worktree>` (`git -C <worktree> diff
<base>` plus untracked files — the tree is intentionally dirty)."*
Re-run affected checklists after each fix round.

Security and authorization checklists — and "no findings" on any diff
touching auth or permissions — get your own read or the stronger,
different-vendor reviewer the repo's entry names.

## Plan drift — write it back

Accepted drift that changes what the repo's plan or ADR says is amended in
that document before the milestone lands, in the same PR as the code;
otherwise the next spec review reads a plan the merged diff contradicts.

## Fix rounds

Send back constraints, not just symptoms: the gate's first relevant error
verbatim, what must NOT change (don't weaken a proof, touch baselines,
cast unsafely), and the re-run in the standard report shape (verdict line
plus log path). When a gate flags something, first ask whether the
flagged thing should exist at all — "make the gate pass" is the wrong
instruction when "delete it" is available. A fix that touched a pinned
test has shown only that the test now agrees with the code; send it back
with the test restored.

## Review threads — close the loop yourself

Every addressed comment gets a reply naming the fix commit, then gets
resolved; addressed-but-unresolved reads as unhandled. Resolve only what
was fixed or verified wrong (say which); leave explicitly deferred items
open. `${CLAUDE_SKILL_DIR}/bin/resolve-thread.sh <owner/repo> <pr>
<comment-id> $'Fixed in <sha>: <one line>.\n\n🤖 Agent: <harness> (<model>)'`;
`--no-resolve` to reply and leave open. Sign every comment that way: it is
posted from the human's account, and unsigned it reads as the human's own
words. The script refuses an unsigned message.

## Preview deployments

Ask for one only as the repo's rules allow; where they reserve it for the
human (a budgeted label, for example), never request it yourself. Your own
UI verification runs against a local build, not a preview.

## External review bot — final pass, sparingly

Usage-billed escalation, never a pipeline stage. At most once per PR,
after the checklist pass and your tiered review are clean, and only if
one holds: the diff touches auth/payments/data deletion or
migration/infra; residual uncertainty you can name; or you and the
reviewer disagree and the code didn't settle it. Routine PRs never
qualify. Verify every finding against the code — bot confidence is not
evidence — route real fixes, close threads. Re-trigger only when a fix
round materially changed risk-bearing code.

## Record

Per node, for the run report: reviewer families, findings by family
(and how many the implementer's own family also raised), fix rounds,
mutation checks run, what you deep-read. Trust earned or lost by a
delegate goes into `references/agent-trust-profiles.md` — verified
behavior only, never vendor claims; a new agent kind starts at zero.

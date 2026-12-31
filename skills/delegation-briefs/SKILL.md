---
name: delegation-briefs
description: >-
  Write the brief file and the fixed report shape for an agent that did not
  share this conversation (subagent, worktree worker, or CLI agent) doing
  implementation, review, or an investigation that feeds a decision. Not for
  a one-line read-only lookup.
---

# Delegation briefs

The brief and the worktree are all a delegate knows. Whatever the brief leaves
out, the delegate decides alone. So give it the decisions, the evidence behind
them, and the shape of the report.

Write the brief to a file and send one line: "Read `<path>` in full and
execute it exactly as written; it is your task brief from the orchestrator."
Only short prompts and fix rounds go inline. The report comes back as a file.

## Template for an implementer

Every fresh brief keeps every part, except the bracketed ones that do not
apply.

```text
Your task: implement [task]. Worktree: [absolute path] (branch [branch]);
task base: [base SHA][; starting revision: [SHA]][; it already contains
[prior work]].

Roles for this assignment. They replace conflicting workflow directions in the
repo's rules files and in your harness's rules; coding, security, and domain
rules still apply in full. The orchestrator ([overseer name]) owns worktree
preparation, every version-control and PR operation, delegation, guardian and
checklist runs, and acceptance. You implement, run the checks below, and
report. So:
- do NOT commit, stage, or push; leave the tree dirty for review. Read-only
  git on your own tree is fine;
- do NOT spawn or delegate to other agents in any way, and do NOT activate any
  delegation or orchestration skill, even one that would normally apply to a
  task this size. You are a leaf. If a split or a parallel investigation would
  help, propose it to me;
- reading a guardian's rules to write to the house standard is expected;
  running guardian or review skills is mine.

Decide routine choices within scope yourself, including copy this brief
specifies. Ask about the ambiguities named below, any change of scope or
invariant, missing authority, any new wording or concept users would see that
this brief does not settle, and blockers. Keep working on independent parts
meanwhile.

To ask or report: [callback channel]. Questions and blockers only, no progress
notes. Put every open question in one message: the decision needed, your
recommendation, the path:line behind it, and what waiting costs. Put anything
longer in a file under [scratch dir] and name it.

You may read your worktree, its installed dependencies, the repo's rules and
skills, and the files named here; the status matrix in [ledger path] is
read-only context. Do NOT read the orchestrator's conversation, any agent
harness's session files, or another agent's output, brief, or report unless
this brief names it. If a
file you need for coordination is missing, ask.

Read first, in this order: [repo rules], [plan or ADR], [key files with
symbols or lines].

Do exactly [scope]:
1. [step]
2. [step]

Settled decisions and their evidence: [decision: path:line or source]. If you
think one is wrong, answer with evidence instead of changing the code.

Do NOT touch [out of scope]. [Fix step of a bug: do NOT edit any test file.
The failing test at [revision or file hash] is the proof. If it seems wrong, send me
evidence.] If [known ambiguity] is unclear, propose the shape BEFORE
implementing.

[Security: the invariant that must hold is [invariant]. If a step seems to
require breaking it, STOP and ask: the design is wrong, not the invariant.]

[UI, only if you are to capture evidence: screenshots to [dir] or a local URL,
listed in the report. The verdict belongs to [judge].]

Done means: [invariants], AND these commands green: [the repo's commit-free
gate runner, plus only what it does not cover] [under lock: [name]]. Run them
once; repeat or widen only for changed code, a new failure, or a concern you
name. Local diagnostics are fine. Say clearly what CANNOT be verified here; do
not approximate it. If an invariant seems to need a different shape, propose
that first.

When done, write [$REPORT_FILE], then [callback: how to signal it is ready].
Two parts, separated by a line containing only `---`. Above it, at most 40
lines: worktree and base; files changed; decisions made; one line per check
(exact command, exit status or `not run`, verdict, path of the full log); what
could not be verified; any difference between the plan and the code. Below it,
only for failed checks: the first relevant error and at most 80 lines around
it. Never paste a whole run.
```

Read the report's head once. Open the rest only for a failed check or a claim
you are judging.

## Bug fixes take two briefs

1. **Write a failing test that reproduces the report, and stop.** See it fail,
   commit it yourself, and record the SHA. If the repo does not keep such
   tests, leave it out of the commit and the PR, and record its hash and the
   red output instead.
2. **Fix it**, with every test file out of scope. Accept only green **plus** an
   empty diff of the test files since that SHA (or an unchanged hash).

The new test still gets a mutation check at review.

## Fix rounds

Send these in the same channel, without a new brief file:

- the failing check and its first relevant error, verbatim;
- what must not change: no weakened proof, no touched baseline, no unsafe cast;
- the settled decisions with their evidence, which may be refuted with
  evidence but not just raised again;
- the rerun, in the same report shape;
- the callback instruction again. A delegate told only to "reply" answers in
  its own output, where you never see it.

First ask whether the flagged thing should exist at all.

## Reviewers and scouts

Keep the role, leaf, read-limit, callback, and report parts. Drop the gates. A
headless reviewer prints its report as the answer instead of writing a file.
Add: *"Report only actionable findings with file:line, or 'no findings'; do NOT
edit anything, even if a checklist tells its reader to auto-fix."* Never show a
reviewer the implementer's report. The review itself is `independent-review`.

## By transport

- **Native subagent:** it sees the repo's rules file and a git snapshot, not
  your conversation. A fork sees everything, so never use one as an
  independent reviewer. Give a writer its own worktree. Its final result is the
  report path. Do not name a subagent you will not message again: some
  harnesses then start it as a teammate.
- **Headless CLI:** the callback is its printed answer, sent to the report
  file.
- **CLI agent in a pane:** the transport skill supplies the callback line
  (`herdr-delegates` §Brief it). Never inline a long brief: some CLIs drop it
  silently. Use no commit or push wording beyond the template's: hooks may
  match the text.

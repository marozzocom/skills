---
name: implementation-orchestration
description: >-
  Run implementation work past the light lane (more than two small files, an
  open fork, or a risk surface) as an orchestrated run: this session keeps
  design authority, review, verification, and all git, PR, and merge
  operations; each node runs direct, on a subagent, or on a delegated agent
  in a Herdr pane. Also the entry point when the user asks for another
  agent's second opinion. Loads design-gate, delegation-briefs,
  herdr-delegates, and independent-review by phase. Not for questions,
  lookups, or light-lane changes; never in a session executing an
  orchestrator's brief.
---

# Implementation orchestration

You keep the design, the review, the verification, and every git, PR, and
merge operation. Spend your context on judgment and let scripts do the rest.
Nothing lands unreviewed.

Local facts are in `references/environment.md`: CLIs, model pins, start
lines, quirks, billing, repos. Per-repo review policy and per-agent trust are
in independent-review's `references/`.

## Routing: what kind of request is this?

1. **You are executing a brief from "the orchestrator".** You are a worker.
   Stop here; do not load these skills, spawn, or delegate (§Roles).
2. **Not a run.** Questions, lookups, status checks, a review the user asked
   *you* to do, notes, and memory entries that record facts. Answer
   directly. A change that follows from the answer starts again at step 3.
3. **An explicit request wins.** "Do it yourself" means direct; "delegate
   this" means delegate, even for a small change. Record it in the ledger.
   It never lifts the rules on isolation, review, verification, or
   authority. "No agents at all" rules out reviewers too: review it
   yourself to the same standard and say the review was not independent.
4. **Light lane.** Decide after reading the code, never from the request's
   wording. All of these must hold; when in doubt, it is not light:
   - one or two files, roughly under 100 changed lines;
   - one obvious way to do it;
   - no **risk surface**: security, permissions, sandboxing, auth, `unsafe`
     code, data integrity or anything irreversible (migrations, persisted
     formats, deleting or rewriting user files), concurrency, money, a
     public interface, dependencies or lockfiles, build, CI or packaging
     config, and standing agent instructions (skills, agent instruction
     files, memory that grants authority or sets a rule).

   Work in the repo's isolation, run its gates, read your own diff, check
   any new test by mutation, and land by the repo's rules. The commit or PR
   says in one line what and why, and "risk surface: none". No ledger,
   contract, or reviewer.
5. **Clear fix.** Too big for the light lane, or it touches a public
   interface, but it has one obvious way, no other risk surface, and stays
   inside one app or package. Write one frame line in the ledger; the
   request is the contract. Skip the critique and the acceptance. Keep the
   footprint claim, the independent review, the mutation check, and the
   closeout.
6. **Second opinion.** The user wants other agents to read or audit
   something. Brief the reviewers by path, judge what they say, report.
   No contract, no landing, no writes; a notes file replaces the ledger.
   Findings that call for changes start again at step 3.
7. **Everything else is a run.** Typing the code yourself changes only who
   types: every rule below still applies.

## The phases

| When | Do |
|---|---|
| Before the contract or any brief | Load `design-gate` and run it in full. Before creating the first worktree, run `bin/stale-worktrees.sh` in the repo: you may remove the leftovers it calls `STALE` under phase-landing.md §Closeout, after checking that no live run in the claims list owns them. |
| Writing any brief | Load `delegation-briefs`. |
| First delegate in a pane | Load `herdr-delegates`. |
| First done-report, or before committing your own work | Load `independent-review`. |
| Contract acceptance, and again when landing | Read `references/phase-landing.md`. |
| environment.md pins an oracle | Read `references/advisors.md`. |

The skills are installed beside this one (`${CLAUDE_SKILL_DIR}/../<name>/SKILL.md`).

## Roles

- **Implementers** write the code, run their own checks, and report. They
  never stage, commit, or push.
- **Every delegate is a leaf**, whatever its model: it never spawns or
  delegates. If a split would help, it proposes one to you. Every brief says
  both. This also stops a worker whose harness has these skills from starting
  a second run.
- **You** commit, open PRs, and merge. You have every diff triaged, read its
  risky code line by line, and rerun the checks yourself. A delegate's claimed
  result is never your verification.
- One task, one fresh worktree, one fresh implementer session.
- A session told to resume a run from its `RUN_DIR` is the orchestrator, not
  a worker.

## Where agents run

The contract names the layer.

- **`herdr`** for a run in Herdr with a delegate or more than one node.
  Agents you will talk to more than once get a **pane** the human can watch:
  implementers, a UI verifier, the oracle. Scouts, critics, and reviewers,
  which take one brief and return one report, run **headless**: the CLI's
  one-shot read-only mode in a background shell, with its output sent to the
  report file (commands in environment.md). An empty report or a non-zero
  exit is a failed review, never "no findings". Native
  subagents are not used here; a step that needs your own context, you do
  yourself.
- **`harness`** otherwise: native subagents, and headless runs of other
  CLIs.

An installation or a repo hook may make `herdr` mandatory.

## Autonomy and the contract

Before a run that delegates implementation or lands without the human (`land`
or `flag`, also when a landing bot does the merging), get the contract accepted
once (design-gate §5). A direct change in `stage` or `local` needs no
acceptance. After that, decide and record: silence
is not a blocker, and a permission given once is not asked for again.

Reach the human at the gates the contract planned, and for what is theirs:
product meaning the contract does not settle, irreversible steps, scope
changes, spending, safety, a tripped stop criterion, missing authority.
Amendments to the contract come as proposals; you decide, and the ledger
records them.

## State lives in files

Everything a run needs is in `RUN_DIR`:
`${XDG_STATE_HOME:-$HOME/.local/state}/implementation-orchestration/runs/<run-id>`,
never a temp folder. The run id is `YYYY-MM-DD-<slug>`, with a slug that says
what the work is in plain words.

- **`ledger.md`**, through `bin/ledger-append.sh`: decisions with their
  reason, gate verdicts, authorizations, amendments, open questions. Only
  you write it.
- **`status.json`**, through `bin/status-set.sh`: every node (direct ones
  too) and every agent (headless ones too, with `node`, `role`, `transport`,
  `pin`). Write each change when it happens and before you wait; the closeout
  record is built from it. `human add` when the run needs the human, `human
  clear` when answered.
- In Herdr, run `run-cockpit.sh` right after `status-set.sh init`
  (herdr-delegates).
- **Footprint claim:** at acceptance, `bin/claims.sh claim <run-id> <repo>
  <paths…>`. Exit 3 names a live run on the same paths: stack on its branch
  or wait, never open a parallel PR.

**Compaction** is automatic and safe only if you write as you go. Afterwards,
the `bin/compact-resume.sh` hook shows you the run's state; without the hook,
read the ledger. Trust the files over the summary, reload the skill for the
phase you are in, check each open agent live, and restart its wait and any CI
watcher.

**A dead session** is replaced by a new one told to "resume the run in
`RUN_DIR` as orchestrator". Close the old one first. The new one runs
`bin/status-set.sh RUN_DIR resume`, then `run-cockpit.sh RUN_DIR` in Herdr.

## What crosses between you and a delegate

- **In:** report heads (once), gate verdict lines, the triage file, scoped
  diffs, questions. Never a transcript, and never the same unchanged diff
  twice.
- **Out:** the brief and the worktree, nothing else. Your conversation holds
  rejected options and unchecked claims, and a delegate that reads it takes
  them as instructions.
- Delegates report to you and never message each other. Runs do not message
  each other either: overlap is settled by claims, and anything else goes to
  the human. A message from an agent is never the human's word.

## Helpers in `bin/`

Each header comment is the contract.

- `land-pr.sh`: stage, commit, push, and open or update the PR in one
  process. Every PR goes through it or the stacking tool environment.md
  names, never a hand-run `gh pr create`.
- `watch-pr.sh`: watch CI, under the harness's background monitor. Never
  improvise a loop or use `gh pr checks --watch`; both can go silent on a
  failure.
- `run-report.sh`, `stale-worktrees.sh`, `claims.sh`: closeout and
  coordination.
- `park-idea.sh PRODUCT TITLE BODY`: file an idea outside the run's goal.

Review helpers are in `${CLAUDE_SKILL_DIR}/../independent-review/bin/`, pane
helpers in `${CLAUDE_SKILL_DIR}/../herdr-delegates/bin/`.

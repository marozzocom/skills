---
name: design-gate
description: >-
  The design phase of implementation-orchestration, loaded by the spine
  before any code or brief: recon, cited frame, independent critique,
  contract, per-node transport and effort. Use alone only to frame a plan or
  ADR.
---

# Design gate

Nothing downstream corrects a wrong frame: an agent that decides a fork alone
builds its own answer faithfully, and every gate goes green. So write the
frame down, cite it, and have someone else critique it before anyone builds.

Size this to the open questions. A light-lane change never gets here. A clear
fix needs one frame line, no critique, and no acceptance (both:
implementation-orchestration §Routing). If this pass takes longer than the
change, the change was bigger than it looked.

## 1. Recon

Read the code the change touches **and the code it depends on**, yourself or
through read-only scouts. Decide nothing before that.

Always have someone read the dependency's source or types: what it
guarantees, how it normalises and removes, which hooks it offers, whether it
already solves this. Search for the underlying API, not only the framework
hook around it. A frame built on an assumed library contract passes every
gate, because the reviewer shares the assumption.

## 2. The frame

Write in the ledger or notes:

- the task, in one or two sentences;
- each decision **with the `file:line` that supports it**. Without one it is
  still a question, for a scout, a reviewer, or the human;
- the options you rejected, and why;
- what is out of scope, and why.

Take cheap, reversible steps before expensive, irreversible ones, and keep an
alternative open until written evidence closes it.

## 3. Critique by someone else

Give the frame to a reviewer who has not seen your reasoning, and ask: *"Which
of these decisions is wrong or under-considered, and what did I not
consider?"* Use one reviewer per open question. For a trivial frame, reread it
against the code yourself. Run the repo's plan-review skill if it has one.
Settle every doubt with evidence, and record each finding and what you did
about it.

## 4. Shape: gates and stop criteria

Fan out a layer, stop at a gate, judge it, then brief the next layer.

- **At a gate, replan or stop.** Write the next layer's briefs after judging
  this one.
- **Each gate lands something reviewable in one sitting:** a merged PR or an
  integration-branch commit, never a pile of dirty worktrees.
- **Go deep, not wide.** Two or three writers at a time is the limit, because
  every review goes through you, and they need separate files. Read-only
  agents are cheap.
- **Stop criteria are observable:** "if the migration touches more than N call
  sites, stop and report".
- Work that cannot be cut into landable gates is a multi-session project. Plan
  it as one, with a point to continue from at each milestone.

## 5. The contract, accepted once

Before delegated implementation or autonomous landing, get one explicit yes
to:

- **Goals** as invariants ("no route reachable without an RBAC check"), not
  exhaustive specs.
- **The skeleton** and stop criteria (§4).
- **What proves each node done:** the exact checks and who runs them. If you
  cannot write that, the work needs a scout, not an implementer. The one
  exception is a declared **exploratory node**: say what it should teach and
  how it will be judged. It skips formal acceptance, not review.
- **Planned human gates:** where the human will want a say (product meaning,
  irreversible steps, scope, spending), with the question framed and the
  options costed now. If an unplanned question comes up later, record why the
  contract missed it.
- **Where agents run** (implementation-orchestration §Where agents run).
- **The footprint:** the paths the work will change, claimed with
  `claims.sh`. Settle an overlap with a live run here.
- **The landing mode** and its authority (phase-landing.md).

Fix interfaces only where two parallel implementers meet. Everywhere else the
implementer proposes changes, you decide, and the ledger records them. A
direct change that ends as an open PR or stays local needs no acceptance, but
§2 and §3 still run; only a clear fix also skips §3.

## 6. Who implements each node

Decide from what recon showed, and record the choice and the deciding reason
in one ledger line per node. The human's explicit request wins.

| Transport | Pick when | Not when |
|---|---|---|
| **Direct:** you, in your own worktree, never the user's checkout unless the repo says so | one package, a few files, sequential work, and you have already read the code; or prose that is your own judgment | reading it all would fill your context |
| **Native subagent:** your harness's own, in its own worktree if it writes | read-only fan-out; a self-contained change that fits one brief; a same-vendor critique is enough | another vendor is wanted; the human wants to watch; it would write in a run whose layer is panes |
| **Delegate:** another CLI in its own process | another vendor is wanted for risky code or its review; it is clearly cheaper; the run spans sessions; the human wants to watch or asked to delegate | one node with no need for another vendor: the overhead is real and buys no better design |

Separate file sets, several landable milestones, or many call sites favour
fan-out. When signals conflict, keep more options open. Urgency is not a
signal. This choice never switches off §3 or the review.

## 7. Reasoning effort

Decide each node's effort now; it is pinned when the agent starts. Use the
default for well-specified slices, mechanical sweeps, test-first briefs, docs,
and fix rounds that name the error. Use the higher level for:

- security or authorization;
- concurrency, ordering, or cache coherence;
- data integrity and irreversible steps, even when the edit is mechanical;
- a contract between two parallel implementers;
- an ambiguity where the implementer must propose the shape first;
- a migration whose call sites differ;
- a second fix round on the same node, after ruling out a wrong frame, stale
  evidence, and a broken environment.

Never decide it by line count, and never pick a level that lets the CLI
delegate on its own.

## Before you leave the gate

The ledger holds the frame, the critique and your answers, the skeleton and
stop criteria, the accepted contract (or "the request is the contract"), and
one line per node with transport, reason, and effort.

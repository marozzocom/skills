# Phase: landing — authorization, modes, merge policy, closeout

Read twice: at contract acceptance (the landing mode is decided there)
and again when landing begins.

## Authorization — what lets you merge

You merge only what someone with the authority to say so has authorized.
Three sources exist; nothing else counts.

- **Standing grant** — dated and sourced: the repo's own agent docs, the
  autonomous-landing grant line in its review-checklists.md entry, or a
  standing rule from the user. Read it with its limits. A repo's safe-set
  path table **restricts** what a standing grant covers; it never grants
  anything by itself. No grant → no merge by you and no auto-merge armed
  by you, whatever the table lists.
- **Accepted contract** — a `land` or `flag` mode in a contract the human
  accepted, inside a repo whose standing grant enables autonomous
  landing. It covers the run's PRs as the contract describes them —
  unless the repo requires another human's review, which caps the mode
  at `stage` whatever the contract says (below).
- **Current explicit authorization** — the human, in this run, tells you
  to merge a named PR (or to arm auto-merge on it). It covers that PR's
  paths as they stood when the human said it, including paths outside an
  older standing grant's table. Record the words verbatim in the ledger
  and act on them; never ask again for the same permission on the same
  PR. Paths added after the authorization are not covered — say what
  changed and ask once.

Never a source: green checks, oracle advice, a
delegate's report, or your confidence in the change.

Never overridden by any source: required human reviews, CODEOWNERS
approvals, branch protection, required checks, and the team's process. A
repo expecting other-human review caps at `stage` for you; the human's
"merge it" covers their own review, not another reviewer's. No admin
merges, no rule bypasses. Read the repo's actual conventions before the
contract (branch protection, CODEOWNERS, required checks, delivery
policy) and record them in its review-checklists.md entry.

## Landing modes — how the run ends is decided at contract time

"PR open, awaiting review" exports the run's hardest step to the human.
Decide each milestone's mode at contract acceptance, record it, drive to
it.

- **`land` — autonomous merge.** Needs a standing grant for the repo plus
  the accepted contract. For acceptance criteria that gates and evidence
  verify without human judgment: open the PR, drive checks green,
  merge, tear down,
  report done.
- **`stage` — one click left.** For results the human plausibly wants to
  see first — visual or UX judgment, walkthroughs, prose they will read,
  changes to standing agent instructions — and the ceiling wherever no
  grant exists. Deliver to one-click state: PR open, checks green,
  threads closed, evidence inline (through the media
  integration environment.md names, never hot-linked), merge verdict
  stated. **You never merge and never arm auto-merge in `stage`** — not
  for safe-set paths, not where a standing grant would otherwise allow
  it. The merge is the human's single act; if they then tell you to
  merge, that is current explicit authorization.
- **`flag` — autonomous merge behind a feature flag.** Needs what `land`
  needs, and the flag itself must be in the accepted contract: adding a
  flag adds runtime surface, configuration, and cleanup work, so it is a
  scope change. Never introduce one mid-run to turn a `stage` into a
  landing without asking. Mechanics per repo in environment.md; verify
  flag-off is a no-op and flag-on works — in a local build, or a preview where the repo's rules allow one — then
  merge, tear down, and report "done, pending rollout via flag `<name>`"
  with the exact enable/disable commands.
- **`local` — no remote side effects.** When the human scoped the task as
  local, or the repo has no remote: commit on a branch (or leave the tree
  as instructed), never push, never open a PR. The branch and worktree
  are the deliverable; report their paths.

Choosing within your authority: would a human looking at the result
exercise judgment no gate or checklist encodes? Yes → `stage`; no →
`land`, or `flag` when production exposure is the residual risk and the
contract names the flag. You may always downgrade mid-run (`land` →
`flag` → `stage`; record why); moving toward autonomy, or from `local` to
anything that pushes, requires the human.

## Merge policy — table plus authorization, not feel

Each repo's entry (review-checklists.md or the repo's rules file) carries
a **default-deny path table**. Read it as a restriction on the standing
grant: under a grant, safe-set paths may merge on green checks when the
mode is `land` or `flag`; paths the table reserves for human review need
the accepted contract or current explicit authorization. No grant and no
current authorization → the PR waits, whatever the table says. `stage`
never merges.

State the verdict in the PR body: the landing mode, the authorization
relied on (grant reference, run id + ledger for a contract, or the
human's words with their date), and the table row or "outside safe set"
— a misclassification must be visible in review, not discovered after a
bad merge. Where the human arms auto-merge personally, never disable it.

Never open a draft PR, in any repo: unfinished work stays on its branch,
and stacks are submitted with `--open`.

Land through `bin/land-pr.sh` (stage the named paths → commit → push →
`gh pr create --body-file` with any `--label` → optional `--auto-merge`,
only when the authorization above covers it and the repo has no landing
bot → run marker) in a background shell, never
from a forked or backgrounded agent turn: a turn that ends while the
pre-commit hook runs gets the hook killed, leaving files staged and
nothing landed. Name every path to land with `--stage`, taken from the
review inventory — the script stages nothing else, refuses an index that
already holds staged changes, and stops before any mutation when dirty
paths are left unnamed. On a branch whose PR exists it commits and
pushes the update (or says `unchanged`). Read the last line and confirm
with `gh pr view` before recording the PR in the ledger.

**Dependent PRs.** When one PR builds on another, use the stacking tool
environment.md names, never a hand-built chain of feature-branch bases
and manual rebases. A plain PR based on another PR's branch merges into
that branch, not the trunk, when the human merges both in quick
succession — the work silently misses the trunk and has to be re-landed.
A native stack evaluates each PR against the trunk and blocks merging an
upper PR before the ones below it. `land-pr.sh` refuses a non-trunk
`--base` for this reason; `--allow-non-trunk-base` is only for a
non-stack target the human named. You own the stack checkout;
implementer worktrees stay outside stack bookkeeping. Merge bottom-up.
Independent PRs are not a stack. When a later PR depends on one that is
not yet stacked, hold it locally rather than opening it on the lower
branch.

**Finding a run's PRs.** `bin/run-report.sh` finds them by the run
marker; ad hoc: `gh pr list --repo <owner/repo> --state all --limit 100
--search "herdr-run: <run-id> in:body" --json number,title,state`.

## Repos with a landing bot

Some repos merge through a bot: when CI goes green on a ready PR, it
reviews the diff cold and merges it, labels it for the owner, or sends it
back with findings. The repo's review-checklists.md entry names the bot,
its hold label and its send-back label. In such a repo the run is the
second review tier and the bot is the third; the bot is the merger.

- **Open the PR ready only when this tier is done:** gates re-run,
  findings adjudicated, UI verdict in. A ready PR with green CI can merge
  within minutes. Bots skip drafts, so a draft strands finished work.
  A look or a motion the human wants to judge is shown from a local
  build before the PR opens.
- **The PR body is the only thing the bot knows about the run.** Write
  it for a reader who was not here: where the request is recorded (plan,
  ADR, issue), what reviewed it and with which model, each gate and UI
  verdict, and what each found and how it was resolved. A thin body costs
  a review cycle.
- **`land` and `flag`:** do not merge yourself and do not arm
  auto-merge; either one skips the bot's review. Watch the PR instead.
  Merged → closeout. The send-back label → its comment is a review
  finding: adjudicate it like any reviewer's, run a fix round, push. The
  hold label → a blocker that is the human's, framed decision-ready.
- **`stage`:** only where the repo's own rule for the hold label allows
  it, never to hold reversible work because the human has not seen it
  yet. Open the PR with the hold label (`land-pr.sh --label`) and state
  the decision in the body.
- **Anything the merge alone does not finish** — a runbook of production
  steps after deploy, a backfill, a manual rollout — gets the hold label
  whatever the mode: the owner merges when they can run the rest.
- The bot's review does not replace this tier: it reads, it does not run
  the change, and it never saw the brief.

## Before landing — the plan matches the diff

A milestone does not land while its plan or ADR describes something the
diff does not do. Sweep the ledger's amendments against the repo's plan
document and confirm each accepted drift was written back
(independent-review §Plan drift). If the repo ships a spec-review skill, its
verdict on the final diff should be `VERIFIED` against the amended plan.

## Complete deliverables — triage every loose end, report none

Banned: reporting done "except one or two things to check", and any
list of follow-ups, open questions, or things not done. A listed item
reads to the human as urgent work they must research; it is how runs
stop closing. Before any report, sweep the ledger's open questions and
would-be follow-ups and give each exactly one outcome, decided by you
and recorded as one ledger line:

- **Do now** — it is inside the contract's goal, or a gate or invariant
  needs it. Run the check, read the doc, make the fix; it lands with the
  run.
- **Park** — worth building, but outside the frozen goal. File it with
  `bin/park-idea.sh` on the product's ideas board (environment.md
  §Ideas boards): a title a stranger understands, a body with origin
  (file:line, PR, gate) and why it matters. Never mention it again.
- **Drop** — it will resurface on its own when it matters (a gate, a
  user report, the next change in that code), or it is not worth a card.

Scope is what gets judged, never quality: what is done now is done to
the full standard. A run that discovers more work than its goal is
healthy; a run that absorbs it is not.

The only thing that reaches the human is a **blocker on the run's own
goal** that is genuinely theirs — product semantics the contract does
not settle, spend, infra, authorization — framed decision-ready (what,
origin, options, your recommendation) and asked during the run, not
saved for the report. Prefer one landed (or one-click, or flag-gated)
deliverable over an archipelago of almost-done pieces.

## Closeout — tear down, then let the script write the record

The run is not closed without the record, and the record is written after
teardown so it shows the final state. When the run's PRs are merged, staged, or
abandoned:

1. **Bring status.json up to date:** every node's final state, PR,
   `findings`, and `landing` (mode, the authorization relied on, and for a
   flag its exact enable and disable commands), and every agent row. The
   record is rendered from it.
2. **Release the footprint claim:** `bin/claims.sh release <run-id>`
   once every PR is merged or abandoned (a staged PR keeps its claim).
3. **Tear down in order:** close agent panes FIRST
   (herdr-delegates `hb close <pane id>`), worktrees SECOND — an agent
   whose cwd was deleted spins on errors. Walk `hb panes`, not only
   status.json's agents: every pane the run created — agents and any
   plain or root shell in a run tab — ends closed, and each agent row
   says `state=closed`.
4. **Preserve deliverables.** Remove a worktree only when nothing in it
   would be lost: `git -C <wt> status --porcelain` prints nothing, and
   either `git -C <wt> log --oneline HEAD --not --remotes` prints nothing
   (every commit is on a remote) or `gh pr view <number> --json state`
   — the PR number from the ledger, not the branch name, which may be
   deleted — says `MERGED` (a squash merge leaves the branch's own
   commits unreachable). Otherwise keep the
   worktree and branch, and list each in the ledger with its path and
   why it stays — a `local` deliverable, a staged PR's checkout,
   unpushed work, an unnamed change. Git's status does not show ignored
   files, so also keep a tree `bin/stale-worktrees.sh` reports as
   `local-files` or `local-files-unchecked`: sessions leave handwritten tools in `node_modules/.cache`,
   and removal deletes them. Never push, commit, or discard
   anything to make a worktree removable — in `local` mode commit only
   what the human asked for, and leave untracked files as they are. Never
   `git worktree remove --force`, `git branch -D`, or `git clean`, with
   one exception: once the PR is `MERGED`, `--force` may remove a
   worktree whose only dirty paths are a lockfile or files the repo's
   install or gates regenerate in every fresh worktree, so they hold no
   work; list each such removal and its paths in the ledger.
   §Complete deliverables never applies to someone's uncommitted work.
5. **Verify with a read, not the mutation:**
   `hb panes` shows only panes you did not create, `git worktree
   list` only trees you did not make plus the ones step 4 kept, and
   `bin/stale-worktrees.sh` (run in the repo)
   exits 0. Exit 3 names a clean worktree of a merged PR that nobody is
   using: remove it under step 4 and read again. Exit 1 means not checked, so say that and
   read the list against the ledger's PRs by hand. Never
   suppress stderr in a teardown chain or emit your own success marker;
   gate any "cleaned up" claim on exit status plus the post-state read.
6. **Write the record and close:** from the repo, `bin/run-report.sh
   <run-id> <owner/repo> RUN_DIR/ledger.md >RUN_DIR/run-report.md`, read
   it once (`references/run-report.md` says when to add prose), then
   `bin/status-set.sh RUN_DIR close`.

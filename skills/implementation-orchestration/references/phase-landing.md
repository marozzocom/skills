# Landing: authorization, modes, merging, closeout

Read at contract acceptance, where the landing mode is decided, and again
when landing begins.

## Authorization

Only three things let you merge:

- **A standing grant**, dated and sourced: in the repo's agent docs, its
  review-checklists.md entry, or a standing rule from the user. Mind its
  limits. A path table only restricts a grant; it never grants anything.
- **An accepted contract** with mode `land` or `flag`, in a repo that has such
  a grant. It covers the run's PRs as the contract describes them.
- **The human's explicit word in this run** for a named PR. It covers that
  PR's paths as they stood then. Record the words in the ledger, act, and do
  not ask again. If paths are added later, say what changed and ask once.

Green checks, advice, a delegate's report, and your own confidence are never
authorization. Nothing overrides required human reviews, CODEOWNERS, branch
protection, required checks, or the team's process: no admin merges, no
bypasses. Where another person must review, your ceiling is `stage`, and the
human's "merge it" covers only their own review. Read these conventions
before the contract and record them in the repo's review-checklists.md
entry.

## Landing modes

Decide each milestone's mode in the contract.

- **`land`: you merge.** Needs a grant and the contract. For results that
  gates and evidence can fully verify.
- **`stage`: one click left for the human.** For results they will want to
  judge, such as visuals, prose, or standing agent instructions, and wherever
  there is no grant. PR open, checks green, threads closed, evidence inline
  (uploaded as environment.md says, never hot-linked), your verdict stated.
  **Never merge or arm auto-merge** on a grant or a contract. If the human then
  says to merge it, that is authorization (above): do it.
- **`flag`: you merge behind a feature flag.** Needs what `land` needs, and
  the flag must be in the contract. Never add one mid-run to avoid `stage`
  without asking. Verify that off changes nothing and on works, then report
  "done, pending rollout via flag `<name>`" with the enable and disable
  commands.
- **`local`: nothing leaves the machine.** When the task is scoped as local or
  the repo has no remote. Commit on a branch, or leave the tree uncommitted if that was asked; never
  push. Commit only what the human asked for, leave other untracked files
  alone, and report the paths.

Would a person looking at the result use judgment that no gate encodes? Then
`stage`. You may move toward more control on your own and record why. Moving
toward more autonomy, or from `local` to a push, needs the human.

## Merge policy

- Under a grant, paths in the repo's safe set may merge on green in `land` or
  `flag`. Paths reserved for human review need the contract or the human's
  word. With neither, the PR waits.
- The PR body states the mode, the authorization (grant reference, run id, or
  the human's words and date), and the table row or "outside safe set". If
  the human arms auto-merge, leave it armed.
- Never open a draft. Unfinished work stays on its branch.
- Land with `bin/land-pr.sh` in a background shell, naming every path with
  `--stage`. Never from a turn that may end before the pre-commit hook does:
  that kills the hook and lands nothing. Pass `--run-id`. Use `--auto-merge`
  only when authorized and the repo has no landing bot. Confirm with `gh pr
  view` before recording the PR.
- **Dependent PRs** go through the stacking tool environment.md names, merged
  bottom-up, with stacks submitted open. A hand-built PR on another PR's branch
  can merge into that branch and miss the trunk. Independent PRs are not a
  stack; if a later one depends on an unstacked PR, hold it locally.

## Repos with a landing bot

The repo's review-checklists.md entry names the bot and its labels. The bot
reviews every ready PR once CI is green, then merges it, holds it for the
owner, or sends it back. It is the merger, and an extra review, not a
replacement for yours.

- Open the PR only when your own review is done: it can merge within minutes.
  Anything the human wants to judge is shown from a local build first.
- The PR body is all the bot knows. Say where the request is recorded, what
  reviewed the change and with which model, each gate and UI verdict, and how
  each finding was resolved.
- In `land` and `flag`, never merge or arm auto-merge. Watch the PR. The
  send-back label is a review finding: judge it, fix, push. The hold label is
  a question for the human.
- In `stage`, use the hold label only where the repo's rule allows it, never
  because the human has not looked at reversible work yet.
- A change that needs manual steps after the merge gets the hold label in
  every mode.
- Set a hold label when the PR is created (`land-pr.sh --label`), never
  afterwards: the bot may merge an unlabelled PR first. State the decision you
  need in the body.

## Before landing: the plan matches the diff

Write accepted changes back to the repo's plan or ADR in the same PR
(independent-review §Plan drift). If the repo has a spec-review skill, it
should pass on the final diff.

## Complete deliverables

Never report done "except for a few things", and never end with a list of
follow-ups. Give each loose end one outcome and one ledger line:

- **Do now** if the goal, a gate, or an invariant needs it.
- **Park** if it is worth building but outside the goal: `bin/park-idea.sh`,
  with a title a stranger understands, where it came from, and why it
  matters. Then never mention it again.
- **Drop** if it will come back by itself when it matters.

What you do now, you do to the full standard. Only a blocker on the run's own
goal that is truly the human's reaches them: during the run, with the options
and your recommendation.

## Closeout

When the run's PRs are merged, staged, or abandoned:

1. **Bring status.json up to date:** every node and agent
   (`references/run-report.md`).
2. **Release the claim:** `bin/claims.sh release <run-id>`, unless a PR is
   still staged.
3. **Close the panes** (herdr-delegates §Tear down), before any worktree.
4. **Remove a worktree only if nothing would be lost:** `git status
   --porcelain` is empty, and either every commit is on a remote (`git log
   --oneline HEAD --not --remotes` is empty) or `gh pr view <number>` says
   `MERGED`. Keep it if `bin/stale-worktrees.sh` says `local-files` or
   `local-files-unchecked`: ignored files there may be someone's work. Keep a
   staged PR's worktree until it is merged or closed. Record
   every kept tree and the reason in the ledger.
   - Never commit, push, or discard something just to make a tree removable.
   - Never use `git worktree remove --force`, `git branch -D`, or `git
     clean`. One exception: `--force` on a tree whose PR is `MERGED` and whose
     only dirty files are a lockfile or files that install or the gates
     regenerate. Record it.
5. **Check by reading, not by trusting the commands:** `hb panes` shows no
   pane the run created (your own stays open), `git worktree list` only trees you kept or did not make, and
   `bin/stale-worktrees.sh`, run in the repo, exits 0. Exit 3 names a tree to remove under step
   4; exit 1 means it could not check, so compare by hand and say so. Do not
   hide stderr.
6. **Write the record and close:** from the repo, `bin/run-report.sh` (see
   `references/run-report.md`), read it once, then `bin/status-set.sh RUN_DIR
   close`.

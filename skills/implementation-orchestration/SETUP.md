# implementation-orchestration — setup

The single source for installing and adapting this skill. Orientation:
[README.md](README.md).

## Requirements

- For the delegate transport only: [Herdr](https://herdr.dev/), with the
  orchestrator running inside a Herdr session — a TUI pane (`HERDR_ENV=1`)
  or a desktop-app terminal (`HC_TERMINAL_ID`) — plus a
  companion `herdr` skill covering its CLI mechanics. Direct and
  native-subagent nodes need neither.
- `git`, `jq`, and `gh` (authenticated for the repos you land in);
  `bash` — the scripts target the system bash, which is 3.2 on macOS.
- At least one implementer CLI and one fast-reviewer CLI that Herdr can
  host. An oracle is optional.
- The companion skills, installed in the same skills directory:
  `design-gate` (before the contract or any brief), `delegation-briefs`
  (writing any brief), `herdr-delegates` (the pane transport; reads this
  skill's `environment.md` by path), and `independent-review` (review
  time). Their READMEs: [design-gate](../design-gate/README.md),
  [delegation-briefs](../delegation-briefs/README.md),
  [herdr-delegates](../herdr-delegates/README.md),
  [independent-review](../independent-review/README.md).

## Install

Symlink (or copy) this skill and its four companions into your harness's
skills directory, then create the local references from their templates:

```bash
git clone https://github.com/marozzocom/skills.git
for s in implementation-orchestration design-gate delegation-briefs herdr-delegates independent-review; do
  ln -s "$(pwd)/skills/skills/$s" ~/.claude/skills/
done
cp skills/skills/implementation-orchestration/references/environment.template.md \
   skills/skills/implementation-orchestration/references/environment.md
cd skills/skills/independent-review/references
cp review-checklists.template.md review-checklists.md
cp agent-trust-profiles.template.md agent-trust-profiles.md
```

Fill them in: `environment.md` pins the stack (CLIs, models, start
commands, quirks, billing, routing-guard enforcement, repos);
`review-checklists.md` (in `independent-review`) holds per-repo
checklists, review conventions, autonomous-landing grants, and safe-set
tables; `agent-trust-profiles.md` (same place) records verified per-agent
behavior. All three are gitignored, as is a `scripts/` directory where an
installer may overlay machine-local helpers.

## Optional: resume after compaction, ideas boards, footprint claims

**Resume after compaction.** Register `bin/compact-resume.sh` for the
harness event that starts a session after a compaction. For Claude Code,
in `~/.claude/settings.json`:

```json
"hooks": {
  "SessionStart": [{ "matcher": "compact", "hooks": [{ "type": "command", "command": "~/.claude/skills/implementation-orchestration/bin/compact-resume.sh" }] }]
}
```

It finds the run this session owns and prints its goal, open agents and
nodes, what waits on the human, and the last ledger entries into the new
context. It prints nothing for a session without a run and never blocks.
If an older install registered `context-guard.sh`, remove those entries: the
script is gone.

**Ideas boards.** `bin/park-idea.sh` reads
`${XDG_CONFIG_HOME:-~/.config}/implementation-orchestration/ideas-boards.json`,
one entry per product: the create endpoint `url`, the `boardId`, a
`tokenCmd` that prints a bearer token from your secret store, and default
`tags`. Record the same boards in environment.md §Ideas boards.

**Footprint claims.** `bin/claims.sh` needs no setup; its state file is
`${XDG_STATE_HOME:-~/.local/state}/implementation-orchestration/claims.json`.

## Validate

Run both under the system bash; neither touches a remote or calls a
model:

```bash
/bin/bash tests/validate-skill.sh   # frontmatter, references, links, script syntax, no vendor names in portable files
/bin/bash tests/run.sh              # script tests: mock gh/herdr/transports, throwaway repos with a local bare origin
```

## Per-repo adaptation (once per repository)

Before the first brief in a repo, record an entry in
`independent-review`'s `references/review-checklists.md` (its template
lists the fields):

1. **Rules file** the implementer reads first — `AGENTS.md`, `CLAUDE.md`,
   `CONTRIBUTING`.
2. **Commit-free gate runner** — one command running lint, type-check,
   and tests without committing. If none exists, list the individual
   commands in every brief.
3. **Worktree convention** — where task worktrees live and how branches
   are named. One task = one worktree = one implementer session, and
   direct implementation follows the same convention.
4. **Review conventions and authority** — branch protection, required
   reviewers, CODEOWNERS, required checks; whether an autonomous-landing
   grant exists (absent means `stage` is the ceiling); the safe-set path
   table, which restricts that grant and never stands in for one.

## Porting

The protocol files — SKILL.md, the phase references, the brief and
run-record reference, and `bin/` — are
generic, as are the four companion skills. Porting to another
machine, org, or agent stack means rewriting the three local references, never the protocol
files. The protocol is
multiplexer-agnostic in principle, but its mechanics are written for
Herdr.

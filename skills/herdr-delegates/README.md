# herdr-delegates — orientation

For humans and skill-editing sessions; nothing here loads at runtime. The
agent entrypoint is [SKILL.md](SKILL.md).

## What it is

The [Herdr](https://herdr.dev/) desktop-app transport for delegated agents:
naming, pinned starts, briefs by path, waiting, rotation, layout, and
teardown. What to delegate is `design-gate`'s, how to brief is
`delegation-briefs`', and how to review the result is
`independent-review`'s.

It supported Herdr's terminal version too until 2026-12-30: startup-dialog
handling, a file inbox with a watcher, and messages between runs. The owner
works only in the desktop app, so that half was removed. Git history before
that date has it.

Everything vendor-specific stays in the installation's `environment.md`,
which lives with the orchestration skill and is read from here by path.

## Where things live

| File | Holds |
|---|---|
| [SKILL.md](SKILL.md) | set up, start, brief, wait, lay out, tear down |
| `bin/herdr-backend.sh` | the only script that calls `hc` and `herdr-app` |
| `bin/run-prefix.sh` | collision-free agent-name prefix |
| `bin/run-cockpit.sh` | names the overseer, its tab and workspace; records the ids |
| `bin/run-tab.sh` | one labelled tab per node in the run's workspace |
| `bin/agent-status.sh` | one-line status probe with a bounded read |
| `bin/pane-budget.sh` | how many readable agents a pane's area holds |
| `tests/` | offline tests against mock `hc` and `herdr-app`; `validate-skill.sh` |

## Install

```bash
ln -s "$(pwd)/skills/skills/herdr-delegates" ~/.claude/skills/
/bin/bash tests/validate-skill.sh
/bin/bash tests/run.sh
```

Requires the Herdr desktop app (`hc`, `herdr-app`), `jq`, `python3` for the
tests, and the system `bash` (3.2 on macOS). The orchestration skill's
`environment.md` must exist (see its SETUP.md).

## Anti-goals

- **No vendor facts here.** A CLI's model id, flags, or quirks belong in
  `environment.md`.
- **No prose where a mechanism would do.** Any agent can read any pane, so
  the read fence rests on the brief. If a delegate is ever seen reading a
  pane it should not, the fix is an access control in Herdr.

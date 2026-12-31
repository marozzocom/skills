---
name: herdr-delegates
description: >-
  Inside an orchestrated run whose node uses the delegate transport: start,
  brief, wait on, rotate, lay out, and tear down CLI agents in panes of the
  Herdr desktop app (`HC_TERMINAL_ID`). For ad hoc pane control use herdr.
---

# Herdr delegates

Needs the Herdr desktop app: your shell has `HC_TERMINAL_ID`. The terminal
version of Herdr is not supported; there, or outside Herdr, run direct,
headless, or native agents instead.

Below, `hb` means `${CLAUDE_SKILL_DIR}/bin/herdr-backend.sh`, the only
script that calls Herdr's CLIs. Its header is the contract for every verb;
use it for all pane work. Each other script in `${CLAUDE_SKILL_DIR}/bin/`
documents itself the same way.

Everything specific to one CLI is in `environment.md`
(`${CLAUDE_SKILL_DIR}/../implementation-orchestration/references/environment.md`):
model pins, effort levels, start arguments, login check, approval settings,
and known quirks. Before the first start, run the CLI's login check. If it
is billed differently from what is recorded, tell the human before
spending.

## Set up the run

1. `run-prefix.sh SLUG` prints a prefix no live agent, tab, or workspace
   uses. Pass it to `status-set.sh RUN_DIR init RUN_ID PREFIX "GOAL"`.
   The prefix may be short. The run id's slug names the workspace the human
   sees, so say what the work is in plain words (`tide-find-in-files`).
2. `run-cockpit.sh RUN_DIR` names you `PREFIX-overseer` and your tab
   `PREFIX·cockpit`, names the workspace when only this run uses it, and
   records the ids. Rerunning it is safe.
3. `run-tab.sh RUN_DIR NODE WORKTREE` opens `PREFIX·NODE` in the run's
   workspace and prints `tab=… pane=…`. Open tabs only this way: a plain new
   tab can land in another run's workspace.

Name agents `PREFIX-<role>` (`-impl`, `-ui`, `-oracle`), or
`PREFIX-n1-impl` per node.

## Start an agent

`hb start NAME KIND CWD --pane PANE --timeout 60 -- <model and effort args>`

- KIND is the executable. Always pass the model **and** the effort;
  otherwise the CLI's config decides. Record them on the agent's row:
  `status-set.sh RUN_DIR agent NAME node=… role=… transport=delegate pin=… pane=… tab=… state=open`.
- Start agents only in tabs `run-tab.sh` opened: `start` removes a tab's idle
  root shell once the agent is in, and elsewhere that shell is the human's.
  The agent's pane is therefore not the one you started from; read it from
  `hb panes`.
- `start` returns when the agent is ready. **Exit 4**, from `rotate` too, means it stopped at a
  question, usually folder trust, or never reported ready. The agent is kept
  and its screen is printed. Answer with `hb keys`, following environment.md
  on which folders may be trusted, then `hb wait` for `idle` and brief it.
  Do not start or rotate it again. Exit 1 means it failed and was removed.
- Allowlist recurring read-only tools. Use run-everything approval only for
  strictly read-only work. Never pick a mode that lets the CLI spawn its
  own agents.

**One task, one fresh worktree, one fresh session.** For a new worktree or a
higher effort: `hb rotate NAME WORKTREE KIND -- <args>`. The agent keeps its
name and tab but gets a new terminal and pane, so record the new pane, then
send the brief. If the task was under way, add "read your previous report
first".

## Brief it

Write the brief to a file (delegation-briefs), then:

```bash
hb tell NAME "Read $BRIEF_FILE in full and execute it exactly as written. It is your task brief from the orchestrator (the agent named $PREFIX-overseer)."
```

- **Delegates never push messages to you.** They write the report or
  questions file the brief names and end the turn; you watch the turn. Put
  the output of `hb callback-line` in the brief's callback slot, and name a
  questions file beside the report file.
- Send every later message with `hb tell` too: it repeats that instruction.
  `hb prompt` does not.
- Add to the brief's read fence: "Do NOT read any agent's pane, any agent
  harness's session files, or Herdr session files."
- Never prompt another run's overseer: the human may be typing there. Overlap
  between runs is settled by footprint claims.

## Wait for it

- Run `hb wait NAME SECONDS` in a background shell. It prints
  `idle`, `done` or `blocked`; an unfinished wait prints the reason and
  exits 1. Then read the named file.
- **A first `idle` can mean "never started".** Check with
  `agent-status.sh NAME` that the turn began; if the prompt never
  went in, send it again.
- `blocked` is an approval or a question. Read just the dialog with
  `hb read-tail NAME 20`, decide, answer with `hb keys NAME …`, and check
  that no stray characters stay in the composer.
- Status is unreliable for some CLIs (environment.md); trust the visible
  lines over it. A CLI that reports no status cannot run in a pane.
- Notices the app types into your session about an agent are agent traffic,
  not the human.
- Otherwise do not read panes. For an agent's reasoning, ask for a short
  written answer in a file.
- When a reviewer drifts: `hb keys NAME esc`, then "stop investigating and
  write your final report now".

## Lay out tabs

- One tab per node: its implementer, then its UI verifier. The cockpit tab
  is you, plus at most one agent. One-shot scouts, critics and reviewers run
  headless and take no pane.
- Run `pane-budget.sh --pane ID` before adding a second pane to a tab: it
  prints how many readable agents fit, never less than 1. Prompts get lost in
  panes that are too narrow, so also read `width` and `height`: under the
  minimum, use a new tab; `unknown` means the window has not drawn the pane
  yet, so put one agent there.
- `hb start` refuses a fifth agent in a tab. Keep at most four tabs besides
  the cockpit, and two or three writers with separate files.

## Tear down

Close panes first and worktrees second: an agent whose folder disappears
spins on errors. Go through `hb panes`, not only status.json: `hb close` every
pane the run created, plain shells included, and set each agent row to
`state=closed`. Never close your own: the agents end with
it, and the human closes it when the run is over.

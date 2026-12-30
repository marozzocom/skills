# Environment — machine/org-local configuration

Copy this file to `environment.md` (gitignored) and fill it in for your
machine, org, and agent stack. This is the one local stack file for the
skill set: `herdr-delegates` reads the CLI sections (implementer, fast
reviewer, oracle, routing guard) by path; this skill reads the rest
(billing, `gh`, media, dependent PRs, repos). Everything
the protocol parameterizes over lives here: which CLIs fill the implementer and
fast-reviewer roles, their pinned models and commands, CLI-specific quirks,
and org/repo integrations. Herdr can host many agent kinds (claude, codex,
opencode, copilot, droid, …) — porting the skill to another
machine, org, or stack means rewriting this file (plus
`review-checklists.md` and `agent-trust-profiles.md`, which are local by
nature), never the skill body. Keep company data, repo names, model ids,
and infra details here and out of SKILL.md.

The sections below are organized by role. An installation that lets the
orchestrator choose models per node may instead keep a model catalog —
one entry per model with its start command, strengths, trust profile,
allowance, and price — plus short selection guidance; record the same
facts either way.

## Implementer — [CLI name]

- **Model:** `[model id]`. **Effort ladder** (design-gate §7 decides; phase-design.md
  pins): default pin `[level]`, escalation pin `[level]`; levels the
  skill never uses: `[anything that enables the CLI's own delegation or
  multi-agent mode — it breaks the leaf rule]`. [Where the default is
  configured.] Always pass the pin at start:

  ```bash
  # default pin
  hb start <name> [executable] <cwd> --pane <pane> --timeout 60 -- [model args] [default effort args]
  # escalation pin
  hb start <name> [executable] <cwd> --pane <pane> --timeout 60 -- [model args] [escalated effort args]
  ```

  Record per CLI: any flag Herdr's core requires, how to settle folder trust
  before the start, and whether the CLI reports its status under the core.
  One that does not cannot run in a pane.
- **Login check** (herdr-delegates precondition): `[login status command]` and
  the billing path it should report (subscription or API key).
- **Transcript access:** [where this CLI keeps session logs, so the
  orchestrator knows what "never read it" covers; whether
  `hb read-tail` shows its current screen].
- **Known quirks:** [empirically verified failure modes and their
  workarounds — e.g. silent large-paste drops, approval dialog behavior.]

## Fast reviewer — [CLI name]

- **Independence:** preferably a different vendor from the implementer;
  when none is available, a different model family or the same model,
  always with a fresh context. List the fallback ladder for when this
  reviewer's quota is exhausted, in that order, so falling back to the
  implementer's own vendor is a recorded choice, never a silent one.
- **Model:** `[model id]`; always pin at start:

  ```bash
  hb start <name> [executable] <cwd> --pane <pane> --timeout 60 -- [model args]
  ```

- **Headless, read-only (one-shot reviews and scouts):** `[command that
  runs one prompt, cannot edit, and prints the answer]` — record whether
  it has a shell, which folders it can read, its time limit, and what an
  empty answer means.
- **Model listing:** `[command]` (ids drift).
- **Approval settings (verified known-good):** [the CLI's approval mode and
  allowlist configuration that lets read-only work run without stalls, and
  the stricter-settings fallback.]

## Oracle — [CLI and model, or delete this section]

references/advisors.md. One long-lived read-only pane per run.

- **Model and start:** `[model id]`, started with whatever the CLI offers
  to remove its edit, delegation, and skill tools (the routing guard made
  mechanical — record what was verified):

  ```bash
  hb start oracle [executable] <cwd> --pane <pane> --timeout 60 -- [model args] [tool restrictions]
  ```

- **Billing:** [which allowance it draws on — often the orchestrator's
  own, at a heavier weight — and the per-run consult budget that follows.]

## Billing and the routing rule

State how each role is actually billed here — a subscription window is a
quota, not a price, and API list prices are reference only unless a role
really runs on the API. Date every number and record only what you have
checked; leave a cell "not checked" rather than estimate it:

| Runner | Model | Billing here | API list (in/out), date |
|---|---|---|---|
| Orchestrator | [model] | [subscription/API] | [$ / $ per MTok] |
| Implementer | [model] | [subscription/API] | [$ / $ per MTok] |
| Fast reviewer | [model] | [subscription/API] | [$ / $ per MTok] |
| Oracle | [model] | [whose allowance?] | [$ / $ per MTok] |

Routing rule: work that needs neither the orchestrator's accumulated
context nor its authority (git, gate verdicts, adjudication) never runs on
the orchestrator's model. State whether the orchestrator's harness
subagents are used and how their model is pinned — some harnesses'
subagents inherit the session model unless pinned explicitly, so a strong
orchestrator would silently run every subagent on its own model.

## Routing guard — how this installation keeps workers leaves

SKILL.md §Routing guard is the portable rule: a session executing an
assigned brief never activates this skill or its harness's delegation
features. Record here what makes that mechanical on this machine, and
what still rests on the brief text alone:

- **Same harness in both roles?** [yes/no — which role(s) share the
  orchestrator's CLI. If yes, the worker session has this skill installed
  too, so the guard is load-bearing.]
- **Worker-side signal:** [an environment variable, harness setting, or
  rule the orchestrator sets when starting a worker pane, e.g. a
  variable the harness's rules check before delegating; or "brief text
  only".]
- **Verified:** [date and how — e.g. a worker started on a brief with a
  multi-file scope was observed to implement inline and not fan out.]

## Workflow scripts (`bin/`)

The generic helpers ship with the skill and are described once, in
README.md §Layout. Record here only machine-local helpers (under
`scripts/`, gitignored) and the notes below.

### `gh` and CI watcher notes

- **`gh` flavour:** [native CLI, or a wrapper — if a wrapper, does it
  print JSON inline or write a file and print its path; does it suppress
  stdout on non-zero exits. `bin/gh-json.sh` handles both shapes; note
  anything else.]
- **Long-lived watchers:** [whether this platform tolerates a long
  `gh pr checks --watch` or a foreground poll loop — e.g. one desktop OS
  throttles background shells so long watchers die silently; there, run
  `bin/watch-pr.sh` under the harness's background monitor and poll
  landing bots with short foreground checks.]
- **PR attribution:** [the final line the harness requires in every PR
  body, if any, passed to `land-pr.sh --attribution`; and the commit
  trailer, passed with `--trailer`.]

## Media upload — [integration, or delete this section]

How visual evidence gets inline into a PR body (phase-landing.md §Landing
modes, `stage`): [the skill, command, or API that uploads a screenshot or
recording to a host the PR renderer can fetch, its size limits, and how
you confirm the rendered body shows the image or video]. Never hot-link
media from a host the renderer cannot authenticate against.

## Dependent PRs — [stacking tool, or delete this section]

phase-landing.md §Merge policy, *Dependent PRs*, is the protocol. Record the tool, its
install check, its docs link, and the commands for create / update after
a lower layer merges / merge — plus anything it cannot do yet (e.g.
auto-merge on a stacked PR).

## Ideas boards — [tracker, or delete this section]

Where `bin/park-idea.sh` files parked ideas (phase-landing.md §Complete
deliverables), one line per product: product key, board name and id, the
column cards land in, and who prunes the board. The machine config is
`ideas-boards.json` (SETUP.md).

## Org and repos

Primary org: `[org]`.

### [org/repo] (`[local path]`)

- **High-risk domains** that take the stronger reviewer: [e.g.
  auth/RBAC, payments, data deletion/migration, infra/deploy].
- **Preview deployments:** [opt-in mechanism, URL scheme, budget, docs
  pointer — or delete if the repo has none.]
- **Feature flags** (phase-landing.md §Landing modes, `flag` mode): [how a
  flag is created, read, enabled/disabled, and cleaned up; where the repo's
  gating-layer rules live (flag vs RBAC vs entitlement); the exact
  enable/disable commands a `flag` closeout report must quote — or delete
  if the repo has no flag system.]
- Review checklists, escalation reviewers, and the commit-free gate runner:
  see this repo's entry in `review-checklists.md`.

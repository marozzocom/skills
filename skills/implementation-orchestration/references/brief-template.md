# Briefs in a delegated run

The brief itself — load-bearing parts, template, report shape, two-brief
bug fixes, fix rounds — is the **`delegation-briefs`** skill. This file
holds only what a Herdr-pane delegate needs on top, and the oracle
consult.

## Delivery and callback lines for a pane

Deliver the brief as herdr-delegates §Brief it says. Fill the template's
`[overseer name]` with `$PREFIX-overseer` and its `[callback channel]` with
the output of `hb callback-line`, name a questions file next to the report
file, and replace every "message me one line" step with "end your turn":
you are watching the turn. The read fence also names panes and Herdr session
files (same section).

## Oracle consult

For the oracle pane (references/advisors.md). Same path delivery; the first
consult of a run carries the role paragraph, later ones only the
question block — the pane keeps its context for the run.

```text
You are the oracle for this run: an advisor to the orchestrator (the agent
named [prefix]-overseer) on what the human means and what they would want. You
advise; [prefix]-overseer decides. Read-only: do NOT edit files other than your
answer file, run version-control commands, start or message other agents,
or activate any delegation, orchestration, or review skill or protocol —
you are a leaf. Do NOT read any agent's pane, any agent harness's session
files, or Herdr session files; what the human said is quoted below.

Question: [the decision, one sentence].
Options: [A — …; B — …]. My current lean: [option] because [reason].
The human's words, verbatim: "[quote]" ([when/context]) …
Context: [ledger excerpt path(s), contract path, the one or two files that
matter].

Answer in [answer file], at most ~40 lines: your recommendation; your
confidence (high/medium/low) and what it rests on; what the human would
most likely object to in each option; what evidence would change your
answer. If the question itself is the wrong question, say so first. Then
end your turn.
```

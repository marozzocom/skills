# Oracle (optional)

For an installation whose environment.md pins one. A model better than you at
reading intent, in one read-only pane for the whole run. Consult it only when
the risk is misreading *what the human meant*: contract acceptance, whether a
question is a scope change, a matter of taste, killing work the human
started. Never for facts about the code or a second review.

It advises; you decide, and the ledger records both ("oracle: X; decided Y
because Z"). If it disagrees about intent and the call is hard to reverse,
ask the human. Drop the role if it stops changing decisions.

Send the consult by path. The first one carries the role paragraph; later
ones only the question.

```text
You are the oracle for this run: you advise the orchestrator ([prefix]-overseer)
on what the human means and would want. The orchestrator decides. You are a
leaf: edit nothing but your answer file, run no version-control commands,
start or message no agents, and activate no delegation, orchestration, or
review skill. Do not read any agent's pane, any agent harness's session files,
or Herdr session files; what the human said is quoted below.

Question: [the decision, one sentence].
Options: [A: …; B: …]. My current lean: [option] because [reason].
The human's words, verbatim: "[quote]" ([when, context]) …
Context: [paths of the ledger excerpt, the contract, the one or two files
that matter].

Answer in [answer file], at most 40 lines: your recommendation; your
confidence and what it rests on; what the human would most likely object to in
each option; what evidence would change your answer. If the question itself is
wrong, say so first. Then end your turn.
```

# Agent trust profiles

Copy this file to `agent-trust-profiles.md` (gitignored) and maintain your
own entries. The profiles below are seeded examples from one machine's
verified observations — starting points, not facts about your setup;
re-verify after any model or version change.

How far each delegate's claims can be trusted, and what the orchestrator
must always verify independently. Entries record *empirically verified*
behavior on this machine — not vendor marketing. A new agent kind starts at
zero trust: verify everything until observed behavior earns it an entry
here, then record what was actually observed.

Trust here is never clearance. Even the best-calibrated delegate's report is
input; acceptance is on evidence (verbatim gate output re-run by the
orchestrator, triaged diff read, checklist pass) per independent-review §Tiered review.

## Codex CLI — gpt-5.6-sol, reasoning high (implementer)

- **Drift reporting:** reports plan/code drift honestly *when the brief
  demands it*; does not volunteer it unprompted. Always require the drift
  section in the report format.
- **Verification claims:** runs tests it says it runs, but sandbox limits
  mean some verifications are approximated unless the brief forbids that —
  require an explicit "cannot verify here" list, and re-run every gate
  yourself before committing.
- **Design questions:** complies well with "propose the shape BEFORE
  implementing" for named ambiguities; without that instruction it picks a
  shape and moves on.
- **Always verify independently:** security/authorization semantics, and any
  factual claim about existing code the change depends on. Self-review is
  input, not clearance.

## [Fast reviewer CLI] — [model] (reviewer / investigator)

- **"No findings" is grounded:** verified to go beyond reading — it executes
  library internals to check semantics empirically. A clean verdict is worth
  something on routine diffs.
- **But never for auth:** a confidently wrong "clean" on auth/RBAC/
  permissions is the expensive failure — those domains escalate to your own
  read or the stronger reviewer named in the repo's
  `review-checklists.md` entry, regardless of its verdict.
- **Triage asymmetry:** its hunk classification may escalate to
  risk-bearing, never demote below your own judgment (independent-review §Tiered review).
- **Over-investigates:** scope briefs tightly ("only actionable findings
  with file:line, or: no findings"); when it drifts, `hb keys NAME esc` then
  ask for the final report.

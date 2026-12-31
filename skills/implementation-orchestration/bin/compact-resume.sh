#!/usr/bin/env bash
# compact-resume.sh — Claude Code hook (SessionStart, matcher "compact").
# After a compaction, prints the state of the run this session owns, which
# the harness adds to the new context (SKILL.md §State lives in files).
# The run is the most recently updated run folder whose .session file (written
# by status-set.sh) holds this session's id and that is not closed.
# Prints nothing without such a run; always exits 0: a hook never blocks.
set -uo pipefail
session=$(jq -r '.session_id // empty' 2>/dev/null) || exit 0
[ -n "$session" ] || exit 0
runs=${XDG_STATE_HOME:-$HOME/.local/state}/implementation-orchestration/runs
run=$(grep -lxF -- "$session" "$runs"/*/.session 2>/dev/null | while IFS= read -r f; do
  d=${f%/.session}; u=$(jq -r 'select(.closed == null) | .updated // ""' "$d/status.json" 2>/dev/null) && [ -n "$u" ] && printf '%s\t%s\n' "$u" "$d"
done | sort | tail -n 1 | cut -f2-)
[ -n "$run" ] || exit 0
state=$(jq -r '
  "Goal: \(.goal)",
  (.waiting_on_human[]? | "Waiting on the human: \(.action)"),
  (.nodes[]? | select(.state != "merged" and .state != "dropped") | "Node \(.id) [\(.state)] \(.title)\(if .pr then " PR #\(.pr)" else "" end) CI \(.ci)"),
  (.agents[]? | select(.state == "open" and .role != "overseer") | "Open agent \(.name) (\(.role), \(.pin)) node \(.node) pane \(.pane) \(.note)")' "$run/status.json" 2>/dev/null) || exit 0
cat <<EOF
This session was compacted. It is the orchestrator of the run below; these files outrank the summary.
RUN_DIR: $run
$state

Last ledger entries (full: $run/ledger.md):
$(sed -n '/<!-- status-matrix:end -->/,$p' "$run/ledger.md" 2>/dev/null | grep '^- ' | tail -n 8 | cut -c1-600)

Next: reload implementation-orchestration and the skill for the phase you are in, check each open agent live, and re-arm its wait and any CI watcher.
EOF
exit 0

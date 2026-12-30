#!/usr/bin/env bash
# run-report.sh <run-id> <owner/repo> [ledger-file]
#
# Prints the whole closeout record (references/run-report.md) to stdout from
# the run's own files; nobody fills it in by hand. A value that was never
# recorded prints as "-", never as a guess.
#
# Inputs:
#   - PRs carrying the run marker `<!-- herdr-run: <run-id> -->` (state,
#     additions/deletions, merged time) via gh
#   - status.json beside the ledger: nodes (fix rounds and elapsed time from
#     their recorded state changes), agents with transport and pin
#   - what teardown left: panes still in this run's tabs, and the STALE
#     lines of `stale-worktrees.sh` for the current repository
#   - gate time from gates.tsv beside the ledger (run-gates.sh
#     RUN_GATES_RECORD): runs, failures and seconds per gate, lock waits
#   - the ledger file, echoed by path for the timeline source
set -euo pipefail

run_id=${1:?usage: run-report.sh <run-id> <owner/repo> [ledger-file]}
repo=${2:?usage: run-report.sh <run-id> <owner/repo> [ledger-file]}
ledger=${3:-}

here=$(cd "$(dirname "$0")" && pwd)
# Read first, printed with the teardown evidence below.
stale_rc=0; stale=$("$here/stale-worktrees.sh" 2>&1) || stale_rc=$?

echo "# Run report: $run_id"
echo
echo "Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
[ -n "$ledger" ] && echo "Ledger (timeline source): $ledger"
status=''; [ -n "$ledger" ] && [ -f "$(dirname "$ledger")/status.json" ] && status=$(dirname "$ledger")/status.json
[ -z "$status" ] || jq -r '"Goal: \(.goal)"' "$status"
echo
echo "## PRs"
echo
# gh's search is token-based: it also returns other runs' markers and ids
# that merely start with this one, so keep only bodies with the exact marker.
# RUN_REPORT_PR_LIMIT caps the candidates fetched: 1-1000, default 1000 (gh
# paginates; GitHub search returns at most 1000, so larger values are clamped).
marker="<!-- herdr-run: $run_id -->"
limit=${RUN_REPORT_PR_LIMIT:-1000}
case $limit in ''|*[!0-9]*|0*) echo "run-report.sh: RUN_REPORT_PR_LIMIT must be 1-1000" >&2; exit 2 ;; esac
[ "${#limit}" -le 4 ] && [ "$limit" -le 1000 ] || limit=1000
if prs=$(gh pr list --repo "$repo" --state all --limit "$limit" \
    --search "\"herdr-run: $run_id\" in:body" \
    --json number,title,state,additions,deletions,mergedAt,body 2>/dev/null); then
  # Exactly one JSON array, or the response is not trusted (empty included).
  if lines=$(printf '%s' "$prs" | jq -rs --arg m "$marker" --argjson cap "$limit" '
      if length == 1 and (.[0] | type) == "array" then .[0] else error("shape") end |
      (map(select((.body | type) == "string" and (.body | contains($m)))) |
        map("- #\(.number) \(.title) — \(.state)\(if .mergedAt then " (merged \(.mergedAt))" else "" end), +\(.additions)/-\(.deletions)")) as $rows |
      if ($rows | length) == 0 then ["- (no PR carries \($m) — check the ledger'"'"'s PR list)"] else $rows end +
      (if length >= $cap then ["- (warning: gh returned \(length) candidates, the fetch limit; the list may be incomplete — " + (if $cap >= 1000 then "that is GitHub'"'"'s search ceiling, check the ledger" else "raise RUN_REPORT_PR_LIMIT (max 1000) or check the ledger" end) + ")"] else [] end) |
      .[]' 2>/dev/null); then
    printf '%s\n' "$lines"
  else
    echo "- (could not parse gh output — list PRs manually from the ledger)"
  fi
else
  echo "- (gh query failed — list PRs manually from the ledger)"
fi
echo
echo "## Nodes and agents"
echo
if [ -n "$status" ]; then
  jq -r '
    def cell: (. // "" | tostring | gsub("\\|"; "\\|") | gsub("[\r\n]"; " ")) | if . == "" then "-" else . end;
    def row: "| " + (map(cell) | join(" | ")) + " |";
    def mins: if (.history | length) > 1 then ((((.history[-1].at | fromdateiso8601) - (.history[0].at | fromdateiso8601)) / 60 | floor | tostring) + " min") else null end;
    (["node","title","state","PR","landing","fix rounds","review findings","elapsed"] | row), "|---|---|---|---|---|---|---|---|",
    (.nodes[] | [.id, .title, .state, .pr, .landing, (if .history then ([.history[] | select(.state == "fix")] | length) else null end), .findings, mins] | row),
    "",
    (["agent","role","node","transport","pin","state"] | row), "|---|---|---|---|---|---|",
    (.agents[] | [.name, .role, .node, .transport, .pin, .state] | row)' "$status"
else echo "not recorded (no status.json beside the ledger)"; fi
echo
echo "## Left behind"
echo
backend=$here/../../herdr-delegates/bin/herdr-backend.sh
prefix=''; [ -z "$status" ] || prefix=$(jq -r '.prefix // ""' "$status")
if [ -n "$prefix" ] && [ "$(jq -r '.herdr.workspace // ""' "$status")" != "" ]; then
  export HERDR_BACKEND_RUN_DIR; HERDR_BACKEND_RUN_DIR=$(dirname "$ledger")
  if tabs=$("$backend" tabs 2>/dev/null) && panes=$("$backend" panes 2>/dev/null); then
    jq -nr --argjson t "$tabs" --argjson p "$panes" --arg ns "${prefix}·" --arg me "$(jq -r '.herdr.overseer_pane // ""' "$status")" '
      ($t | map(select((.label // "") | startswith($ns)) | {key: .id, value: .label}) | from_entries) as $own |
      [$p[] | select($own[.tab // ""] and .id != $me)] |
      if length == 0 then "- panes: none" else .[] | "- pane \(.id) still open in \($own[.tab]) (\(.agent // "shell"))" end'
  else echo "- panes: not checked (Herdr unavailable)"; fi
else echo "- panes: not a Herdr run"; fi
# STALE and UNKNOWN always; KEEP (merged PR, tree not removable) in full for
# this run's PRs, counted for the rest of the repository.
own_prs=' '; [ -z "$status" ] || own_prs=" $(jq -r '[.nodes[].pr | select(. != null) | "#\(.)"] | join(" ")' "$status") "
printf '%s\n' "$stale" | awk -v own="$own_prs" '
  /^(STALE|UNKNOWN) /{print "- " $0}
  /^KEEP /{mine=0; for (i=3; i<=NF; i++) if ($i ~ /^#[0-9]+$/ && index(own, " " $i " ")) mine=1; if (mine) print "- " $0; else k++}
  END{if (k) printf "- KEEP lines of other runs: %d\n", k}'
case $stale_rc in
  0) echo "- worktrees: none left to remove" ;;
  3) echo "- worktrees: STALE ones remain — remove them (phase-landing.md §Closeout) and render again" ;;
  *) echo "- worktrees: not checked (stale-worktrees.sh exit $stale_rc)" ;;
esac
echo
echo "## Gate time"
echo
gates=''; [ -n "$ledger" ] && gates=$(dirname "$ledger")/gates.tsv
if [ -n "$gates" ] && [ -s "$gates" ]; then
  echo "Measured by the overseer's run-gates.sh runs (gates.tsv); delegates' own loops are not in it."
  echo
  echo "| gate | runs | failed | seconds |"
  echo "|---|---|---|---|"
  awk -F'\t' '
    NF != 6 || $6 !~ /^[0-9]+$/ { bad++; next }
    $3 == "gate" { if (!($4 in runs)) order[++n] = $4; runs[$4]++; if ($5 != 0) failed[$4]++; secs[$4] += $6; total += $6 }
    $3 == "lock" { waits++; wait += $6; if ($5 != 0) timeouts++ }
    END {
      for (i = 1; i <= n; i++) printf "| %s | %d | %d | %d |\n", order[i], runs[order[i]], failed[order[i]], secs[order[i]]
      printf "| **all gates** | | | **%d** |\n\n", total
      printf "Lock waits: %d, %d s in total, %d not acquired.\n", waits, wait, timeouts
      if (bad) printf "(%d malformed line(s) skipped)\n", bad
    }' "$gates"
else
  echo "not measured (no gates.tsv beside the ledger — run-gates.sh was not given RUN_GATES_RECORD)"
fi

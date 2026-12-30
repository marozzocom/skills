#!/usr/bin/env bash
# compact-resume: prints only the owning session's newest run, never fails.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
G="$BIN_DIR/compact-resume.sh"; S="$BIN_DIR/status-set.sh"
export XDG_STATE_HOME="$SCRATCH/state"
runs="$XDG_STATE_HOME/implementation-orchestration/runs"; mkdir -p "$runs/old" "$runs/new" "$runs/other"
hook() { echo "{\"session_id\":\"$1\",\"source\":\"compact\"}" | "$G"; }
CLAUDE_CODE_SESSION_ID=s1 STATUS_NOW=2026-11-01T10:00:00Z "$S" "$runs/old" init old o 'Old goal' >/dev/null
CLAUDE_CODE_SESSION_ID=s1 STATUS_NOW=2026-11-02T10:00:00Z "$S" "$runs/new" init new n 'New goal' >/dev/null
CLAUDE_CODE_SESSION_ID=s2 STATUS_NOW=2026-11-03T10:00:00Z "$S" "$runs/other" init other x 'Other goal' >/dev/null
export CLAUDE_CODE_SESSION_ID=s1
"$S" "$runs/new" node N1 title=Live state=review pr=7 >/dev/null
"$S" "$runs/new" node N2 title=Finished state=merged >/dev/null
"$S" "$runs/new" agent n-impl role=implementer node=N1 pane=p1 state=open >/dev/null
"$S" "$runs/new" agent n-gone role=reviewer node=N1 state=closed >/dev/null
"$S" "$runs/new" human add q1 'Pick a colour' >/dev/null
"$BIN_DIR/ledger-append.sh" "$runs/new/ledger.md" 'DECISION: keep it small' >/dev/null
out=$(hook s1); assert_eq exit-ok 0 $?
assert_contains newest-run "RUN_DIR: $runs/new" "$out"
assert_not_contains not-older-run 'Old goal' "$out"
assert_contains live-node 'Node N1 [review] Live PR #7' "$out"
assert_not_contains merged-node-omitted Finished "$out"
assert_contains open-agent 'Open agent n-impl' "$out"
assert_not_contains closed-agent-omitted n-gone "$out"
assert_contains human 'Waiting on the human: Pick a colour' "$out"
assert_contains ledger-tail 'DECISION: keep it small' "$out"
assert_eq unknown-session-silent '' "$(hook nobody)"
assert_eq prefix-session-silent '' "$(hook s)"
# Another session takes the run over; the old one no longer owns it.
CLAUDE_CODE_SESSION_ID=s9 "$S" "$runs/new" resume >/dev/null
assert_contains taken-over 'New goal' "$(hook s9)"
assert_contains old-owner-falls-back 'Old goal' "$(hook s1)"
# A closed run is skipped even when it is the newest; resume reopens it.
CLAUDE_CODE_SESSION_ID=s1 STATUS_NOW=2027-01-01T10:00:00Z "$S" "$runs/new" close >/dev/null
assert_contains closed-does-not-shadow 'Old goal' "$(hook s1)"
CLAUDE_CODE_SESSION_ID=s1 "$S" "$runs/old" close >/dev/null
assert_eq all-closed-silent '' "$(hook s1)"
CLAUDE_CODE_SESSION_ID=s1 "$S" "$runs/new" resume >/dev/null
assert_contains reopened 'New goal' "$(hook s1)"
echo 'not json' | "$G"; assert_eq bad-input-ok 0 $?
finish

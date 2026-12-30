#!/usr/bin/env bash
# Mock-only setup, ownership naming, reruns and paths with spaces.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
S="$BIN_DIR/../../implementation-orchestration/bin/status-set.sh"
export STATUS_NOW=2026-11-01T10:00:00Z
# Copy the helpers to an installation path with spaces.
tools=$SCRATCH/tools\ with\ spaces
mkdir -p "$tools/herdr-delegates/bin" "$tools/implementation-orchestration/bin"
cp "$BIN_DIR/run-cockpit.sh" "$BIN_DIR/herdr-backend.sh" "$tools/herdr-delegates/bin/"
cp "$S" "$tools/implementation-orchestration/bin/"
C=$tools/herdr-delegates/bin/run-cockpit.sh
fixture() {
  app_fixture
  ui '.spaces += [{id:"sp2",name:"elsewhere",tabs:[{id:"tb9",name:"unrelated",terminals:[]}]}]'
  run=$SCRATCH/$1; mkdir "$run"
  "$S" "$run" init "${2:-fixture}" "${3:-fixture}" 'Make cockpit' >/dev/null
}
own_tab() { ui ".spaces[0].tabs += [{id:\"tb2\",name:\"$1\",terminals:[]}]"; }
fixture 'run with spaces'
out=$("$C" "$run"); assert_eq setup-exit 0 "$?"
assert_contains agent-action 'agent named fixture-overseer' "$out"
assert_contains agent-label 'hc label t1 run.name=fixture-overseer run.prefix=fixture run.role=overseer' "$(cat "$MOCK_LOG")"
assert_contains tab-action 'tab named fixture·cockpit' "$out"
assert_contains workspace-action 'workspace named fixture (was old space)' "$out"
assert_eq meta '{"workspace":"sp1","cockpit_tab":"tb1","overseer_pane":"pa1","overseer_id":"t1"}' "$(jq -c .herdr "$run/status.json")"
assert_eq overseer-registration 'fixture-overseer|overseer|direct|pa1|tb1|open' "$(jq -r '.agents[0]|[.name,.role,.transport,.pane,.tab,.state]|join("|")' "$run/status.json")"
cp "$run/status.json" "$SCRATCH/first-status"; cp "$run/ledger.md" "$SCRATCH/first-ledger"
: >"$MOCK_LOG"
export STATUS_NOW=2026-11-01T11:00:00Z
out=$("$C" "$run"); assert_eq rerun-exit 0 "$?"
assert_eq rerun-noop 'cockpit unchanged' "$out"
cmp -s "$SCRATCH/first-status" "$run/status.json"; assert_eq no-status-write-on-rerun 0 "$?"
cmp -s "$SCRATCH/first-ledger" "$run/ledger.md"; assert_eq no-ledger-write-on-rerun 0 "$?"
assert_eq no-rerun-mutations 0 "$(grep -Ec 'herdr-app do |hc label|hc run ' "$MOCK_LOG")"
# A successor in another terminal takes the run over in the same workspace.
core '. + [.[0]|.address="t2"|.labels={}]'
ui '.spaces[0].tabs[0].terminals[0] |= (.terminal="t2"|.pane="pa2")'
HC_TERMINAL_ID=t2 "$C" "$run" >/dev/null; assert_eq takeover-exit 0 "$?"
assert_eq takeover-ids 't2|pa2' "$(jq -r '.herdr|[.overseer_id,.overseer_pane]|join("|")' "$run/status.json")"
assert_eq exactly-one-overseer 1 "$(jq '[.agents[]|select(.name=="fixture-overseer")]|length' "$run/status.json")"
fixture own-only; own_tab 'fixture·N1'
assert_contains own-only-renames 'workspace named fixture' "$("$C" "$run")"
# The workspace is named after the run, not the short agent prefix.
fixture readable 2026-11-01-readable-workspace-names rwn
out=$("$C" "$run")
assert_contains readable-workspace 'workspace named readable-workspace-names (was old space)' "$out"
assert_contains readable-agent-prefix 'agent named rwn-overseer' "$out"
assert_contains readable-tab-prefix 'tab named rwn·cockpit' "$out"
fixture shared; own_tab 'another-run·N1'
assert_contains shared-message 'workspace unchanged: shared with other runs' "$("$C" "$run")"
assert_eq no-shared-rename 0 "$(grep -c 'space.rename' "$MOCK_LOG")"
HC_TERMINAL_ID=hidden "$C" "$run" >/dev/null 2>&1; assert_eq outside-the-window 1 "$?"
HC_TERMINAL_ID='' "$C" "$run" >/dev/null 2>&1; assert_eq no-session 1 "$?"
ui '.spaces[0].id="sp7"'; "$C" "$run" >/dev/null 2>&1; assert_eq wrong-workspace 1 "$?"
"$C" "$run" --unknown >/dev/null 2>&1; assert_eq usage-extra 2 "$?"
finish

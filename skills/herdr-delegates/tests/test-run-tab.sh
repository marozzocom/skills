#!/usr/bin/env bash
# Recorded workspace, server-wide label collision and result IDs.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
T="$BIN_DIR/run-tab.sh"
app_fixture
run=$SCRATCH/run; mkdir "$run"
echo '{"prefix":"fixture","herdr":{"workspace":"sp1"}}' >"$run/status.json"
ui '.spaces += [{id:"sp2",name:"other",tabs:[{id:"tbx",name:"fixture·N1",terminals:[]}]}]'
"$T" "$run" N1 "$SCRATCH" >/dev/null 2>&1; assert_eq collision-any-workspace 1 "$?"
assert_eq no-collision-create 0 "$(grep -c 'tab.new' "$MOCK_LOG")"
out=$("$T" "$run" N2 "$SCRATCH/a cwd with spaces"); assert_eq create-exit 0 "$?"
assert_eq result-ids 'tab=tbnew1 pane=proottbnew1' "$out"
assert_contains workspace-cwd-label "tab.new --space sp1 --folder $SCRATCH/a cwd with spaces --name fixture·N2" "$(cat "$MOCK_LOG")"
"$T" "$run" N2 "$SCRATCH" >/dev/null 2>&1; assert_eq repeated-label-refused 1 "$?"
echo 1 >"$APP_SCENARIO/tab.new.exit"
"$T" "$run" N4 "$SCRATCH" >/dev/null 2>&1; assert_eq create-failure 1 "$?"
echo '{"prefix":"fixture"}' >"$run/status.json"
out=$("$T" "$run" N3 "$SCRATCH" 2>&1); assert_eq missing-workspace 1 "$?"
assert_contains setup-hint 'run run-cockpit.sh first' "$out"
echo '{"herdr":{"workspace":"sp1"}}' >"$run/status.json"
"$T" "$run" N3 "$SCRATCH" >/dev/null 2>&1; assert_eq missing-prefix 1 "$?"
"$T" "$run" >/dev/null 2>&1; assert_eq missing-args 2 "$?"
"$T" "$run" '' "$SCRATCH" >/dev/null 2>&1; assert_eq empty-group 2 "$?"
finish

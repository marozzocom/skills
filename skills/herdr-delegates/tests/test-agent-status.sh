#!/usr/bin/env bash
# agent-status.sh: status line, last N non-empty screen lines, validation.
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
A="$BIN_DIR/agent-status.sh"
app_fixture
core '.[0].name="impl"|.[0].status.state="working"'
{ for i in $(seq 1 200); do echo "line $i"; done; echo "last real line"; echo; echo "   "; } >"$HC_SCENARIO/pane.txt"
out=$("$A" impl 2>&1); assert_eq default-exit 0 "$?"
assert_eq default-output $'impl: working kind=fixture pane=pa1\n  | last real line' "$out"
assert_contains screen-only 'hc read impl --lines 0 --json' "$(cat "$MOCK_LOG")"
assert_eq three-lines $'impl: working kind=fixture pane=pa1\n  | line 199\n  | line 200\n  | last real line' "$("$A" impl 3 2>&1)"
for bad in 0 abc -1 500; do "$A" impl "$bad" >/dev/null 2>&1; assert_eq "rejected-$bad" 2 "$?"; done
"$A" nobody >/dev/null 2>&1; assert_eq unknown-agent 1 "$?"
finish

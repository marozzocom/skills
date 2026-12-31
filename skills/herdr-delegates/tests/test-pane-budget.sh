#!/usr/bin/env bash
# Pane selection, reservations, environment thresholds and failure codes.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
P="$BIN_DIR/pane-budget.sh"
app_fixture
size() { core ".[0].cols=$1|.[0].rows=$2"; }
size 158 71
assert_eq default 'budget=2 cols=1 rows=2 width=158 height=71' "$("$P")"
assert_eq reserve 'budget=2 cols=1 rows=2 width=158 height=71' "$("$P" --reserve-rows 10)"
assert_eq reserve-costs-a-row 'budget=1 cols=1 rows=1 width=158 height=71' "$("$P" --reserve-rows 12)"
core '. + [.[0]|.address="t2"|.cols=320|.rows=80]'
ui '.spaces[0].tabs[0].terminals += [{terminal:"t2",pane:"pa2",status:"idle",app:"fixture",name:null,sub_agents:[]}]'
assert_eq explicit-pane-capped 'budget=4 cols=3 rows=2 width=320 height=80' "$("$P" --pane pa2)"
size 90 20
assert_eq small 'budget=1 cols=1 rows=1 width=90 height=20' "$("$P")"
assert_eq exhausted-reservation 'budget=1 cols=1 rows=1 width=90 height=20' "$("$P" --reserve-rows 90)"
assert_eq env-overrides 'budget=4 cols=2 rows=2 width=90 height=20' "$(PANE_MIN_COLS=40 PANE_MIN_ROWS=10 "$P")"
for undrawn in '200 120' '120 40'; do
  # shellcheck disable=SC2086
  size $undrawn; assert_eq "undrawn-$undrawn" 'budget=1 cols=1 rows=1 width=unknown height=unknown' "$("$P")"
done
"$P" --pane absent >/dev/null 2>&1; assert_eq absent-pane 1 "$?"
for args in '--reserve-rows -1' '--reserve-rows nope' '--pane' '--other x'; do
  # shellcheck disable=SC2086
  "$P" $args >/dev/null 2>&1; assert_eq "usage-$args" 2 "$?"
done
PANE_MIN_COLS=0 "$P" >/dev/null 2>&1; assert_eq bad-env 2 "$?"
echo 1 >"$HC_SCENARIO/get.exit"
"$P" >/dev/null 2>&1; assert_eq herdr-fails 1 "$?"
finish

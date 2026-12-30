#!/usr/bin/env bash
# run-prefix.sh: slug sanitizing, the 12-char cut, and suffixing when a live
# agent, run label, tab or workspace already carries the prefix.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
P="$BIN_DIR/run-prefix.sh"
app_fixture
core '[("overseer","sdlgen-overseer","sdlgen-2-impl","auth",null) as $n | .[0]|.name=$n|.address=($n // "t1")]'
assert_eq free-slug billing "$("$P" billing)"
assert_eq sanitized candidate-co "$("$P" "Candidate  Composition!")"
assert_eq no-trailing-dash abcdefghijk "$("$P" "abcdefghijk-lmn")"
assert_eq taken-by-role sdlgen-3 "$("$P" sdlgen)"
assert_eq taken-exact auth-2 "$("$P" auth)"
assert_eq prefix-not-substring over "$("$P" over)"
ui '.spaces[0].tabs = [("billing·cockpit","billing-2","billboard·N1") as $n | {id:$n,name:$n,terminals:[]}] | .spaces += [("billing-3","billing-4-other") as $n | {id:$n,name:$n,tabs:[]}]'
assert_eq tab-and-workspace-collisions billing-4 "$("$P" billing)"
assert_eq tab-prefix-not-substring bill "$("$P" bill)"
app_fixture
core '.[0].name="fixture-overseer"|.[0].labels["run.prefix"]="fixture-2"'
assert_eq names-and-labels fixture-3 "$("$P" fixture)"
"$P" >/dev/null 2>&1; assert_eq empty-usage 2 "$?"
"$P" "---" >/dev/null 2>&1; assert_eq no-alnum-usage 2 "$?"
echo 'bad json' >"$APP_SCENARIO/ls.json"
"$P" fresh >/dev/null 2>&1; assert_eq window-list-failure 1 "$?"
out=$(HC_TERMINAL_ID='' "$P" billing 2>&1); assert_eq no-session-exit 1 "$?"
assert_contains no-session-msg 'agent list failed' "$out"
finish

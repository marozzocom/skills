#!/usr/bin/env bash
# resolve-thread.sh: an unsigned message is refused before anything is posted.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
R="$BIN_DIR/resolve-thread.sh"
mock="$SCRATCH/ghbin"; mkdir "$mock"; log="$SCRATCH/gh.log"; : >"$log"
cat >"$mock/gh" <<'M'
#!/bin/sh
printf '%s\n' "$*" >>"$GH_LOG"
case $* in *reviewThreads*) echo THREAD1 ;; esac
M
chmod +x "$mock/gh"; export PATH="$mock:$PATH" GH_LOG="$log"
"$R" o/r 7 11 "Fixed in abc." >/dev/null 2>&1; assert_eq unsigned-refused 2 $?
"$R" o/r 7 11 $'🤖 Agent: x\nFixed in abc.' >/dev/null 2>&1; assert_eq signature-must-be-last 2 $?
"$R" o/r 7 11 '🤖 Agent: x' >/dev/null 2>&1; assert_eq signature-alone-refused 2 $?
"$R" o/r 7 11 $'\n🤖 Agent: x\n' >/dev/null 2>&1; assert_eq padded-signature-alone-refused 2 $?
assert_eq nothing-posted "" "$(cat "$log")"
out=$("$R" o/r 7 11 $'Fixed in abc.\n\n🤖 Agent: x\n'); assert_eq signed-exit 0 $?
assert_contains signed-resolves "RESOLVED: thread THREAD1" "$out"
assert_contains signed-posted "Fixed in abc." "$(cat "$log")"
out=$("$R" o/r 7 11 '✨' --no-resolve); assert_eq sparkle-exit 0 $?
assert_contains sparkle-left-open "REPLIED (left open)" "$out"
finish

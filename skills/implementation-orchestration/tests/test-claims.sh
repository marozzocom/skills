#!/usr/bin/env bash
# Footprint claims: prefix overlap at path boundaries, per repo, release frees.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
C="$BIN_DIR/claims.sh"
export XDG_STATE_HOME="$SCRATCH/state"
out=$("$C" claim run-a owner/repo packages/ui/ convex/schema.ts); assert_eq claim-a-exit 0 $?
assert_contains claim-a-out "claimed run-a" "$out"
out=$("$C" claim run-b owner/repo packages/ui/src/chip.tsx); code=$?
assert_eq nested-file-overlaps 3 "$code"
assert_contains overlap-names-run "run-a packages/ui/ packages/ui/src/chip.tsx" "$out"
"$C" claim run-b owner/repo packages/ui-manifest/ >/dev/null; assert_eq sibling-prefix-is-not-overlap 0 $?
"$C" claim run-c owner/repo convex/schema.tsx >/dev/null; assert_eq similar-file-is-not-overlap 0 $?
"$C" claim run-d other/repo packages/ui/ >/dev/null; assert_eq other-repo-is-independent 0 $?
"$C" check owner/repo ./convex/ >/dev/null; assert_eq check-dir-covers-file 3 $?
"$C" claim run-a owner/repo packages/ui/ >/dev/null; assert_eq reclaim-replaces-own 0 $?
"$C" release run-a >/dev/null
"$C" claim run-e owner/repo packages/ui/src/chip.tsx >/dev/null; assert_eq release-frees 0 $?
assert_not_contains list-after-release "run-a" "$("$C" list)"
# A lock held by another writer: fail without reading, writing, or unlocking.
D="$XDG_STATE_HOME/implementation-orchestration"
cp "$D/claims.json" "$SCRATCH/before.json"; mkdir "$D/claims.lock"
out=$(CLAIMS_LOCK_TRIES=2 "$C" claim run-f owner/repo docs/ 2>&1); assert_eq held-lock-fails 1 $?
assert_contains held-lock-says-so "claims lock busy" "$out"
assert_eq held-lock-survives 0 "$([ -d "$D/claims.lock" ]; echo $?)"
assert_eq held-lock-file-untouched 0 "$(cmp -s "$D/claims.json" "$SCRATCH/before.json"; echo $?)"
rmdir "$D/claims.lock"
# Concurrent claims from an empty store: disjoint ones all survive, and
# overlapping ones produce exactly one winner.
export XDG_STATE_HOME="$SCRATCH/state2"
for i in 1 2 3 4 5 6; do "$C" claim "par-$i" owner/repo "dir$i/" >/dev/null & done; wait
assert_eq concurrent-disjoint-all-kept 6 "$("$C" list | grep -c '^par-')"
export XDG_STATE_HOME="$SCRATCH/state3"
for i in 1 2 3 4; do { "$C" claim "same-$i" owner/repo shared/ >/dev/null; echo $? >"$SCRATCH/rc.$i"; } & done; wait
assert_eq concurrent-overlap-one-winner 1 "$(cat "$SCRATCH"/rc.? | grep -c '^0$')"
assert_eq concurrent-overlap-rest-conflict 3 "$(cat "$SCRATCH"/rc.? | grep -c '^3$')"
assert_eq lock-released 1 "$([ -d "$XDG_STATE_HOME/implementation-orchestration/claims.lock" ]; echo $?)"
finish

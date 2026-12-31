#!/usr/bin/env bash
# Inventory, readiness, messages, the agent limit and fail-closed behaviour.
. "$(dirname "$0")/lib.sh"
H=$BIN_DIR/herdr-backend.sh
out=$("$H" agents 2>&1); assert_eq no-session 1 "$?"
assert_contains no-session-message 'not inside a Herdr desktop session' "$out"
HERDR_ENV=1 "$H" agents >/dev/null 2>&1; assert_eq terminal-herdr-is-no-session 1 "$?"
assert_eq no-session-no-calls '' "$(cat "$MOCK_LOG")"

app_fixture
assert_eq app-self '{"id":"t1","pane":"pa1","tab":"tb1","space":"sp1"}' "$("$H" self)"
assert_eq app-missing-self '{"id":"hidden","pane":null,"tab":null,"space":null}' "$(HC_TERMINAL_ID=hidden "$H" self)"
assert_eq app-agent-null-name null "$("$H" agents | jq -r '.[0].name')"
assert_eq app-agent-status idle "$("$H" agents | jq -r '.[0].status')"
assert_eq app-age-null null "$("$H" agents | jq -r '.[0].status_age_s')"
assert_eq app-tabs '[{"id":"tb1","label":"old tab","space":"sp1"}]' "$("$H" tabs)"
assert_eq app-spaces '[{"id":"sp1","label":"old space"}]' "$("$H" spaces)"
assert_eq app-panes 'pa1|tb1|sp1|t1|fixture|idle' "$("$H" panes | jq -r '.[0]|[.id,.tab,.space,.terminal,.agent,.status]|join("|")')"
assert_eq app-geometry '114 31' "$("$H" geometry)"
"$H" rename-self fixture-overseer
assert_eq app-prefixes '["fixture"]' "$("$H" prefixes)"
assert_contains app-labels 'hc label t1 run.name=fixture-overseer run.prefix=fixture run.role=overseer' "$(cat "$MOCK_LOG")"
"$H" rename-tab tb1 Label; "$H" rename-space sp1 Space
assert_eq app-renamed-tab Label "$("$H" tabs | jq -r '.[0].label')"
assert_eq app-renamed-space Space "$("$H" spaces | jq -r '.[0].label')"
assert_eq app-tab-new 'tab=tbnew1 pane=proottbnew1' "$("$H" tab-new sp1 'fixture·N1' "$SCRATCH")"
assert_eq app-root-default unknown "$("$H" geometry proottbnew1)"
jq '.[1].foreground={name:"zsh",argv:["/bin/zsh","-l"]}' "$HC_SCENARIO/terminals.json" >"$SCRATCH/core"
mv "$SCRATCH/core" "$HC_SCENARIO/terminals.json"
assert_eq app-start tnew1 "$("$H" start fixture-impl tool "$SCRATCH" --pane proottbnew1 --timeout 2 -- --pin 'two words')"
assert_contains app-command 'hc run --bg --name fixture-impl --cwd' "$(cat "$MOCK_LOG")"
assert_contains app-native-args '-- tool --pin two words' "$(cat "$MOCK_LOG")"
assert_contains app-root-removed 'hc rm roottbnew1' "$(cat "$MOCK_LOG")"
assert_eq app-default-geometry unknown "$("$H" geometry ptnew1)"
assert_eq sole-adopted-pane 1 "$("$H" panes | jq '[.[]|select(.tab=="tbnew1")]|length')"
assert_eq app-second-start tnew2 "$("$H" start fixture-review tool "$SCRATCH" --tab tbnew1 --space sp1 --timeout 2 --)"
assert_eq app-no-agent-root-disposal 1 "$(grep -c '^hc kill roottbnew1$' "$MOCK_LOG")"
assert_eq app-prompt started=true "$("$H" prompt fixture-impl text)"
echo '{"started":false,"status":"idle","turn":0}' >"$HC_SCENARIO/send.json"
assert_eq app-prompt-false started=false "$("$H" prompt fixture-impl text)"
echo '{"started":null,"status":null,"turn":0}' >"$HC_SCENARIO/send.json"
assert_eq app-prompt-null started=null "$("$H" prompt fixture-impl text)"
assert_eq app-wait idle "$("$H" wait fixture-impl 2)"
assert_eq app-read-bound '   ' "$("$H" read-tail fixture-impl 1)"
assert_contains app-read-screen-only 'hc read fixture-impl --lines 0 --json' "$(cat "$MOCK_LOG")"
"$H" keys fixture-impl ctrl-c esc
assert_contains app-key-normalization 'hc keys fixture-impl ctrl+c esc' "$(cat "$MOCK_LOG")"
assert_eq app-tab-full-exit 1 "$(PANE_MAX_AGENTS=1 "$H" start extra tool "$SCRATCH" --tab tb1 --space sp1 --timeout 1 -- 2>"$SCRATCH/full.err" >/dev/null; echo $?)"
for bad in 0 04 x; do PANE_MAX_AGENTS=$bad "$H" start extra tool "$SCRATCH" --tab tb1 --space sp1 -- >/dev/null 2>&1; assert_eq "app-cap-usage-$bad" 2 "$?"; done
assert_contains app-tab-full-message 'already holds' "$(cat "$SCRATCH/full.err")"
assert_not_contains app-tab-full-starts-nothing 'name extra' "$(cat "$MOCK_LOG")"
assert_contains app-callback 'end your turn' "$("$H" callback-line)"
"$H" callback-line fixture >/dev/null 2>&1; assert_eq callback-usage 2 "$?"
assert_eq app-tell "$("$H" prompt fixture-impl x)" "$("$H" tell fixture-impl 'Fix it.')"
assert_contains app-tell-text 'hc send fixture-impl Fix it.'$'\n\n''Write the report/questions file' "$(cat "$MOCK_LOG")"
for verb in prompt tell; do
  : >"$MOCK_LOG"
  "$H" $verb other-overseer hello >/dev/null 2>&1; assert_eq "$verb-overseer-refused" 2 "$?"
  "$H" $verb '' hello >/dev/null 2>&1; assert_eq "$verb-empty-name" 2 "$?"
  "$H" $verb --wait hello >/dev/null 2>&1; assert_eq "$verb-flag-name" 2 "$?"
  assert_eq "$verb-refusal-sends-nothing" 0 "$(grep -c '^hc send' "$MOCK_LOG")"
done
echo 1 >"$HC_SCENARIO/send.exit"
assert_eq send-failure-prints-nothing '|1' "$("$H" tell fixture-impl x 2>/dev/null; echo "|$?")"
rm "$HC_SCENARIO/send.exit"
assert_eq app-rotate tnew3 "$("$H" rotate fixture-impl "$SCRATCH" tool -- --pin same)"
assert_contains app-rotate-labels '--label herdr.space=sp1 --label herdr.tab=tbnew1 -- tool --pin same' "$(cat "$MOCK_LOG")"
for bad in "$SCRATCH" "$SCRATCH tool" "$SCRATCH -- --model x"; do
  # shellcheck disable=SC2086
  "$H" rotate fixture-impl $bad >/dev/null 2>&1; assert_eq "rotate-usage-$bad" 2 "$?"
done
for kind in '' -flag; do
  "$H" rotate fixture-impl "$SCRATCH" "$kind" -- --pin x >/dev/null 2>&1; assert_eq "rotate-kind-usage-$kind" 2 "$?"
done
"$H" rotate fixture-impl "$SCRATCH/absent" tool -- --pin x >/dev/null 2>&1; assert_eq rotate-missing-dir 1 "$?"
assert_eq rotate-refusals-keep-agent live "$(hc get fixture-impl | jq -r .state)"
"$H" close fixture-review
assert_contains app-close-kill 'hc kill tnew2' "$(cat "$MOCK_LOG")"
assert_contains app-close-rm 'hc rm tnew2' "$(cat "$MOCK_LOG")"
# Missing native OSC state is never fabricated from the ls status.
jq '.[0].status=null|.[0].reported=false' "$HC_SCENARIO/terminals.json" >"$SCRATCH/core"
mv "$SCRATCH/core" "$HC_SCENARIO/terminals.json"
assert_eq silent-status null "$("$H" agents | jq -r '.[0].status')"
echo null >"$HC_SCENARIO/run-status.json"
stdout=$("$H" start silent tool "$SCRATCH" --tab tb1 --timeout 1 -- 2>"$SCRATCH/held.err")
assert_eq silent-never-ready 4 "$?"
assert_eq silent-no-stdout '' "$stdout"; out=$(cat "$SCRATCH/held.err")
assert_eq silent-kept-live live "$(hc get silent | jq -r .state)"
assert_contains silent-reason 'timed out, unreported' "$out"
echo '{"app":"fixture","state":"blocked"}' >"$HC_SCENARIO/run-status.json"
stdout=$("$H" start blocked tool "$SCRATCH" --tab tb1 --timeout 1 -- 2>"$SCRATCH/held.err")
assert_eq blocked-kept-exit 4 "$?"
assert_eq blocked-no-stdout '' "$stdout"; out=$(cat "$SCRATCH/held.err")
assert_contains blocked-reason 'blocked is not ready (blocked); kept open' "$out"
assert_contains blocked-screen '  | last real line' "$out"
assert_eq blocked-kept-live live "$(hc get blocked | jq -r .state)"
stdout=$("$H" rotate blocked "$SCRATCH" tool -- --pin x 2>/dev/null); assert_eq rotate-blocked-exit 4 "$?"
assert_eq rotate-blocked-no-stdout '' "$stdout"
assert_eq rotate-blocked-kept-live live "$(hc get blocked | jq -r .state)"
"$H" close blocked; "$H" close silent
echo '{"app":"fixture","state":"done"}' >"$HC_SCENARIO/run-status.json"
assert_eq done-ready tnew7 "$("$H" start 'done' tool "$SCRATCH" --tab tb1 --timeout 1 --)"
touch "$HC_SCENARIO/no-adoption"
out=$("$H" start hidden tool "$SCRATCH" --tab tb1 --timeout 1 -- 2>&1)
assert_eq adoption-required 1 "$?"
assert_contains adoption-reason 'not adopted into tab' "$out"
"$H" unsupported >/dev/null 2>&1; assert_eq app-unsupported 3 "$?"
"$H" start bad tool "$SCRATCH" --pane pa1 --tab tb1 -- >/dev/null 2>&1; assert_eq app-start-usage 2 "$?"
# A shell with a foreground command must remain visible.
app_fixture
"$H" tab-new sp1 'fixture·busy' "$SCRATCH" >/dev/null
jq '.[1].foreground={name:"python3",argv:["python3","job.py"]}' "$HC_SCENARIO/terminals.json" >"$SCRATCH/core"
mv "$SCRATCH/core" "$HC_SCENARIO/terminals.json"
assert_eq busy-root-start tnew1 "$("$H" start busy tool "$SCRATCH" --tab tbnew1 --space sp1 --timeout 2 --)"
assert_eq busy-root-not-killed 0 "$(grep -c '^hc kill roottbnew1$' "$MOCK_LOG")"
app_fixture
echo null >"$HC_SCENARIO/run-status.json"
echo '{"app":"fixture","state":"idle"}' >"$HC_SCENARIO/wait-promote.json"
touch "$HC_SCENARIO/delay-adoption"
assert_eq waits-for-reported-status tnew1 "$("$H" start delayed tool "$SCRATCH" --tab tb1 --timeout 3 --)"
assert_contains readiness-wait 'hc wait tnew1 --timeout' "$(cat "$MOCK_LOG")"
assert_eq adopted-after-delay tb1 "$("$H" agents | jq -r '.[]|select(.id=="tnew1")|.tab')"
# Blank or malformed CLI responses fail without falling through to a real command.
echo 1 >"$HC_SCENARIO/get.exit"
"$H" agents >/dev/null 2>&1; assert_eq app-get-failure 1 "$?"
rm "$HC_SCENARIO/get.exit"
echo '{}' >"$HC_SCENARIO/ls.response.json"
"$H" prefixes >/dev/null 2>&1; assert_eq app-malformed-ls 1 "$?"
# The agent limit: default 4, by --tab or --pane, shells not counted.
fill() { # AGENTS SHELLS -> tab tb1 with that many
  app_fixture
  jq --argjson a "$1" --argjson s "$2" '.spaces[0].tabs[0].terminals = ([range($a) | {terminal:"a\(.)",pane:"pa\(.)",status:"idle",app:"fixture",name:null,sub_agents:[]}] + [range($s) | {terminal:"s\(.)",pane:"ps\(.)",status:null,app:null,name:null,sub_agents:[]}])' "$APP_SCENARIO/ls.json" >"$SCRATCH/ls" && cp "$SCRATCH/ls" "$APP_SCENARIO/ls.json"
  jq -n --argjson a "$1" --argjson s "$2" '[range($a) | {address:"a\(.)",agent:"fixture",argv:["fixture"],name:null,parent:null,state:"live",cols:114,rows:31,reported:true,status:{app:"fixture",state:"idle"},title:"",cwd:"/tmp",labels:{},turn:0}] + [range($s) | {address:"s\(.)",agent:null,argv:["zsh"],name:null,parent:null,state:"live",cols:114,rows:31,reported:false,status:null,title:"",cwd:"/tmp",labels:{},turn:0}]' >"$HC_SCENARIO/terminals.json"
}
# "no" only when the start got as far as launching the agent.
refused() { : >"$MOCK_LOG"; case $("$H" start extra tool "$SCRATCH" "$@" --timeout 1 -- 2>&1 >/dev/null) in *'already holds'*) echo yes ;; *) if grep -qE '^hc run .*--name extra' "$MOCK_LOG"; then echo no; else echo error; fi ;; esac; }
fill 4 0; assert_eq cap-default-fifth yes "$(refused --tab tb1 --space sp1)"
fill 3 2; assert_eq cap-default-fourth-with-shells no "$(refused --tab tb1 --space sp1)"
fill 4 1; assert_eq cap-by-pane yes "$(refused --pane ps0)"
fill 4 0; assert_eq cap-by-agent-pane yes "$(refused --pane pa0)"
fill 3 1; assert_eq cap-by-pane-room no "$(refused --pane ps0)"
echo 'bad json' >"$APP_SCENARIO/ls.json"
"$H" start extra tool "$SCRATCH" --tab tb1 --space sp1 -- >/dev/null 2>"$SCRATCH/full.err"; assert_eq cap-uncountable-exit 1 "$?"
assert_contains cap-uncountable 'cannot count' "$(cat "$SCRATCH/full.err")"
finish

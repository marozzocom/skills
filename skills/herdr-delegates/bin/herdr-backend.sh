#!/usr/bin/env bash
# herdr-backend.sh VERB [ARGS] — the only script that calls the Herdr desktop
# app's CLIs (hc, herdr-app); bash 3.2. Mutators print nothing unless stated.
# self: {id,pane,tab,space} of the caller; null pane means not in the window.
# agents: [{name,id,pane,tab,space,kind,status,status_age_s,title}]; status
#   stays null when the CLI reports none.
# tabs: [{id,label,space}]; spaces: [{id,label}]; prefixes: [string].
# panes: [{id,tab,space,terminal,agent,status,cwd}] (cwd may be null).
# geometry [ID]: "cols rows", or unknown before the window draws it.
# rename-self NAME: labels the caller's terminal as the run's overseer.
# rename-tab ID LABEL / rename-space ID LABEL.
# tab-new SPACE LABEL CWD: tab=<id> pane=<id>, once the window shows it.
# start NAME KIND CWD (--pane P|--tab T [--space S]) [--timeout SECONDS]
#   -- ARGS: the address, once the agent reports idle/done and is in the tab.
#   KIND is the executable. Refuses a tab that already holds PANE_MAX_AGENTS
#   (4) agents. Removes the tab's idle, unnamed root shell. Exit 4: the
#   agent stopped at a question or never reported ready; it is kept, and its
#   screen is on stderr. On any other failure the terminal is removed.
# prompt NAME TEXT: started=true|false|null. Refuses NAME *-overseer: a human
#   may be typing there.
# tell NAME TEXT: prompt, with the callback instruction appended.
# callback-line: that instruction, for a brief.
# wait NAME SECONDS: the final status, or the reason (timeout/message/
#   not_started) and exit 1.
# read-tail NAME N: the last N screen lines. keys NAME KEY…
# close PANE_ID|NAME|ADDRESS: kills and removes the terminal.
# rotate NAME CWD KIND -- ARGS: replaces the agent's terminal in the same tab
#   under the same name; prints the new address (the pane id changes too).
# Exit: 0 success, 1 runtime/session/readiness failure, 2 usage, 3 unknown verb,
# 4 start or rotate left an agent waiting for an answer.
set -Eeuo pipefail
trap 'exit 1' ERR
usage() { echo "usage: herdr-backend.sh VERB [ARGS]" >&2; exit 2; }
fail() { echo "$*" >&2; exit 1; }
[ $# -gt 0 ] || usage
verb=$1; shift
[ -n "${HC_TERMINAL_ID:-}" ] || fail "not inside a Herdr desktop session (HC_TERMINAL_ID is unset)"
callback='Write the report/questions file named in the brief, then end your turn. The overseer is watching your turn state.'
app_panes() {
  local core; core=$(hc ls --json) || return 1
  herdr-app ls | jq -ce --argjson core "$core" '[.spaces[] as $s | $s.tabs[] as $t | $t.terminals[] |
    {id:.pane,tab:$t.id,space:$s.id,terminal:.terminal,agent:.app,status:.status,
     cwd:(.terminal as $id|[$core.terminals[]|select(.address==$id)][0].cwd)}]'
}
abort_start() {
  local id=$1; shift
  hc kill "$id" >/dev/null 2>&1 || true
  hc rm "$id" >/dev/null 2>&1 || true
  fail "$*"
}
held_start() { # ADDRESS NAME REASON: keep the terminal for the overseer to answer
  { echo "start: $2 is not ready ($3); kept open. Answer it with keys, or close it. Screen:"
    hc read "$1" --lines 0 --json | jq -r '.text' | grep -v '^[[:space:]]*$' | tail -n 15 | cut -c1-200 | sed 's/^/  | /'; } >&2 || true
  exit 4
}
start_app() {
  local name=$1 kind=$2 cwd=$3 pane=$4 tab=$5 space=$6 timeout=$7; shift 7
  local inventory root='' before detail created id deadline state remaining adopted
  inventory=$(app_panes)
  if [ -n "$pane" ]; then
    before=$(jq -ce --arg p "$pane" '[.[]|select(.id==$p)][0] // error("pane not in window")' <<<"$inventory")
    tab=$(jq -r .tab <<<"$before"); space=$(jq -r .space <<<"$before")
  elif [ -z "$space" ]; then
    before=$(herdr-app ls | jq -ce --arg t "$tab" --arg s "$space" \
      '[.spaces[]|select($s=="" or .id==$s)|. as $s|.tabs[]|select(.id==$t)|{space:$s.id}][0] // error("tab not in window")')
    space=$(jq -r .space <<<"$before")
  fi
  before=$(jq -c --arg t "$tab" '[.[]|select(.tab==$t)]' <<<"$inventory")
  if [ "$(jq length <<<"$before")" = 1 ]; then
    root=$(jq -r '.[0].terminal' <<<"$before")
  fi
  created=$(hc run --bg --name "$name" --cwd "$cwd" --label "herdr.space=$space" --label "herdr.tab=$tab" -- "$kind" "$@")
  id=$(jq -er '.address|strings|select(length>0)' <<<"$created")
  deadline=$((SECONDS + timeout))
  while :; do
    detail=$(hc get "$id" --json) || abort_start "$id" "$name readiness query failed"
    state=$(jq -r 'if (.status|type)=="object" then .status.state else .status end // "unreported"' <<<"$detail") || abort_start "$id" "$name invalid readiness response"
    if jq -e '.reported==true and (.status.state=="idle" or .status.state=="done")' <<<"$detail" >/dev/null; then break; fi
    case $state in blocked) held_start "$id" "$name" blocked ;; error) abort_start "$id" "$name not ready: error" ;; esac
    [ "$(jq -r .state <<<"$detail")" != finished ] || abort_start "$id" "$name exited before readiness"
    remaining=$((deadline - SECONDS)); [ "$remaining" -gt 0 ] || held_start "$id" "$name" "timed out, $state"
    hc wait "$id" --timeout "$remaining" >/dev/null || abort_start "$id" "$name readiness wait failed"
    [ "$SECONDS" -lt "$deadline" ] || held_start "$id" "$name" "timed out, $state"
  done
  while :; do
    inventory=$(app_panes) || abort_start "$id" "$name adoption query failed"
    adopted=$(jq -r --arg id "$id" --arg t "$tab" --arg s "$space" 'any(.[];.terminal==$id and .tab==$t and .space==$s)' <<<"$inventory") || abort_start "$id" "$name invalid adoption response"
    [ "$adopted" != true ] || break
    [ "$SECONDS" -lt "$deadline" ] || abort_start "$id" "$name not adopted into tab $tab"
    sleep 0.1
  done
  if [ -n "$root" ] && jq -e --arg t "$tab" --arg r "$root" \
    '[.[]|select(.tab==$t)]|length==2 and any(.[];.terminal==$r)' <<<"$inventory" >/dev/null; then
    # Recheck after adoption: the user may have used the root during startup.
    detail=$(hc get "$root" --json)
    if jq -e '.state=="live" and .name==null and .reported!=true and .status==null and
      (.argv[0]|split("/")|last|test("^(sh|bash|zsh|fish|dash|ksh)$")) and
      (.foreground!=null) and (.foreground==null or (.foreground.name|test("^(sh|bash|zsh|fish|dash|ksh)$")))' <<<"$detail" >/dev/null; then
      hc kill "$root" >/dev/null
      hc rm "$root" >/dev/null
    fi
  fi
  printf '%s\n' "$id"
}
case $verb in
  self)
    [ $# -eq 0 ] || usage
    app_panes | jq -c --arg id "$HC_TERMINAL_ID" '[.[]|select(.terminal==$id)][0] |
      {id:$id,pane:.id,tab:.tab,space:.space}' ;;
  prefixes)
    [ $# -eq 0 ] || usage
    list=$(hc ls --json); labels='[]'
    jq -e ' .terminals|type=="array"' <<<"$list" >/dev/null
    while IFS= read -r id; do
      if detail=$(hc get "$id" --json); then :
      else rc=$?; [ "$rc" -eq 3 ] && continue; exit 1; fi
      labels=$(jq -cn --argjson a "$labels" --argjson d "$detail" '$a + [$d.labels["run.prefix"]|strings]')
    done < <(jq -r '.terminals[].address' <<<"$list")
    echo "$labels" ;;
  agents)
    [ $# -eq 0 ] || usage
    list=$(hc ls --json); inventory=$(app_panes); agents='[]'
    jq -e '.terminals|type=="array"' <<<"$list" >/dev/null
    while IFS= read -r id; do
      if detail=$(hc get "$id" --json); then :
      else rc=$?; [ "$rc" -eq 3 ] && continue; exit 1; fi
      agents=$(jq -cn --argjson a "$agents" --argjson d "$detail" --argjson ls "$list" --argjson p "$inventory" '
        ($ls.terminals[]|select(.address==$d.address)) as $l |
        ([$p[]|select(.terminal==$d.address)][0]) as $p |
        $a + [{name:($d.name // $d.labels["run.name"] // $l.name),id:$d.address,pane:$p.id,tab:$p.tab,space:$p.space,
          kind:($d.agent // $l.agent),status:(if ($d.status|type)=="object" then $d.status.state else $d.status end),
          status_age_s:(if $d.status_ms then ([0,(now-$d.status_ms/1000)]|max) else null end),title:$d.title}]')
    done < <(jq -r '.terminals[].address' <<<"$list")
    echo "$agents" ;;
  tabs) [ $# -eq 0 ] || usage; herdr-app ls | jq -ce '[.spaces[] as $s|$s.tabs[]|{id,label:.name,space:$s.id}]' ;;
  spaces) [ $# -eq 0 ] || usage; herdr-app ls | jq -ce '[.spaces[]|{id,label:.name}]' ;;
  panes) [ $# -eq 0 ] || usage; app_panes ;;
  geometry)
    [ $# -le 1 ] || usage; id=${1:-}
    if [ -z "$id" ]; then id=$HC_TERMINAL_ID
    else inventory=$(app_panes); id=$(jq -r --arg id "$id" '[.[]|select(.id==$id)][0].terminal // $id' <<<"$inventory"); fi
    # The core's own defaults mean the window has not drawn the pane yet.
    hc get "$id" --json | jq -er 'if (.cols==200 and .rows==120) or (.cols==120 and .rows==40) then "unknown"
      elif (.cols|type)=="number" and (.rows|type)=="number" then "\(.cols) \(.rows)" else error("geometry unavailable") end' ;;
  rename-self)
    [ $# -eq 1 ] || usage
    hc label "$HC_TERMINAL_ID" "run.name=$1" "run.prefix=${1%-overseer}" run.role=overseer >/dev/null ;;
  rename-tab|rename-space)
    [ $# -eq 2 ] || usage
    herdr-app 'do' "${verb#rename-}.rename" --id "$1" --name "$2" >/dev/null ;;
  tab-new)
    [ $# -eq 3 ] || usage
    created=$(herdr-app 'do' tab.new --space "$1" --folder "$3" --name "$2")
    tab=$(jq -er '.tab|strings' <<<"$created"); id=$(jq -er '.terminal|strings' <<<"$created"); deadline=$((SECONDS+10))
    while :; do
      inventory=$(app_panes); pane=$(jq -r --arg id "$id" '[.[]|select(.terminal==$id)][0].id // ""' <<<"$inventory")
      [ -z "$pane" ] || break
      [ "$SECONDS" -lt "$deadline" ] || fail "tab root not adopted"; sleep 0.1
    done
    echo "tab=$tab pane=$pane" ;;
  start)
    [ $# -ge 5 ] || usage; name=$1; kind=$2; cwd=$3; shift 3; pane=''; tab=''; space=''; timeout=30
    while [ $# -gt 0 ]; do
      case $1 in --) shift; break ;; --pane|--tab|--space|--timeout)
        [ $# -ge 2 ] || usage
        case $1 in --pane) pane=$2 ;; --tab) tab=$2 ;; --space) space=$2 ;; --timeout) timeout=$2 ;; esac; shift 2 ;; *) usage ;; esac
    done
    [ -n "$name" ] && [ -n "$kind" ] && [ -n "$cwd" ] || usage
    case $timeout in ''|*[!0-9]*) usage ;; esac
    [ "$timeout" -gt 0 ] || usage
    { [ -n "$pane" ] && [ -z "$tab" ] && [ -z "$space" ]; } || { [ -n "$tab" ] && [ -z "$pane" ]; } || usage
    max=${PANE_MAX_AGENTS:-4}; case $max in ''|0*|*[!0-9]*) usage ;; esac
    held=$("$0" panes 2>/dev/null | jq -r --arg p "$pane" --arg t "$tab" '
      (if $t != "" then $t else ([.[] | select(.id == $p) | .tab][0] // "") end) as $tab |
      [.[] | select($tab != "" and .tab == $tab and (.agent // "") != "")] | length') || held=''
    [ -n "$held" ] || { echo "start: cannot count the agents in that tab" >&2; exit 1; }
    [ "$held" -lt "$max" ] || { echo "start: that tab already holds $held agents (limit $max); open another with run-tab.sh" >&2; exit 1; }
    start_app "$name" "$kind" "$cwd" "$pane" "$tab" "$space" "$timeout" "$@" ;;
  prompt|tell)
    [ $# -eq 2 ] || usage; text=$2
    [[ $1 =~ ^[a-z][a-z0-9_-]*$ ]] || usage
    case $1 in *-overseer) echo "$verb: never message an overseer: $1" >&2; exit 2 ;; esac
    [ "$verb" = prompt ] || text="$text"$'\n\n'"$callback"
    result=$(hc send "$1" "$text")
    jq -r '"started=\(if .started==true then "true" elif .started==false then "false" else "null" end)"' <<<"$result" ;;
  callback-line) [ $# -eq 0 ] || usage; echo "$callback" ;;
  wait)
    [ $# -eq 2 ] || usage; case $2 in ''|*[!0-9]*) usage ;; esac
    result=$(hc wait "$1" --timeout "$2")
    jq -r 'if .ended==true then .status // .reason else .reason end' <<<"$result"
    jq -e '.ended==true' <<<"$result" >/dev/null || exit 1 ;;
  read-tail)
    [ $# -eq 2 ] || usage; case $2 in ''|*[!0-9]*) usage ;; esac; [ "$2" -gt 0 ] || usage
    hc read "$1" --lines 0 --json | jq -j '.text' | tail -n "$2" ;;
  keys)
    [ $# -ge 2 ] || usage; name=$1; shift; keys=()
    for key in "$@"; do keys+=("${key/ctrl-c/ctrl+c}"); done
    hc keys "$name" "${keys[@]}" >/dev/null ;;
  close)
    [ $# -eq 1 ] || usage
    inventory=$(app_panes); id=$(jq -r --arg id "$1" '[.[]|select(.id==$id)][0].terminal // $id' <<<"$inventory")
    id=$(hc get "$id" --json | jq -er .address); hc kill "$id" >/dev/null; hc rm "$id" >/dev/null ;;
  rotate)
    [ $# -ge 4 ] && [ "$4" = -- ] || usage; name=$1; dir=$2; kind=$3; shift 4
    case $kind in ''|-*) usage ;; esac
    [ -d "$dir" ] || fail "worktree dir does not exist: $dir"
    target=$(cd "$dir" && pwd -P)
    [ $# -gt 0 ] || echo "warning: no native agent args — '$kind' will start on its config default, not an explicit model pin (see environment.md)" >&2
    id=$(hc get "$name" --json | jq -er .address)
    inventory=$(app_panes)
    location=$(jq -ce --arg id "$id" '[.[]|select(.terminal==$id)][0] // error("agent not in window")' <<<"$inventory")
    tab=$(jq -r .tab <<<"$location"); space=$(jq -r .space <<<"$location")
    hc kill "$id" >/dev/null; hc rm "$id" >/dev/null
    start_app "$name" "$kind" "$target" '' "$tab" "$space" 60 "$@" ;;
  *) echo "unknown verb: $verb" >&2; exit 3 ;;
esac

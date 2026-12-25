#!/usr/bin/env bash
# stale-worktrees.sh [REPO_DIR]
# Lists the linked worktrees of REPO_DIR (default: the current directory)
# whose branch has a merged pull request, so a finished run cannot leave
# them behind unnoticed. Read-only: it never removes anything; removal
# follows phase-landing.md §Closeout step 4.
# One line per such worktree:
#   STALE <path> #<pr> <branch>           clean, HEAD is the merged PR's head
#                                         commit, no process has its cwd there
#   KEEP <path> #<pr> <branch> <reason>   dirty | head-differs | in-use |
#                                         locked (git worktree lock) |
#                                         status-failed (git status failed) |
#                                         cwd-unchecked (no lsof or /proc) |
#                                         local-files:<path> (first ignored
#                                         file that is not build output) |
#                                         local-files-unchecked
#   UNKNOWN <path> <branch>               gh could not answer for this branch
# A worktree with no branch, or whose branch has no merged PR from this
# repository (fork PRs do not count), prints nothing. When one branch has
# several merged PRs, the one whose head commit is HEAD decides.
# Ignored files do not make a tree dirty, yet removing the worktree deletes
# them. So any ignored path keeps the tree unless it is build output by name
# (disposable() below) or matches a glob the repository lists with
#   git config --add staleWorktrees.disposable 'apps/*/.generated/'
# node_modules is build output, except its .cache, where sessions keep scratch
# tools and renders: any file there keeps the tree unless a known tool's own
# cache folder holds it. "out" and "build" are not assumed to be build output.
# Limits: handwritten files inside a directory named like build output are not
# seen; "in use" sees only a process whose working directory is inside the
# tree, not one that edits it by absolute path.
# Exit: 0 nothing stale, 3 at least one STALE, 1 git or gh failed (not
# checked — any lines printed are still true), 2 usage.
set -u

[ $# -le 1 ] || { echo "usage: stale-worktrees.sh [REPO_DIR]" >&2; exit 2; }
dir=${1:-.}
fail() { echo "ERROR: $*" >&2; exit 1; }
list=$(git -C "$dir" worktree list --porcelain 2>/dev/null) || fail "not a git repository: $dir"
command -v gh >/dev/null 2>&1 || fail "gh not found"
command -v jq >/dev/null 2>&1 || fail "jq not found"

# One read of every process's working directory; empty when unavailable.
cwds=''; cwd_source=none
if command -v lsof >/dev/null 2>&1 && cwds=$(lsof -d cwd -Fn 2>/dev/null | sed -n 's/^n//p') && [ -n "$cwds" ]; then
  cwd_source=lsof
elif [ -d /proc/self ]; then
  cwds=$(for p in /proc/[0-9]*; do readlink "$p/cwd" 2>/dev/null; done); cwd_source=proc
fi
in_use() { printf '%s\n' "$cwds" | grep -q -x -F -e "$1" || printf '%s\n' "$cwds" | grep -q -F -e "$1/"; }

disposable_globs=$(git -C "$dir" config --get-all staleWorktrees.disposable 2>/dev/null)
disposable() { # <ignored path, directories end in />
  local glob name=${1%/}
  name=${name##*/}
  case $1 in
    .husky/_/*) return 0 ;;
    */) case $name in
      dist|target|coverage|test-results|playwright-report|__pycache__) return 0 ;;
      .tsc-cache|.turbo|.next|.vite|.pytest_cache|.ruff_cache|.mypy_cache|.venv) return 0 ;;
    esac ;;
    *) case $name in .DS_Store|*.tsbuildinfo|*.pyc) return 0 ;; esac ;;
  esac
  while IFS= read -r glob; do
    # shellcheck disable=SC2254 # the configured value is a glob on purpose
    [ -n "$glob" ] && case $1 in $glob) return 0 ;; esac
  done <<<"$disposable_globs"
  return 1
}
# Prints the first ignored path worth keeping; fails when it cannot tell.
local_file() { # <worktree>
  local entries entry cache hit
  entries=$(git -C "$1" ls-files --others --ignored --exclude-standard --directory 2>/dev/null) || return 1
  while IFS= read -r entry; do
    [ -n "$entry" ] || continue
    case $entry in
      node_modules/|*/node_modules/)
        cache=$1/${entry}.cache
        [ -d "$cache" ] || continue
        hit=$(find "$cache" \( -path "$cache/jiti" -o -path "$cache/babel-loader" \
          -o -path "$cache/prettier" -o -path "$cache/turbo" \) -prune \
          -o ! -type d ! -name .DS_Store -print -quit 2>/dev/null) || return 1
        [ -z "$hit" ] || { printf '%s\n' "${hit#"$1"/}"; return 0; } ;;
      *) disposable "$entry" || { printf '%s\n' "$entry"; return 0; } ;;
    esac
  done <<<"$entries"
}

stale=0; failed=0; first=1; path=''; head=''; branch=''; locked=0
check() {
  [ -n "$path" ] || return 0
  if [ "$first" = 1 ]; then first=0; return 0; fi  # the main worktree
  [ -n "$branch" ] || return 0
  local prs match number status kept
  if ! prs=$(cd "$dir" && gh pr list --head "$branch" --state merged --limit 50 \
      --json number,headRefName,headRefOid,isCrossRepository 2>/dev/null) ||
     ! prs=$(printf '%s' "$prs" | jq -c --arg b "$branch" \
      'if type == "array" then map(select(.headRefName == $b and (.isCrossRepository | not))) else error("shape") end' 2>/dev/null); then
    printf 'UNKNOWN %s %s\n' "$path" "$branch"; failed=1; return 0
  fi
  [ "$(jq 'length' <<<"$prs")" -gt 0 ] || return 0
  match=$(jq -r --arg h "$head" '[.[] | select(.headRefOid == $h)][0].number // empty' <<<"$prs")
  if [ -z "$match" ]; then
    number=$(jq -r '.[0].number' <<<"$prs")
    printf 'KEEP %s #%s %s head-differs\n' "$path" "$number" "$branch"
  elif [ "$locked" = 1 ]; then
    printf 'KEEP %s #%s %s locked\n' "$path" "$match" "$branch"
  elif ! status=$(git -C "$path" status --porcelain --untracked-files=all 2>/dev/null); then
    printf 'KEEP %s #%s %s status-failed\n' "$path" "$match" "$branch"
  elif [ -n "$status" ]; then
    printf 'KEEP %s #%s %s dirty\n' "$path" "$match" "$branch"
  elif [ "$cwd_source" = none ]; then
    printf 'KEEP %s #%s %s cwd-unchecked\n' "$path" "$match" "$branch"
  elif in_use "$path"; then
    printf 'KEEP %s #%s %s in-use\n' "$path" "$match" "$branch"
  elif ! kept=$(local_file "$path"); then
    printf 'KEEP %s #%s %s local-files-unchecked\n' "$path" "$match" "$branch"
  elif [ -n "$kept" ]; then
    printf 'KEEP %s #%s %s local-files:%s\n' "$path" "$match" "$branch" "$kept"
  else
    printf 'STALE %s #%s %s\n' "$path" "$match" "$branch"; stale=1
  fi
}
while IFS= read -r line; do
  case $line in
    'worktree '*) check; path=${line#worktree }; head=''; branch=''; locked=0 ;;
    locked|'locked '*) locked=1 ;;
    'HEAD '*) head=${line#HEAD } ;;
    'branch refs/heads/'*) branch=${line#branch refs/heads/} ;;
  esac
done <<<"$list"
check
[ "$failed" = 0 ] || exit 1
[ "$stale" = 0 ] || exit 3
exit 0

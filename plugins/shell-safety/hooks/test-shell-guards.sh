#!/usr/bin/env bash
# shell-guards.sh and the gate's prefixes, run for real: when the trap springs the guarded step must not
# happen, and when it doesn't, the command must behave as written. test-gate.sh covers which rule fires.
set -uo pipefail
HOOKS="${HOOKS:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail=0
git init -q "$T/main"; git init -q --bare "$T/remote.git"; mkdir "$T/other"; git init -q "$T/other"
export GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --global user.email t@t; git config --global user.name t; git config --global push.default current
command git -C "$T/main" remote add origin "$T/remote.git"
command git -C "$T/main" commit -q --allow-empty -m first

# run <command>: through the gate as the harness would, then as `bash -c` in $T/main
run() {
  local j new
  j=$(python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1],"timeout":7}}))' "$1" |
    bash "$HOOKS/bash-footgun-gate.sh") || { out="BLOCKED"; return 1; }
  new=$(printf '%s' "$j" | python3 -c 'import json,sys
i=json.load(sys.stdin)["hookSpecificOutput"]; assert "permissionDecision" not in i and i["updatedInput"]["timeout"]==7
print(i["updatedInput"]["command"])') ||
    { out="NOT REWRITTEN"; return 1; }
  out=$(cd "$T/main" && bash -c "$new" 2>&1)
}
want() { if [[ $out == *"$2"* ]]; then echo "  PASS $1"; else echo "  FAIL $1: wanted '$2' in: $out"; fail=1; fi; }
wantno() { if [[ $out != *"$2"* ]]; then echo "  PASS $1"; else echo "  FAIL $1: '$2' in: $out"; fail=1; fi; }
branches() { command git --git-dir="$T/remote.git" for-each-ref --format='%(refname:short)' | xargs; }

echo "cd then git write"
run "cd $T/nope; git checkout -b stray; echo went-on"
want "refused after a failed cd" "was NOT run"; want "the rest still runs" went-on
out=$(command git -C "$T/main" branch --list stray); wantno "no stray branch" stray
run "cd $T/other; git commit -q --allow-empty -m x; git log --oneline | wc -l"; want "works after a good cd" 1
run "cd $T/nope 2>/dev/null || cd $T/other; git checkout -q -b fine; git branch --show-current"; want "a later good cd clears it" fine
run "cd $T/nope; git -C $T/other checkout -q -b abs; git -C $T/other branch --show-current"; want "absolute -C is unaffected" abs
run "cd $T/nope; cd .git; git checkout -b stray2"; want "a later relative cd does not clear it" "was NOT run"
run "shopt -s expand_aliases; alias git='git --no-pager' cd='cd -P'
cd $T/nope; git checkout -b stray3"; want "an alias of the same name does not drop the guard" "was NOT run"

echo "commit then push"
run 'git commit -q --only missing -m x; git push -q origin HEAD:refs/heads/a'
want "push refused" "'git push' was NOT run"
run 'git commit -q --only missing -m x 2>&1 | tail -1; git push -q origin HEAD:refs/heads/b'
want "push refused when the commit is piped" "'git push' was NOT run"
run 'git commit -q --only missing -m x; git push -q origin HEAD:refs/heads/d || git push -q origin HEAD:refs/heads/e'
want "a retried push is refused too" "'git push' was NOT run"
run 'git commit -q --allow-empty -m ok; git push -q origin HEAD:refs/heads/c; echo rc=$?'; want "good commit pushes" rc=0
[ "$(branches)" = c ] && echo "  PASS only the good push landed" || { echo "  FAIL remote has: $(branches)"; fail=1; }

echo "formatters"
run 'false | tail -1 && echo CLAIMED; true'; wantno "failed producer stops &&" CLAIMED
run 'echo hi | tail -1 && echo went'; want "good producer continues" went
run 'false | sed s/a/b/; echo rc=$?'; want "real status is read" rc=1


echo "OpenCode / pi: the adapter drops a rewrite, so the gate must block"
for c in 'cd /nope; git push' 'python3 x.py | tee log'; do
  python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1]}}))' "$c" |
    AGENT_HARNESS=pi bash "$HOOKS/bash-footgun-gate.sh" >/dev/null 2>&1
  rc=$?; if [ "$rc" -eq 2 ]; then echo "  PASS blocked: $c"; else echo "  FAIL rc=$rc, wanted 2: $c"; fail=1; fi
done

[ "$fail" -eq 0 ] && echo "all pass"
exit "$fail"

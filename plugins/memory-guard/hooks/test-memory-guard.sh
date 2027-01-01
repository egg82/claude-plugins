#!/usr/bin/env bash
# Tests for memory-guard-sessionstart.sh and memory-guard-call.sh. Uses a throwaway slice prefix and
# small caps, never claude.slice, and removes its runtime limits on exit. Needs a systemd user manager;
# without one, only the fail-open cases run.
#   bash test-memory-guard.sh [dir-holding-the-hooks]
set -uo pipefail
# The scope tests need a shell memory-guard hasn't moved yet, and a guarded Claude session's has been:
# start again in a scope of our own, still under the slice's ceiling.
if [[ "$(< /proc/self/cgroup)" == */claude-call-*.scope ]] && command -v systemd-run >/dev/null; then
  exec systemd-run --user --scope --quiet --slice=claude.slice bash "$0" "$@"
fi
dir=${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}
start=$dir/memory-guard-sessionstart.sh
call=$dir/memory-guard-call.sh
prefix=mgtest$$
tmp=$(mktemp -d)
pass=0 fail=0
ok()  { pass=$((pass+1)); printf 'ok   %s\n' "$1"; }
bad() { fail=$((fail+1)); printf 'FAIL %s\n' "$1"; [ -n "${2:-}" ] && printf '     %s\n' "$2"; }
check() { if eval "$2"; then ok "$1"; else bad "$1" "${3:-}"; fi; }
cleanup() {
  systemctl --user stop "$prefix.slice" >/dev/null 2>&1
  rm -rf "/run/user/$(id -u)/systemd/user.control/$prefix.slice.d"
  systemctl --user daemon-reload >/dev/null 2>&1
  rm -rf "$tmp"
}
trap cleanup EXIT

run_start() {  # env-file, then extra env assignments (which may override the slice prefix)
  local f=$1; shift
  : > "$f"
  env CLAUDE_MEMORY_GUARD_SLICE="$prefix" "$@" CLAUDE_ENV_FILE="$f" bash "$start" < /dev/null
}
shells=(bash); command -v zsh >/dev/null && shells+=(zsh)

# --- fail-open cases (run anywhere) ---
out=$(run_start "$tmp/off" CLAUDE_MEMORY_GUARD=off 2>&1)
check "CLAUDE_MEMORY_GUARD=off writes nothing" '[ ! -s "$tmp/off" ] && [ -z "$out" ]' "$(cat "$tmp/off")"

out=$(env -u CLAUDE_ENV_FILE bash "$start" < /dev/null 2>&1); rc=$?
check "no CLAUDE_ENV_FILE: silent exit 0" '[ "$rc" = 0 ] && [ -z "$out" ]' "rc=$rc out=$out"

mkdir -p "$tmp/nobin"; for b in bash awk cat dirname; do ln -s "$(command -v $b)" "$tmp/nobin/$b"; done
out=$(run_start "$tmp/nobus" PATH="$tmp/nobin" 2>&1); rc=$?
check "no busctl/systemctl: silent, writes nothing, exit 0" '[ "$rc" = 0 ] && [ -z "$out" ] && [ ! -s "$tmp/nobus" ]' "rc=$rc out=$out"

# Sourcing with a busctl that fails must leave the command running, uncapped, in either shell.
mkdir -p "$tmp/failbus"; printf '#!/bin/sh\nexit 1\n' > "$tmp/failbus/busctl"; chmod +x "$tmp/failbus/busctl"
for sh in "${shells[@]}"; do
  out=$(PATH="$tmp/failbus:$PATH" MEMORY_GUARD_CALL_MAX=1000000000 $sh -c ". '$call'; echo ran" 2>&1)
  check "$sh: busctl failing: command still runs, nothing printed" '[ "$out" = ran ]' "$out"
done

if ! systemctl --user show-environment >/dev/null 2>&1; then
  printf '\n%d passed, %d failed (no systemd user manager: scope tests skipped)\n' "$pass" "$fail"; exit $(( fail > 0 ))
fi

# --- settings that must be refused with a note, writing nothing ---
refused() {  # name, expected stderr fragment, env assignments...
  local name=$1 frag=$2; shift 2
  local o; o=$(run_start "$tmp/r" "$@" 2>&1); local r=$?
  check "$name" '[ "$r" = 0 ] && [ ! -s "$tmp/r" ] && [[ "$o" == *"$frag"* ]]' "rc=$r out=$o file=$(cat "$tmp/r")"
}
refused "per-call cap as a bare number (bytes) refused" "CLAUDE_MEMORY_GUARD_CALL must be" CLAUDE_MEMORY_GUARD_CALL=50
refused "per-call cap under 64M refused" "CLAUDE_MEMORY_GUARD_CALL must be" CLAUDE_MEMORY_GUARD_CALL=32M
refused "per-call cap over the machine's RAM refused" "CLAUDE_MEMORY_GUARD_CALL must be" CLAUDE_MEMORY_GUARD_CALL=999999T
refused "per-call cap over 100% refused" "CLAUDE_MEMORY_GUARD_CALL must be" CLAUDE_MEMORY_GUARD_CALL=101%
refused "unparseable per-call cap refused" "CLAUDE_MEMORY_GUARD_CALL must be" CLAUDE_MEMORY_GUARD_CALL=lots
refused "slice name with a slash refused" "must be letters" CLAUDE_MEMORY_GUARD_SLICE=a/b
refused "systemd's own app slice refused" "systemd's own slices" CLAUDE_MEMORY_GUARD_SLICE=app

# Leading zeros are decimal, not octal.
mem_bytes=$(( $(awk '/^MemTotal:/ {print $2}' /proc/meminfo) * 1024 ))
run_start "$tmp/oct" CLAUDE_MEMORY_GUARD_CALL=010% >/dev/null 2>&1
check "010% is ten percent, not octal eight" 'grep -cx "MEMORY_GUARD_CALL_MAX=$(( mem_bytes * 10 / 100 ))" "$tmp/oct" >/dev/null' "$(head -1 "$tmp/oct")"
run_start "$tmp/oct2" CLAUDE_MEMORY_GUARD_CALL=0128M >/dev/null 2>&1
check "0128M is 128M (would be an octal error)" 'grep -cx "MEMORY_GUARD_CALL_MAX=$(( 128 << 20 ))" "$tmp/oct2" >/dev/null' "$(head -1 "$tmp/oct2")"

# A host where the move never lands (here: a busctl that reports success and does nothing).
mkdir -p "$tmp/fakebus"; printf '#!/bin/sh\nexit 0\n' > "$tmp/fakebus/busctl"; chmod +x "$tmp/fakebus/busctl"
refused "move that never lands: probe refuses, writes nothing" "cannot move processes" PATH="$tmp/fakebus:$PATH"

# --- the real thing ---
out=$(run_start "$tmp/env" CLAUDE_MEMORY_GUARD_CALL=200M CLAUDE_MEMORY_GUARD_TOTAL=300M CLAUDE_MEMORY_GUARD_SWAP=0 2>&1); rc=$?
check "session start: silent, env file carries the per-call cap" \
  '[ "$rc" = 0 ] && [ -z "$out" ] && grep -cx "MEMORY_GUARD_CALL_MAX=209715200" "$tmp/env" >/dev/null' "rc=$rc out=$out env=$(cat "$tmp/env")"
max=$(systemctl --user show "$prefix.slice" -p MemoryMax --value)
check "slice cap set before the slice exists" '[ "$max" = 314572800 ]' "$max"
# A HIGH below MAX with no swap to reclaim into stalls tool calls in D state instead of killing one.
high=$(systemctl --user show "$prefix.slice" -p MemoryHigh --value)
check "HIGH defaults to the slice's MAX (no throttle band)" '[ "$high" = "$max" ]' "high=$high max=$max"

# 250M is over the 200M per-call cap and under the slice's 300M, so only the per-call cap can kill it.
hog='python3 -c "b=b\"x\"*(250*1024*1024); print(\"survived\")"'
for sh in "${shells[@]}"; do
  out=$($sh -c ". '$tmp/env'; cut -d: -f3 /proc/self/cgroup; cd /; $hog; echo exit=\$? pwd=\$PWD" 2>&1)
  check "$sh: command runs in its own scope under the slice" '[[ "$out" == *"/$prefix.slice/$prefix-tools.slice/claude-call-"* ]]' "$out"
  check "$sh: hog over the per-call cap (under the slice's) killed, shell carries on" \
    '[[ "$out" == *"exit=137 pwd=/"* ]] && ! grep -cx survived <<<"$out" >/dev/null' "$out"
done

out=$(bash -c ". '$tmp/env'; a=\$(cut -d: -f3 /proc/self/cgroup); . '$tmp/env'; b=\$(cut -d: -f3 /proc/self/cgroup); [[ \"\$a\" == */claude-call-* && \"\$a\" = \"\$b\" ]] && echo same || echo \"moved again: \$a -> \$b\"")
check "sourced twice: the second source does not move it again" '[ "$out" = same ]' "$out"

# The env file survives the hook directory going away (a plugin update mid-session).
cp -r "$dir" "$tmp/hooks-copy"
run_start "$tmp/env2" CLAUDE_MEMORY_GUARD_CALL=200M CLAUDE_MEMORY_GUARD_TOTAL=300M CLAUDE_MEMORY_GUARD_SWAP=0 >/dev/null 2>&1
sed -i "s#$dir#$tmp/hooks-copy#g" "$tmp/env2"
rm -rf "$tmp/hooks-copy"
out=$(bash -c ". '$tmp/env2'; echo ran" 2>&1)
check "call script removed mid-session: command runs, nothing printed" '[ "$out" = ran ] && grep -c "hooks-copy/memory-guard-call.sh" "$tmp/env2" >/dev/null' "$out"

wrong=0; for _ in $(seq 30); do
  c=$(bash -c ". '$tmp/env'; cut -d: -f3 /proc/self/cgroup"); [[ "$c" == *"/claude-call-"* ]] || wrong=$((wrong+1))
done
check "30 of 30 calls had moved before the command ran" '[ "$wrong" = 0 ]' "$wrong of 30 ran in the old cgroup"

# Two commands each under the per-call cap, together over the slice's: they cannot both finish. The second
# starts once the first holds its memory. Some kernels kill both (seen on Ubuntu 24.04), so that passes too.
sleeper='python3 -c "import time; b=b\"x\"*(180*1024*1024); print(\"holding\", flush=True); time.sleep(5); print(\"survived\")"; echo exit=$?'
: > "$tmp/a"
( bash -c ". '$tmp/env'; $sleeper" > "$tmp/a" 2>&1 &
  for _ in $(seq 100); do [ -s "$tmp/a" ] && break; sleep 0.1; done
  bash -c ". '$tmp/env'; $sleeper" > "$tmp/b" 2>&1; wait ) 2>/dev/null
n=$(cat "$tmp/a" "$tmp/b" | grep -cx survived)
check "two calls under their own caps, over the slice's: not both survive" \
  '[ "$n" -le 1 ] && cat "$tmp/a" "$tmp/b" | grep -cx exit=137 >/dev/null' \
  "survivors=$n first=[$(tr '\n' ' ' < "$tmp/a")] second=[$(tr '\n' ' ' < "$tmp/b")]"

# Claude Code leaves a socket as the command's input when the command has a redirect of its own.
sock='import socket,subprocess,sys; a,b=socket.socketpair(); sys.exit(subprocess.run(["bash","-c",sys.argv[1]],stdin=a).returncode)'
python3 -I -c "$sock" "timeout 3 cat"; before=$?
out=$(python3 -I -c "$sock" ". '$call'; timeout 3 cat; echo rc=\$?; echo mine | cat; cat <<< here")
check "an open socket as input: a bare cat hangs without the hook, ends with it, own input kept" \
  '[ "$before" = 124 ] && [ "$out" = "$(printf "rc=0\nmine\nhere")" ]' "before=$before out=$out"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
exit $(( fail > 0 ))

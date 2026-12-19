#!/usr/bin/env bash
# hook-version: 3   # bump on any behaviour change
# SessionStart: put a memory ceiling over everything Claude's Bash tool runs, so one runaway command
# cannot take the host down.
#
# WHY THIS EXISTS: when several sessions share one machine, a subagent that starts a few multi-GiB
# processes at once can use up RAM and swap before the kernel's OOM killer acts, and the desktop
# freezes first. And if the sessions run under a systemd service with the default OOMPolicy=stop, the
# one process the kernel kills stops the whole unit and every session with it. (If your sessions run
# under a service like that, also give it OOMPolicy=continue in a drop-in.)
#
# WHY NOT PROSE: the subagent's own instructions already said to check free memory and run big jobs one
# at a time. It checked CPU load, skipped memory, and launched them all. A hook that checks free memory
# before a command cannot know the command's footprint either, so the kernel has to enforce it.
#
# WHAT IT DOES, all at runtime (under /run, gone at reboot, re-applied at the next session start):
#   claude.slice             MemoryHigh / MemoryMax / MemorySwapMax over everything below it
#   claude-tools.slice       nests under claude.slice (systemd nests on the dash)
#     claude-call-*.scope    one per Bash command, capped on its own (memory-guard-call.sh)
# A command over its cap is killed alone; the commands together cannot pass the slice's cap, so the
# desktop keeps the rest.
#
# Tuning, all optional, set in the environment Claude Code starts with:
#   CLAUDE_MEMORY_GUARD=off            disable (limits already set stay until reboot)
#   CLAUDE_MEMORY_GUARD_TOTAL=80%      MemoryMax of claude.slice (systemd syntax: 80%, 16G)
#   CLAUDE_MEMORY_GUARD_HIGH=<TOTAL>   MemoryHigh of claude.slice (throttles before it kills). Defaults
#                                      to TOTAL: on a 5.14 (RHEL 9) kernel, tool calls together past HIGH
#                                      with no swap to reclaim into sat in D state just under MemoryMax
#                                      and were never killed. Set it lower only where swap absorbs the band.
#   CLAUDE_MEMORY_GUARD_SWAP=2G        MemorySwapMax of claude.slice
#   CLAUDE_MEMORY_GUARD_CALL=50%       MemoryMax of one Bash command: N% of RAM, or a size with a
#                                      K/M/G/T suffix; at least 64M and at most the machine's RAM
#   CLAUDE_MEMORY_GUARD_SLICE=claude   slice name prefix (the tests use another)
# Several sessions share the one slice, so the last session to start sets its limits.
#
# NOT COVERED: processes Claude starts outside the Bash tool (MCP servers and their browsers, Claude
# itself), containers (podman puts them in their own cgroup; pass --cgroup-parent=claude.slice), and a
# nested `systemd-run`, which starts outside the slice.
#
# Fails open. Without a systemd user manager or busctl (macOS, most containers) it exits silently. With
# one, a bad setting or a host where processes cannot be moved into the slice (Claude started from an
# SSH login or a system service, outside the user manager's tree) gets a one-line note on stderr and no
# cap. Either way Bash works as before. Prints nothing on stdout, which a SessionStart hook would add to
# the model's context.
set -uo pipefail

cat >/dev/null 2>&1 || true   # the hook payload; nothing in it is needed

[ "${CLAUDE_MEMORY_GUARD:-on}" = off ] && exit 0
[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0

note() { printf 'memory-guard: %s; Bash commands run without a memory cap\n' "$1" >&2; exit 0; }

command -v busctl >/dev/null 2>&1 && command -v systemctl >/dev/null 2>&1 || exit 0
systemctl --user show-environment >/dev/null 2>&1 || exit 0   # no user manager: not this kind of host

prefix=${CLAUDE_MEMORY_GUARD_SLICE:-claude}
case "$prefix" in *[!A-Za-z0-9_]*|'') note "CLAUDE_MEMORY_GUARD_SLICE must be letters, digits or _" ;; esac
case "$prefix" in app|background|session|user|system|machine|init)
  note "CLAUDE_MEMORY_GUARD_SLICE=$prefix names one of systemd's own slices" ;; esac

mem_kb=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null)
[ -n "$mem_kb" ] || note "cannot read MemTotal"
mem_bytes=$(( mem_kb * 1024 ))

# A per-call size (N%, or N with a K/M/G/T suffix) to bytes. Digits are read as decimal, and the
# result must lie between 64M and the machine's RAM: a bare number would be bytes, and a cap of a few
# bytes kills every command.
to_bytes() {
  local v=$1 n b
  case "$v" in
    *%) n=${v%\%}; [[ "$n" =~ ^[0-9]{1,3}$ ]] || return 1; b=$(( mem_bytes * 10#$n / 100 )) ;;
    *[KkMmGgTt]) n=${v%?}; [[ "$n" =~ ^[0-9]{1,9}$ ]] || return 1
        case "${v: -1}" in
          [Kk]) b=$(( 10#$n << 10 )) ;; [Mm]) b=$(( 10#$n << 20 )) ;;
          [Gg]) b=$(( 10#$n << 30 )) ;; [Tt]) b=$(( 10#$n << 40 )) ;;
        esac ;;
    *) return 1 ;;
  esac
  (( b >= 64 << 20 && b <= mem_bytes )) || return 1
  echo "$b"
}

call_max=$(to_bytes "${CLAUDE_MEMORY_GUARD_CALL:-50%}") \
  || note "CLAUDE_MEMORY_GUARD_CALL must be N% or a size like 8G, between 64M and the machine's RAM"

systemctl --user set-property --runtime "$prefix.slice" \
  "MemoryHigh=${CLAUDE_MEMORY_GUARD_HIGH:-${CLAUDE_MEMORY_GUARD_TOTAL:-80%}}" \
  "MemoryMax=${CLAUDE_MEMORY_GUARD_TOTAL:-80%}" \
  "MemorySwapMax=${CLAUDE_MEMORY_GUARD_SWAP:-2G}" >/dev/null 2>&1 \
  || note "could not set limits on $prefix.slice"

# Prove a process can be moved into the slice before every command pays for trying: from outside the
# user manager's tree the call succeeds and the move never lands.
sleep 5 & probe=$!
unit="claude-probe-$$-${RANDOM}.scope"
moved=no
if busctl --user --timeout=2 call org.freedesktop.systemd1 /org/freedesktop/systemd1 \
    org.freedesktop.systemd1.Manager StartTransientUnit 'ssa(sv)a(sa(sv))' "$unit" fail 3 \
    PIDs au 1 "$probe" Slice s "$prefix-tools.slice" CollectMode s inactive-or-failed 0 >/dev/null 2>&1; then
  for _ in $(seq 50); do
    case "$(cat "/proc/$probe/cgroup" 2>/dev/null)" in */"$unit") moved=yes; break ;; esac
    sleep 0.01
  done
fi
kill "$probe" 2>/dev/null; wait "$probe" 2>/dev/null
[ "$moved" = yes ] || note "cannot move processes into $prefix-tools.slice from here"

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
{
  printf 'MEMORY_GUARD_CALL_MAX=%s\n' "$call_max"
  printf 'MEMORY_GUARD_SLICE=%s\n' "$prefix-tools.slice"
  # Guarded: a plugin update can remove this directory while the session still runs.
  printf 'if [ -r %q ]; then . %q; fi\n' "$here/memory-guard-call.sh" "$here/memory-guard-call.sh"
} >> "$CLAUDE_ENV_FILE"
exit 0

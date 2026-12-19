#!/usr/bin/env bash
# Every hook and adapter test suite in this repo, each under a fresh HOME so nothing passes
# by borrowing the author's ~/.claude. Prints one line per suite and exits non-zero if any failed.
# CI runs this (.github/workflows/ci.yml); run it locally the same way: bash ci/run-tests.sh
set -uo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT" || exit 1
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# Every directory that ships or runs code: a suite outside these is never collected, and nothing says so.
mapfile -d '' suites < <(find plugins stances ci -type f -name 'test-*' \( -name '*.sh' -o -name '*.py' \) -print0 | sort -z)
[ "${#suites[@]}" -gt 0 ] || { echo "no test suites found under plugins/, stances/ or ci/"; exit 1; }

# Suites that cannot fail here, listed so they read as skipped rather than as passing.
declare -A SKIP=(
  [plugins/delegation/skills/fanout-craft/test-depth-gate.sh]="its block cases come from recorded sessions under ~/.claude/projects; with none every one is skipped, so it passes a no-op gate. Run it on a machine with nested fan-out history"
  [plugins/secret-guard/hooks/test-secret-redact.sh]="an alias for test-secret-redact.py; the .sh wrapper is exercised by the adapter suite"
)

failed=0
run() {
  local name=$1; shift
  local home="$WORK/home-$RANDOM$RANDOM" log="$WORK/log"
  mkdir -p "$home/.claude"  # what any Claude Code user has; nothing in it
  local start=$SECONDS
  HOME="$home" XDG_STATE_HOME="$home/.local/state" "$@" > "$log" 2>&1
  local rc=$?
  if [ "$rc" -eq 0 ]; then
    printf 'ok    %-70s %ss\n' "$name" "$((SECONDS - start))"
    # The suite's own summary, so a green line shows that cases ran (a suite can exit 0 having run none).
    grep -iE 'pass' "$log" | tail -1 | sed 's/^/      | /'
  else
    printf 'FAIL  %-70s rc=%s\n' "$name" "$rc"
    # The failing cases first: a long suite's failure scrolls out of its own tail (node --test puts
    # 19 subtests of YAML after the one `not ok`, and the job log then could not say what failed).
    grep -nE '^ *not ok|FAIL|Traceback|Error' "$log" | head -20 | sed 's/^/      ! /'
    sed 's/^/      | /' "$log" | tail -40
    failed=$((failed + 1))
  fi
}

for s in "${suites[@]}"; do
  if [ -n "${SKIP[$s]:-}" ]; then
    printf 'skip  %s: %s\n' "$s" "${SKIP[$s]}"
    continue
  fi
  case "$s" in
    *.py) run "$s" python3 "$s" ;;
    *) run "$s" bash "$s" ;;
  esac
done
run adapters/claude-hooks/test-adapter.mjs node --test adapters/claude-hooks/test-adapter.mjs
run adapters/test-opencode-worker.mjs node --test adapters/test-opencode-worker.mjs

echo "suites=$(( ${#suites[@]} + 2 )) skipped=${#SKIP[@]} failed=$failed"
[ "$failed" -eq 0 ]

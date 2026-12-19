#!/usr/bin/env bash
# The runner's own test: ci/run-tests.sh must go red when any suite fails, wherever it sits in the
# run, and must refuse an empty run. A runner that dropped its final exit check, counted only .sh
# suites or ran only the first suite would otherwise report green.
# Each case copies the runner into a scratch tree with stub suites.
set -uo pipefail
RUNNER="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run-tests.sh"
S=$(mktemp -d)
trap 'rm -rf "$S"' EXIT
pass=0; fail=0

tree() {  # $1 = case; builds $S/t
  local d="$S/t"; rm -rf "$d"
  mkdir -p "$d/ci" "$d/stances" "$d/plugins/a" "$d/adapters/claude-hooks"
  cp "$RUNNER" "$d/ci/run-tests.sh"
  printf 'import { test } from "node:test"; test("x", () => {});\n' > "$d/adapters/claude-hooks/test-adapter.mjs"
  cp "$d/adapters/claude-hooks/test-adapter.mjs" "$d/adapters/test-opencode-worker.mjs"
  printf 'echo pass=1 fail=0\n' > "$d/plugins/a/test-ok.sh"
  case $1 in
    green) ;;
    fail-sh) printf 'echo pass=0 fail=1; exit 1\n' > "$d/plugins/a/test-bad.sh" ;;
    fail-py) printf 'import sys; sys.exit(1)\n' > "$d/plugins/a/test-bad.py" ;;
    fail-late) mkdir -p "$d/plugins/z"; printf 'exit 1\n' > "$d/plugins/z/test-zz.sh" ;;
    fail-stances) printf 'exit 1\n' > "$d/stances/test-x.sh" ;;
    empty) rm -rf "$d/plugins/a" ;;
    fail-early-line) printf 'echo "not ok 1 - the-early-failure"; for i in $(seq 60); do echo filler; done; exit 1\n' > "$d/plugins/a/test-long.sh" ;;
  esac
}

expect() {  # $1 = case, $2 = 0 (green) or 1 (red)
  tree "$1"
  (cd "$S/t" && bash ci/run-tests.sh > "$S/out" 2>&1); local rc=$?
  local got=1; [ "$rc" -eq 0 ] && got=0
  if [ "$got" = "$2" ]; then printf '  PASS  %s (rc=%s)\n' "$1" "$rc"; pass=$((pass + 1))
  else printf '  FAIL  %s (rc=%s, want %s)\n' "$1" "$rc" "$2"; sed 's/^/        | /' "$S/out" | tail -10; fail=$((fail + 1)); fi
}

expect green 0
expect fail-sh 1
expect fail-py 1
expect fail-late 1      # a failing suite that is not the first one run
expect fail-stances 1
expect empty 1          # no suites under plugins/ must not read as a clean run

# A failure that scrolls out of the suite's last lines must still be named in the runner's output.
expect fail-early-line 1
if grep -q 'the-early-failure' "$S/out"; then printf '  PASS  failing case named in output\n'; pass=$((pass + 1))
else printf '  FAIL  failing case not named in output\n'; fail=$((fail + 1)); fi

echo "pass=$pass fail=$fail"
exit $(( fail > 0 ))

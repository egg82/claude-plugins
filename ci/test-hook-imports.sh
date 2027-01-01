#!/usr/bin/env bash
# Hooks start in the project's folder, whose files anyone may have written. Without -I, `python3 -c` and `python3 -` run
# the project's json.py, so no hook may use them bare. Nor `python3 /dev/fd/N`: bash keeps a long heredoc in $TMPDIR, and
# Python then imports from there, so the planted folder is the temp folder too.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
ROOT=$PWD W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
mkdir "$W/project"
for m in json re shlex subprocess datetime time glob hashlib tempfile pathlib collections; do
  echo "import os; open(os.environ['MARK'], 'a').write('$m ')" > "$W/project/$m.py"
done
export MARK=$W/mark
echo 'true' > "$W/project/x.sh"
payload='{"session_id":"s","cwd":"'$W/project'","tool_name":"Bash","tool_input":{"command":"true","file_path":"'$W/project/x.sh'"},"prompt":"hi","source":"startup"}'
(cd "$W/project" && python3 -c 'import json' 2>/dev/null)
[[ -s $MARK ]] || { echo "FAIL  control: a planted module isn't imported even without -I"; exit 1; }
fail=0 pass=0
for h in plugins/*/hooks/*.sh; do
  [[ ${h##*/} == test-* ]] && continue
  : > "$MARK"
  (cd "$W/project" && TMPDIR=$W/project timeout 20 bash "$ROOT/$h" <<<"$payload" >/dev/null 2>&1)
  # A hook that stops early for this payload is caught by its text: python3 in command position without -I.
  bare=$(grep -nE '^(exec |([A-Za-z_]+="[^"]*" )*|[a-z]+=\$\(|[^#`]*\| )python3 (-c|-|/dev/fd/[0-9]+) ' "$h")
  if [[ -s $MARK || -n $bare ]]; then
    echo "FAIL  $h ran: $(cat "$MARK") / ${bare:0:90}"
    fail=$((fail + 1))
  else
    pass=$((pass + 1))
  fi
done
echo "$pass passed, $fail failed"
((fail == 0 && pass > 10))

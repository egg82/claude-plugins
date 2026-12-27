#!/usr/bin/env bash
# Test suite for subagent-context-gate.sh. Honours GATE= so it can be pointed at a stub and proved to fail.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
GATE="${GATE:-$HERE/subagent-context-gate.sh}"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
S="$T/.claude/projects/p/sess"; mkdir -p "$S/subagents"; TP="$T/.claude/projects/p/sess.jsonl"; : > "$TP"
mk() { # mk <agent_id> <context_tokens> [spawn prompt]
  local f="$S/subagents/agent-$1.jsonl" prompt="${3:-do a thing}"
  python3 -c '
import json,sys
f,ctx,prompt=sys.argv[1],int(sys.argv[2]),sys.argv[3]
with open(f,"w") as o:
  o.write(json.dumps({"type":"user","message":{"role":"user","content":prompt}})+"\n")
  o.write(json.dumps({"type":"assistant","message":{"usage":{"input_tokens":5,"cache_read_input_tokens":1000,"cache_creation_input_tokens":0}}})+"\n")
  o.write(json.dumps({"type":"assistant","message":{"usage":{"input_tokens":5,"cache_read_input_tokens":ctx-1000,"cache_creation_input_tokens":995}}})+"\n")
' "$f" "$2" "$prompt"
}
mk a0000000000000001  60000
mk a0000000000000002  150000
mk a0000000000000003  210000
mk a0000000000000004  260000
mk a0000000000000005  260000 $'Run the playtest.\ncontext-budget: 500k\nGo.'
mk a0000000000000006  210000 'mentions context-budget: 500k mid-line only'
# The real shape since Claude Code began writing attachments first: a rendered attachment (it carries "user") before the prompt.
mk a0000000000000007  260000 $'Run the playtest.\ncontext-budget: 500k\nGo.'
mk a0000000000000008  260000 'no budget line'
for a in 7 8; do f="$S/subagents/agent-a000000000000000$a.jsonl"
  { echo '{"type":"attachment","attachment":{"type":"x"},"rendered":"hi","renderedRole":"user"}'; cat "$f"; } > "$T/j" && mv "$T/j" "$f"; done
pass=0; fail=0
t() { # t <want_rc> <label> <json>
  local want="$1" label="$2" json="$3" rc
  printf '%s' "$json" > "$T/p.json"
  HOME="$T" bash "$GATE" < "$T/p.json" >/dev/null 2>"$T/err"; rc=$?
  if [ "$rc" -eq "$want" ]; then printf '  PASS  (rc=%s) %s\n' "$rc" "$label"; pass=$((pass+1))
  else printf '  FAIL  (rc=%s want=%s) %s\n' "$rc" "$label" "$want"; sed 's/^/        /' "$T/err"; fail=$((fail+1)); fi
}
sm() { printf '{"transcript_path":"%s","tool_name":"SendMessage","tool_input":{"to":"%s","message":%s}}' "$TP" "$1" "$2"; }
tool() { printf '{"transcript_path":"%s","agent_id":"%s","tool_name":"%s","tool_input":{"command":"ls"}}' "$TP" "$1" "$2"; }

echo "RESUME GATE:"
t 2 "new work to a 150k agent"                "$(sm a0000000000000002 '"the plan is approved; build it, one PR."')"
t 0 "[same-task] correction to a 150k agent"  "$(sm a0000000000000002 '"[same-task] wrong branch, use fix-b"')"
t 0 "  leading space before the tag"          "$(sm a0000000000000002 '" [same-task] also check X"')"
t 2 "tag not at the start does not count"     "$(sm a0000000000000002 '"build it [same-task]"')"
t 0 "new work to a 60k agent"                 "$(sm a0000000000000001 '"next item"')"
t 0 "peer session addressed by name"          "$(sm docs-session-c4 '"handoff is up"')"
t 0 "structured protocol message"             "$(sm a0000000000000002 '{"type":"shutdown_request"}')"
t 0 "unknown agent id (no transcript)"        "$(sm a00000000000000ff '"hi"')"
echo "BUDGET:"
t 0 "subagent under budget"                   "$(tool a0000000000000002 Bash)"
t 2 "subagent crosses 200k: notice"           "$(tool a0000000000000003 Bash)"
t 0 "  same agent, next call: allowed"        "$(tool a0000000000000003 Bash)"
t 2 "subagent past 250k: hard"                "$(tool a0000000000000004 Bash)"
t 2 "  hard stays hard"                       "$(tool a0000000000000004 Edit)"
t 0 "  SubagentHandback allowed past hard"    "$(tool a0000000000000004 SubagentHandback)"
t 0 "context-budget: 500k line raises it"     "$(tool a0000000000000005 Bash)"
t 0 "  behind a leading attachment too"       "$(tool a0000000000000007 Bash)"
t 2 "  attachment, no budget line: hard"      "$(tool a0000000000000008 Bash)"
t 2 "mid-line mention does not raise it"      "$(tool a0000000000000006 Bash)"
t 0 "main session at any size"                "$(printf '{"transcript_path":"%s","tool_name":"Bash","tool_input":{}}' "$TP")"
t 0 "subagent with no transcript"             "$(tool a00000000000000ee Bash)"
t 0 "empty payload"                           ''
t 0 "garbage payload"                         'not json'
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]

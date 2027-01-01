#!/usr/bin/env bash
# Tests for handoff-close.sh, against a fake `herdr` and a throwaway HOME: no real pane is ever touched.
set -uo pipefail
GATE="${GATE:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/handoff-close.sh}"
TD=$(mktemp -d); trap 'rm -rf "$TD"' EXIT
pass=0; fail=0
mkdir -p "$TD/bin"
cat > "$TD/bin/herdr" <<'EOF'
#!/usr/bin/env bash
if [ "$1 $2" = "agent list" ]; then cat "$HOME/agents.json"; else echo "$*" >> "$HOME/calls"; fi
EOF
chmod +x "$TD/bin/herdr"
export PATH="$TD/bin:$PATH" HERDR_ENV=1 HANDOFF_CLOSE_POLL=0.2 HANDOFF_CLOSE_QUIET=60 HANDOFF_CLOSE_LIMIT=1.5
unset HANDOFF_CLOSE_SID

roster() {  # $1=focused  $2=successor status  $3=successor name
  printf '{"result":{"agents":[{"agent_session":{"value":"old"},"name":"a-1","pane_id":"w1:p1","focused":%s,"agent_status":"idle"},{"agent_session":{"value":"new"},"name":"%s","pane_id":"w1:p2","focused":false,"agent_status":"%s"}]}}' "$1" "$3" "$2" > "$HOME/agents.json"
}
say() {  # $1=origin kind, stamped an hour ahead so it is after any mark
  printf '{"type":"user","origin":{"kind":"%s"},"timestamp":"%s","message":{"content":"hi"}}\n' "$1" "$(date -u -d '+1 hour' +%Y-%m-%dT%H:%M:%SZ)" >> "$HOME/.claude/projects/p/old.jsonl"
}
fresh() {  # a new HOME with one idle, unfocused session `old` and a working successor `a-2`
  export HOME="$TD/$1"; mkdir -p "$HOME/.claude/sessions" "$HOME/.claude/projects/p/old/subagents"
  echo '{"sessionId":"old","status":"idle"}' > "$HOME/.claude/sessions/1.json"
  echo '{"type":"user","origin":{"kind":"human"},"timestamp":"2020-01-01T00:00:00Z"}' > "$HOME/.claude/projects/p/old.jsonl"
  roster false working a-2
}
mark() { CLAUDE_CODE_SESSION_ID=old bash "$GATE" mark "$1" 2>&1; }
stop() { echo '{"session_id":"old"}' | bash "$GATE"; }
settle() { for _ in $(seq 40); do sleep 0.1; [ -s "$HOME/calls" ] && return; grep -qE 'event=(kept|unmarked|already)' "$HOME/.claude/state/handoff-close/log" 2>/dev/null && return; done; }
ok() { if [ "$2" = "$3" ]; then printf '  PASS  %s\n' "$1"; pass=$((pass+1)); else printf '  FAIL  %s (got %s, want %s)\n' "$1" "$2" "$3"; fail=$((fail+1)); fi; }
closed() { if [ "$(cat "$HOME/calls" 2>/dev/null)" = "pane close w1:p1" ]; then echo yes; else echo no; fi; }

fresh happy;     mark a-2 >/dev/null; stop; settle; ok "marked, idle, unfocused: closes its own pane" "$(closed)" yes
fresh unmarked;  stop; sleep 1;                     ok "never marked: stays open" "$(closed)" no
fresh noname;    mark nobody >/dev/null; stop; sleep 1; ok "successor does not exist: mark refused" "$(closed)" no
fresh notup;     roster false idle a-2; mark a-2 >/dev/null; stop; sleep 1; ok "successor not working: mark refused" "$(closed)" no
fresh self;      mark a-1 >/dev/null; stop; sleep 1; ok "naming itself as successor: mark refused" "$(closed)" no
fresh shell;     mark a-2 >/dev/null; echo '{"sessionId":"old","status":"shell"}' > "$HOME/.claude/sessions/1.json"; stop; settle; ok "background shell running: stays open" "$(closed)" no
fresh sub;       mark a-2 >/dev/null; touch "$HOME/.claude/projects/p/old/subagents/agent-x.jsonl"; stop; settle; ok "subagent active: stays open" "$(closed)" no
fresh subdone;   mark a-2 >/dev/null; touch -d '-5 min' "$HOME/.claude/projects/p/old/subagents/agent-x.jsonl"; stop; settle; ok "subagent long finished: closes" "$(closed)" yes
fresh focused;   mark a-2 >/dev/null; roster true working a-2; stop; settle; ok "pane focused: stays open" "$(closed)" no
fresh spoke;     mark a-2 >/dev/null; say human; stop; settle; ok "operator wrote since the mark: stays open" "$(closed)" no
fresh slash;     mark a-2 >/dev/null; say human; sed -i 's/"origin":{"kind":"human"},//' "$HOME/.claude/projects/p/old.jsonl"; stop; settle; ok "a slash command (no origin) since the mark: stays open" "$(closed)" no
fresh expired;   mark a-2 >/dev/null; roster true working a-2; stop; settle; sleep 0.3; roster false working a-2; stop; sleep 1; ok "gave up once: a later turn does not close it" "$(closed)" no
fresh peer;      mark a-2 >/dev/null; say peer; stop; settle; ok "only a peer wrote since the mark: closes" "$(closed)" yes
fresh gone;      mark a-2 >/dev/null; roster false working other; stop; settle; ok "successor gone by then: stays open" "$(closed)" no
fresh undo;      mark a-2 >/dev/null; CLAUDE_CODE_SESSION_ID=old bash "$GATE" unmark >/dev/null; stop; sleep 1; ok "unmarked again: stays open" "$(closed)" no
fresh twice;     mark a-2 >/dev/null; stop; stop; settle; sleep 0.5; ok "two turn ends: closes once" "$(closed)" yes
fresh outside;   mark a-2 >/dev/null; echo '{"session_id":"old"}' | HERDR_ENV=0 bash "$GATE"; sleep 1; ok "outside herdr: does nothing" "$(closed)" no
# A chain a-1 -> a-2 -> a-3, where a-2 has closed before a-1 reports late.
where() { CLAUDE_CODE_SESSION_ID=old bash "$GATE" where "$1" 2>&1; }
agent() { printf '{"agent_session":{"value":"%s"},"name":"%s","pane_id":"%s","focused":false,"agent_status":"working"}' "$1" "$2" "$1"; }
crew() { local IFS=,; printf '{"result":{"agents":[%s]}}' "$*" > "$HOME/agents.json"; }
fresh chain;     crew "$(agent old a-1)" "$(agent new a-2)"; mark a-2 >/dev/null
crew "$(agent old a-1)" "$(agent new a-2)" "$(agent third a-3)"; CLAUDE_CODE_SESSION_ID=new bash "$GATE" mark a-3 >/dev/null
echo '{"sessionId":"third","status":"busy","name":"Build 3"}' > "$HOME/.claude/sessions/3.json"
ok "where: an open middle link still points on to the holder" "$(where a-2)" "running: a-3 | SendMessage name: Build 3 (1 handoff(s) on)"
crew "$(agent old a-1)" "$(agent third a-3)"
ok "where: a closed middle link leads to the holder" "$(where a-2)" "running: a-3 | SendMessage name: Build 3 (1 handoff(s) on)"
ok "where: the holder itself" "$(where a-3)" "running: a-3 | SendMessage name: Build 3 (0 handoff(s) on)"
crew "$(agent old a-1)"; where a-2 >/dev/null; ok "where: the holder is gone: says so, non-zero" "$?" 1
where nobody >/dev/null; ok "where: unknown name: non-zero" "$?" 1
fresh back;      crew "$(agent old a-1)" "$(agent new a-2)"; mark a-2 >/dev/null; CLAUDE_CODE_SESSION_ID=new bash "$GATE" mark a-1 >/dev/null
ok "where: handed back: names the one who has it now" "$(where a-2)" "running: a-1 (1 handoff(s) on)"
fresh takeback;  crew "$(agent old a-1)" "$(agent new a-2)"; mark a-2 >/dev/null; CLAUDE_CODE_SESSION_ID=old bash "$GATE" unmark >/dev/null
ok "where: an unmarked handoff is forgotten" "$(where a-1)" "running: a-1 (0 handoff(s) on)"
HERDR_ENV=0 bash "$GATE" where a-1 >/dev/null 2>&1; ok "where outside herdr: non-zero" "$?" 1
fresh garbage;   echo 'not json' | bash "$GATE"; ok "unreadable payload: exits clean" "$?" 0

echo; echo "pass=$pass fail=$fail"; [ "$fail" -eq 0 ]

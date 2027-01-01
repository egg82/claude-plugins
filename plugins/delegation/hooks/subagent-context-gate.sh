#!/usr/bin/env bash
# hook-version: 4   # bump on any behaviour change
# PreToolUse(*): two context-cost gates on subagents. Every turn re-reads the agent's whole context, so an
# agent's cost grows with the square of its length; the late turns of long agents are where the money goes.
#
# 1. RESUME GATE (SendMessage, any caller): new work sent to a subagent already at >= RESUME_AT tokens is
#    refused unless the message starts with the exact tag `[same-task]`. A read-only agent handed a build
#    task next builds it on top of all its exploration, and every later turn re-reads that. fanout-craft
#    already says "resume only for a quick fix inside what it just built"; controllers did not follow it.
#    The tag is an explicit field the sender authors, never a guess from the wording; a stop
#    goes through TaskStop, which this does not touch.
# 2. BUDGET (any tool, subagents only): at BUDGET tokens the agent is told once to wrap up and hand back;
#    at 1.25x BUDGET every tool but SubagentHandback is refused. Replayed against real transcripts, a 200k mark beat
#    lower marks (restarts eat the saving) and roughly tied 250k. A spawn prompt raises it for one agent
#    with a line of exactly `context-budget: <N>k` (a playtester that must stay one continuous session).
#
# Fails open everywhere: it cannot find the transcript or parse it -> allow. It is a cost gate, not a
# safety gate. The main session is untouched by gate 2 (no agent_id in the payload = the root is calling);
# prompt-clock.sh covers sessions at 300k/450k.
set -uo pipefail
payload=$(cat 2>/dev/null || true)
[ -n "$payload" ] || exit 0

HOOK_PAYLOAD="$payload" python3 -I - <<'PY'
import glob, json, os, re, sys, time

BUDGET = int(os.environ.get("CLAUDE_SUBAGENT_BUDGET", "200000"))
RESUME_AT = int(os.environ.get("CLAUDE_SUBAGENT_RESUME_AT", "120000"))
STATE = os.path.join(os.path.expanduser("~"), ".claude", "state", "subagent-context-gate")
AGENT_ID = re.compile(r"a[0-9a-f]{16}")

try:
    d = json.loads(os.environ["HOOK_PAYLOAD"])
except Exception:
    sys.exit(0)
tool = d.get("tool_name") or ""
ti = d.get("tool_input") or {}


def transcript(agent_id):
    tp = d.get("transcript_path") or ""
    if tp.endswith(".jsonl"):
        cand = os.path.join(tp[:-6], "subagents", "agent-%s.jsonl" % agent_id)
        if os.path.exists(cand):
            return cand
    hits = glob.glob(os.path.expanduser("~/.claude/projects/*/*/subagents/agent-%s.jsonl" % agent_id))
    return hits[0] if hits else None


def context_of(path):
    """Input tokens of the last response in the transcript: what the next turn re-reads."""
    try:
        with open(path, "rb") as f:
            f.seek(0, 2)
            f.seek(max(0, f.tell() - 1_000_000))
            tail = f.read().decode("utf-8", "ignore")
    except OSError:
        return 0
    for line in reversed(tail.splitlines()):
        if '"usage"' not in line:
            continue
        try:
            u = (json.loads(line).get("message") or {}).get("usage") or {}
        except ValueError:
            continue
        n = sum(int(u.get(k) or 0) for k in ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"))
        if n:
            return n
    return 0


def budget_of(path):
    """An explicit `context-budget: <N>k` line in the agent's spawn prompt overrides BUDGET."""
    try:
        with open(path, encoding="utf-8", errors="ignore") as f:
            for _ in range(20):
                line = f.readline()
                if not line:
                    break
                if '"user"' not in line:
                    continue
                row = json.loads(line)
                if row.get("type") != "user":
                    continue  # attachments come before the prompt and carry renderedRole "user"
                c = (row.get("message") or {}).get("content")
                text = c if isinstance(c, str) else " ".join(
                    x.get("text", "") for x in (c or []) if isinstance(x, dict))
                m = re.search(r"(?m)^context-budget:\s*(\d+)k\s*$", text)
                return int(m.group(1)) * 1000 if m else BUDGET
    except (OSError, ValueError):
        pass
    return BUDGET


def k(n):
    return "%dk" % round(n / 1000)


# ---- gate 1: resume -------------------------------------------------------------------------------
if tool == "SendMessage":
    to = str(ti.get("to") or "")
    msg = ti.get("message")
    if not AGENT_ID.fullmatch(to) or not isinstance(msg, str) or msg.lstrip().startswith("[same-task]"):
        sys.exit(0)
    p = transcript(to)
    ctx = context_of(p) if p else 0
    if ctx < RESUME_AT:
        sys.exit(0)
    sys.stderr.write(
        "Blocked by subagent-context-gate: agent %s is at ~%s tokens. Give new work to a fresh agent with a\n"
        "short handoff (branch, sha, report path, what's left). A correction to its current task: start the\n"
        "message with `[same-task]`. To stop it: TaskStop.\n"
        % (to, k(ctx)))
    sys.exit(2)

# ---- gate 2: budget -------------------------------------------------------------------------------
agent_id = d.get("agent_id")
if not agent_id or tool == "SubagentHandback":
    sys.exit(0)
p = transcript(agent_id)
if not p:
    sys.exit(0)
ctx = context_of(p)
budget = budget_of(p)
if ctx < budget:
    sys.exit(0)

hard = ctx >= budget * 1.25
flag = os.path.join(STATE, agent_id)
if not hard:
    if os.path.exists(flag):
        sys.exit(0)  # told once already; let it wrap up
    try:
        os.makedirs(STATE, exist_ok=True)
        now = time.time()
        for old in glob.glob(os.path.join(STATE, "a*")):  # retention: a week of flags
            if now - os.path.getmtime(old) > 7 * 86400:
                os.remove(old)
        open(flag, "w").write("%d\n" % ctx)
    except OSError:
        pass
    sys.stderr.write(
        "subagent-context-gate: ~%s tokens of context (budget %s). Wrap up: finish this step, push work in\n"
        "progress, then SubagentHandback with what is done and left. No new exploration. Retry this call if it\n"
        "is part of wrapping up; at %s every tool but SubagentHandback is refused.\n"
        % (k(ctx), k(budget), k(budget * 1.25)))
    sys.exit(2)

sys.stderr.write(
    "Blocked by subagent-context-gate: ~%s tokens, past the hard limit (%s). Only SubagentHandback is\n"
    "allowed: hand back what is done, what is left, and the branch/sha.\n"
    % (k(ctx), k(budget * 1.25)))
sys.exit(2)
PY
rc=$?
[ "$rc" -eq 2 ] && exit 2
exit 0

#!/usr/bin/env python3
"""What one repo's sessions spend their context on, read from their own transcripts.

usage: session-costs.py [repo dir, default: here] [--days 14]

Prints four measurements and, for each, the line in references/session-economy.md it bears on. It recommends
nothing: with few sessions, or none that hand off, most rows mean little, and the script says so.
Counts are exact; "chars" are characters of tool output, not tokens. Prints file names from your transcripts,
never their contents."""
import argparse
import collections
import glob
import json
import os
import re
import statistics as st
import subprocess
import time

ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
ap.add_argument("repo", nargs="?", default=".")
ap.add_argument("--days", type=float, default=14)
a = ap.parse_args()
slug = re.sub(r"[^A-Za-z0-9]", "-", os.path.realpath(a.repo))
KEYS = ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens")
FILE = re.compile(r"[\w.-]+\.(?:md|txt|jsonl?|toml|ya?ml|py|tsx?|jsx?|go|rs|java|html|sh)\b")
ACT = re.compile(r"\bgit\b[^|;&]*\b(?:commit|push)\b|worktree add")
OPENING = 10   # the calls a session spends finding its feet


def text(c):
    return c if isinstance(c, str) else "\n".join(x.get("text", "") for x in c or [] if isinstance(x, dict))


def read(path):
    size, order, tools, reads, lines = {}, [], {}, collections.Counter(), {}
    wake, woken, scripts = "unknown (not labelled in the transcript)", collections.Counter(), collections.Counter()
    turns, act, start = collections.Counter(), None, None
    for raw in open(path, errors="replace"):
        try:
            d = json.loads(raw)
        except ValueError:
            continue
        m = d.get("message")
        if d.get("isSidechain") or not isinstance(m, dict):
            continue
        c = m.get("content")
        if d.get("type") == "assistant" and m.get("model") != "<synthetic>":
            n = sum((m.get("usage") or {}).get(k) or 0 for k in KEYS)
            if not n:
                continue
            start = start or d.get("timestamp", "")
            if m["id"] not in size:
                size[m["id"]] = n
                order.append(n)
                woken[wake] += n
            for b in c or []:
                if b.get("type") != "tool_use":
                    continue
                cmd = b["input"].get("command", "") if b["name"] == "Bash" else ""
                tools[b["id"]] = (len(order), cmd or str(b["input"].get("file_path", "")))
                if act is None and (b["name"] in ("Edit", "Write", "Agent") or ACT.search(cmd)):
                    act = n
                if len(cmd) > 400:
                    scripts.update({x.strip() for x in cmd.split("\n") if len(x.strip()) > 50})
        elif d.get("type") == "user":
            parts = c if isinstance(c, list) else []
            results = [b for b in parts if b.get("type") == "tool_result"]
            kind = (d.get("origin") or {}).get("kind")
            if not results and not kind and not d.get("isMeta"):
                wake = "unknown (not labelled in the transcript)"
                turns[wake] += 1
            if not results and kind:
                wake = {"human": "operator", "task-notification": "a background task"}.get(kind, kind)
                if kind == "peer":   # a subagent's report carries the same origin as another session's message
                    wake = "a subagent's report" if "<agent-message" in text(c)[:400] else "another session"
                turns[wake] += 1
            for b in results:
                call, what = tools.get(b.get("tool_use_id"), (99, ""))
                if call > OPENING:
                    continue
                body = text(b.get("content"))
                for f in set(FILE.findall(what)):
                    reads[f] += 1
                for x in body.split("\n"):
                    if len(x) > 60:
                        lines[hash(x)] = len(x)
    if len(order) < 5:
        return None
    return dict(start=start, size=order, act=act, woken=woken, turns=turns, reads=reads, lines=lines, scripts=scripts)


root = os.path.join(os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude"), "projects", "")
# A repo's worktrees are the same project to the person, and separate folders to Claude Code.
git = subprocess.run(["git", "-C", a.repo, "worktree", "list", "--porcelain"], capture_output=True, text=True)
trees = [x[9:] for x in git.stdout.splitlines() if x.startswith("worktree ")] if git.returncode == 0 else []
slugs = sorted({slug} | {re.sub(r"[^A-Za-z0-9]", "-", os.path.realpath(t)) for t in trees})
paths = [p for s in slugs for p in glob.glob(glob.escape(root + s) + "/*.jsonl")
         if time.time() - os.path.getmtime(p) < a.days * 86400]
S = sorted(filter(None, map(read, paths)), key=lambda s: s["start"])
print("%s: %d session(s) of 5+ calls in the last %g days, from %d folder(s)" % (slug, len(S), a.days, len(slugs)))
if not S:
    raise SystemExit("nothing to measure: no transcripts of that length for this repo in that window")
if len(S) < 5:
    print("Fewer than 5 sessions: read these as anecdotes, not rates.")

print("\n1. Start-up (see: A start-up command)")
print("   context at the first call: median %dk; at the first edit, commit or subagent: %s" % (
    st.median(s["size"][0] for s in S) / 1000,
    "median %dk" % (st.median(s["act"] for s in S if s["act"]) / 1000) if any(s["act"] for s in S) else "never seen"))
same = []
for i in range(1, len(S)):
    before = set().union(*(s["lines"] for s in S[max(0, i - 5):i]))
    total = sum(S[i]["lines"].values())
    if total:
        same.append(sum(n for h, n in S[i]["lines"].items() if h in before) / total)
print("   share of a session's opening reads that one of the 5 sessions before it also read: %s" % (
    "median %d%%" % round(100 * st.median(same)) if same else "needs 2+ sessions"))
opened = collections.Counter(f for s in S for f in s["reads"])
print("   files most sessions open first: " + (", ".join(
    "%s (%d of %d)" % (f, n, len(S)) for f, n in opened.most_common(8) if n > 1) or "none in common"))

print("\n2. What wakes a session (see: Fewer wake-ups)")
W, T = sum((s["woken"] for s in S), collections.Counter()), sum((s["turns"] for s in S), collections.Counter())
for k, n in W.most_common():
    print("   %3d%% of context re-read, %.1f turns per session: %s" % (100 * n / sum(W.values()), T[k] / len(S), k))

print("\n3. Scripts written again (see: Scripts worth keeping)")
again = collections.Counter(x for s in S for x in s["scripts"])
n = [x for x, k in again.items() if k >= 3]
print("   %d long command lines were typed out in 3 or more sessions" % len(n))
names = collections.Counter(w for x in n for w in set(FILE.findall(x)))
if names:
    print("   files they name: " + ", ".join(f for f, _ in names.most_common(6)))

print("\n4. Size (see: When to start fresh)")
peak = sorted(max(s["size"]) for s in S)
print("   peak context: median %dk, largest %dk; of %d sessions, %d passed 150k and %d passed 300k" % (
    st.median(peak) / 1000, peak[-1] / 1000, len(S), sum(x > 150000 for x in peak), sum(x > 300000 for x in peak)))
print("   judge that against your model's window: a 200k window never shows 300k")

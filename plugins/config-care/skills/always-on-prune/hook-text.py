#!/usr/bin/env python3
"""Rank hook-injected text by how often it lands in context and how big it is, over N days of transcripts.

For every transcript record (main + subagent), find text blocks that carry a hook's output and attribute them
to the hook script named in them. Reports count, mean bytes, total bytes, and a re-read weight: bytes times the
number of later requests in the same transcript, since injected text is re-read on every later turn.

Counts run high: a transcript can store one tool result in more than one record. Use it to rank, not to bill.
Usage: python3 hook-text.py [days]
"""
import glob, json, os, re, sys, time, collections

days = int(sys.argv[1]) if len(sys.argv) > 1 else 14
cut = time.time() - days * 86400
NAME = re.compile(r"hooks/([\w.-]+\.(?:sh|py))")
stats = collections.defaultdict(lambda: [0, 0, 0])   # count, bytes, bytes*turns_after
files = [f for f in glob.glob(os.path.expanduser("~/.claude/projects/**/*.jsonl"), recursive=True)
         if os.path.getmtime(f) >= cut]


def texts(o):
    if isinstance(o, str):
        yield o
    elif isinstance(o, list):
        for x in o:
            yield from texts(x)
    elif isinstance(o, dict):
        for k, v in o.items():
            if k in ("text", "content", "stdout", "stderr", "additionalContext", "message", "output"):
                yield from texts(v)


for f in files:
    hits, nreq = [], 0
    try:
        lines = open(f, errors="replace").readlines()
    except OSError:
        continue
    for line in lines:
        if '"usage"' in line:
            nreq += 1
        if "hooks/" not in line:
            continue
        try:
            rec = json.loads(line)
        except Exception:
            continue
        seen = set()
        for t in texts(rec):
            if "hooks/" not in t or len(t) > 20000:
                continue
            m = NAME.search(t)
            if not m or t in seen:
                continue
            seen.add(t)
            hits.append((m.group(1), len(t.encode()), nreq))
    for name, b, at in hits:
        s = stats[name]
        s[0] += 1
        s[1] += b
        s[2] += b * max(nreq - at, 1)

print(f"{len(files)} transcripts, last {days}d")
print(f"{'hook':34} {'fires':>6} {'meanB':>6} {'totalKB':>8} {'reread-MB':>10}")
for name, (c, b, w) in sorted(stats.items(), key=lambda kv: -kv[1][2]):
    print(f"{name:34} {c:6d} {b // c:6d} {b / 1024:8.1f} {w / 1048576:10.1f}")

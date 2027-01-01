#!/usr/bin/env bash
# hook-version: 6   # bump on any behaviour change
# PreToolUse(Bash): refuse `glab mr merge` while the MR has no pipeline that can gate it.
#
# WHY: `glab mr merge` (with --yes or --auto-merge) waits only for a RUNNING pipeline. With the
# MR's pipeline still created/pending, or none yet (seconds after `mr create`), it merges at once,
# unverified, and prints the same URL either way. It was first written up as prose marked
# "not gated: the state lives on the server" — and it kept happening. A hook can read the
# server, so it is gated here.
#
# RULES:
#   - not a `glab mr merge` in command position            -> allow
#   - `GLAB_MERGE_UNGATED=1` prefixes the command           -> allow (a repo with no CI)
#   - the MR has conflicts or needs a rebase                 -> BLOCK: glab prints the URL, the MR stays open
#   - running pipeline with --auto-merge=false               -> BLOCK: that merges at once, unverified
#   - the MR's head_pipeline is running or success           -> allow
#   - head_pipeline is missing, or any other status          -> BLOCK (exit 2)
#   - the MR id is a shell expansion (`"$1"` in a loop)      -> BLOCK: the hook sees the text, not
#     the number, so the lookup would fail open
#   - the command runs a script file containing a merge     -> BLOCK: the gate cannot see inside it
#     (only a file named *.sh or starting with `#!` is read; a bare `bash name.sh` is resolved against
#     the hook's cwd. Remaining gap: a `cd dir && bash name.sh`, `source name.sh`, another interpreter,
#     or a script that calls a second script that merges, is not seen.)
#   - the MR cannot be looked up (no glab, API error)        -> allow, with a warning (fail open:
#     a network blip must not stop all merging; the warning says the gate did not run)
#
# Test: bash test-glab-merge-gate.sh beside this hook (stubs glab on PATH).
exec python3 -I -c '
import json, os, re, shlex, subprocess, sys

data = json.load(sys.stdin)
cmd = (data.get("tool_input") or {}).get("command") or ""
cwd = data.get("cwd") or os.getcwd()
m = re.search(r"(?m)(?:^|[;&|(]|&&|\|\||\b(?:do|then|else)\b)\s*((?:[A-Za-z_][A-Za-z0-9_]*=\S*\s+)*)glab\s+mr\s+merge\b([^;&|\n]*)", cmd)
if not m:
    # A merge inside a script file is invisible to the checks below, so a script that merges is
    # refused and the merge is run as its own command instead.
    if not re.search(r"\bGLAB_MERGE_UNGATED=1\b", cmd):
        cands = [g.group(1) for g in re.finditer(r"(?m)(?:^|[;&|(]|&&|\|\|)\s*(?:(?:ba|z)?sh\s+(?:-\S+\s+)*)?((?:~|\.{1,2}|/)[^\s;&|]*)", cmd)]
        cands += [g.group(1) for g in re.finditer(r"(?m)(?:^|[;&|(]|&&|\|\|)\s*(?:ba|z)?sh\s+(?:-\S+\s+)*([A-Za-z0-9_][^\s;&|/]*)(?=\s|$|[;&|])", cmd)]
        for tok in cands:
            path = os.path.expanduser(tok)
            path = path if os.path.isabs(path) else os.path.join(cwd, path)
            try:
                if not os.path.isfile(path):
                    continue
                with open(path, "rb") as fh:
                    # Only a text script is scanned: a .sh name or a shebang first line (not a binary).
                    if not (path.endswith(".sh") or fh.read(2) == b"#!"):
                        continue
                    fh.seek(0)
                    raw = fh.read(1 << 20)
            except OSError:
                continue
            body = raw.decode(errors="replace")
            # A merge counts in command position, outside quotes and comments (a test suite quotes them).
            lines = (re.sub(r"\x27[^\x27]*\x27|\"(?:\\\\.|[^\"\\\\])*\"", "", ln).split("#", 1)[0] for ln in body.splitlines())
            if any(re.search(r"(?:^|[;&|(]|\b(?:do|then|else)\b)\s*(?:[A-Za-z_][A-Za-z0-9_]*=\S*\s+)*glab\s+mr\s+merge\b", ln)
                   for ln in lines):
                print("Blocked by glab-merge-gate: %s runs `glab mr merge`, where this gate cannot check the "
                      "pipeline. Run the script without the merge, then `glab mr merge <id>` as its own command "
                      "once the MR pipeline is running or green." % tok, file=sys.stderr)
                sys.exit(2)
    sys.exit(0)
if re.search(r"\bGLAB_MERGE_UNGATED=1\b", m.group(1)):
    sys.exit(0)
try:
    args = shlex.split(m.group(2))
except ValueError:
    args = m.group(2).split()
repo, iid, i = None, None, 0
while i < len(args):
    a = args[i]
    if a in ("-R", "--repo") and i + 1 < len(args):
        repo = args[i + 1]; i += 2; continue
    if a.startswith("--repo="):
        repo = a.split("=", 1)[1]
    elif a in ("-m", "--message", "--sha", "--squash-message") and i + 1 < len(args):
        i += 2; continue
    elif re.fullmatch(r"!?\d+", a) and iid is None:
        iid = a.lstrip("!")
    elif iid is None and not a.startswith("-") and re.search(r"[$`]", a):
        print("Blocked by glab-merge-gate: MR id `%s` is a shell expansion, so the gate cannot look it up. "
              "Merge by literal number." % a,
              file=sys.stderr)
        sys.exit(2)
    i += 1
view = ["glab", "mr", "view"] + ([iid] if iid else []) + (["-R", repo] if repo else []) + ["-F", "json"]
try:
    out = subprocess.run(view, cwd=cwd, capture_output=True, text=True, timeout=20)
    mr = json.loads(out.stdout) if out.returncode == 0 else None
except Exception:
    mr = None
if not isinstance(mr, dict):
    print("glab-merge-gate: could not look up the MR (%s); the pipeline gate did NOT run." % " ".join(view), file=sys.stderr)
    sys.exit(0)
if mr.get("detailed_merge_status") in ("conflict", "need_rebase") or mr.get("has_conflicts"):
    print(
        "Blocked by glab-merge-gate: MR !%s has merge conflicts or needs a rebase. Rebase it onto the target branch first." % mr.get("iid", iid or "?"),
        file=sys.stderr,
    )
    sys.exit(2)
# Why: `glab mr merge` waits only for a RUNNING pipeline, so with none it merges unverified and prints the same URL as a gated merge;
# a conflicted MR likewise prints the URL and stays open. glab itself refuses a failed pipeline even ungated.
pipeline = mr.get("head_pipeline") or mr.get("pipeline") or {}
status = pipeline.get("status")
no_auto = "--auto-merge=false" in args or any(
    a == "--auto-merge" and i + 1 < len(args) and args[i + 1] == "false" for i, a in enumerate(args))
if status == "running" and no_auto:
    print("Blocked by glab-merge-gate: MR !%s has a running pipeline and --auto-merge=false merges now, before it "
          "finishes. Wait for the pipeline to succeed, or drop --auto-merge=false to merge when it does."
          % mr.get("iid", iid or "?"), file=sys.stderr)
    sys.exit(2)
if status in ("running", "success"):
    sys.exit(0)
print(
    "Blocked by glab-merge-gate: MR !%s has %s. Wait until head_pipeline is running (merge then sets "
    "auto-merge) or success. No CI in the repo: prefix GLAB_MERGE_UNGATED=1. Failed pipeline that cannot "
    "pass by design: verify another way, say how, and after the user agrees merge with "
    "`glab api -X PUT projects/:id/merge_requests/<iid>/merge`."
    % (mr.get("iid", iid or "?"), "no pipeline yet" if not status else "a %s pipeline" % status),
    file=sys.stderr,
)
sys.exit(2)
'

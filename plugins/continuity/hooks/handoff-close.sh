#!/usr/bin/env bash
# hook-version: 1   # bump on any behaviour change
# Stop: close this session's own herdr pane once it has handed its work to a successor.
#
#   handoff-close.sh mark <successor>   the session runs this, after the successor is seen working
#   handoff-close.sh unmark             take it back
#   handoff-close.sh                    the Stop hook: if this session is marked, start the watcher
#
# WHY: a chain of sessions that hand off overnight leaves every finished link open, and the operator
# exits them by hand in the morning. "Finished" and "waiting for the operator" look the same from
# outside, so idleness alone never closes anything: only a session that says it handed off is closed.
#
# WHY A DETACHED WATCHER and not a close in the hook: another Stop hook may hold the turn open, and the
# final message has to reach the transcript. The watcher closes the pane only when ALL of these hold:
#   - the session's own status is `idle` (a running background shell shows as `shell`, a turn as `busy`)
#   - no subagent of it has written to its transcript for a while (their reports come back to this session)
#   - the successor is still a live herdr agent
#   - the pane is not the focused one, so nothing vanishes while it is being read
# and it gives up, leaving the pane open, as soon as the operator has sent a message since the mark.
#
# FAILS OPEN: anything missing or unreadable means the pane stays. Nothing is lost when one closes: the
# transcript stays on disk and `claude --resume <id>` brings the session back. Does nothing outside herdr.
# Log: ~/.claude/state/handoff-close/log (last 200 lines kept).
set -uo pipefail
[ "${HERDR_ENV:-}" = "1" ] || { [ $# -gt 0 ] && echo "not inside herdr: nothing to close"; exit 0; }
command -v herdr >/dev/null 2>&1 || exit 0
mode=${1:-hook}
payload=""
[ "$mode" = hook ] && payload=$(cat 2>/dev/null || true)

PROG=$(cat <<'PY'
import fcntl, glob, json, os, pathlib, re, subprocess, sys, time
from datetime import datetime

mode, arg = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "")
home = pathlib.Path.home() / ".claude"
state = home / "state" / "handoff-close"
POLL = float(os.environ.get("HANDOFF_CLOSE_POLL", 30))
QUIET = float(os.environ.get("HANDOFF_CLOSE_QUIET", 1200))   # a subagent's single call can run 10 minutes
LIMIT = float(os.environ.get("HANDOFF_CLOSE_LIMIT", 43200))


def log(sid, event, **kw):
    try:
        f = state / "log"
        old = f.read_text().splitlines()[-199:] if f.exists() else []
        extra = "".join(" %s=%s" % i for i in kw.items())
        old.append("%s session=%s event=%s%s" % (time.strftime("%Y-%m-%dT%H:%M:%S%z"), sid, event, extra))
        f.write_text("\n".join(old) + "\n")
    except OSError:
        pass


def agents():
    """Live herdr agents, or None when herdr can't be asked."""
    try:
        r = subprocess.run(["herdr", "agent", "list"], capture_output=True, text=True, timeout=15)
        return json.loads(r.stdout)["result"]["agents"]
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError):
        return None


def sid_of(a):
    return (a.get("agent_session") or {}).get("value")


def status(sid):
    for p in glob.glob(str(home / "sessions" / "*.json")):
        try:
            d = json.load(open(p))
        except (OSError, ValueError):
            continue
        if d.get("sessionId") == sid:
            return d.get("status") or "unknown"
    return None


def transcript(sid):
    return next(iter(glob.glob(str(home / "projects" / "*" / (sid + ".jsonl")))), None)


def spoke_since(path, when):
    """Has the operator sent anything since `when`? Everything counts that isn't known to come from a machine:
    a slash command carries no origin at all, and an unknown origin must keep the pane open."""
    for line in open(path, encoding="utf-8", errors="replace"):
        if '"user"' not in line and '"queued_command"' not in line:
            continue
        try:
            d = json.loads(line)
            if datetime.fromisoformat(d["timestamp"].replace("Z", "+00:00")).timestamp() <= when:
                continue
            a = d.get("attachment") or {}
            if d.get("type") == "user":
                c = (d.get("message") or {}).get("content")
                if d.get("isMeta") or d.get("isSidechain") or (isinstance(c, list) and any(
                        isinstance(b, dict) and b.get("type") == "tool_result" for b in c)):
                    continue
            elif a.get("type") != "queued_command":
                continue
            o = d.get("origin") or a.get("origin") or {}
            if o.get("kind") not in ("peer", "task-notification", "auto-continuation"):
                return True
        except (ValueError, KeyError, AttributeError, TypeError):
            continue
    return False


def watch(sid):
    lock = open(state / (sid + ".lock"), "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return   # a watcher from an earlier turn is already on it
    mark, end = state / (sid + ".mark"), time.time() + LIMIT
    try:
        while time.time() < end:
            time.sleep(POLL)
            if not mark.exists():
                return log(sid, "unmarked")
            st = status(sid)
            if st is None:
                mark.unlink(missing_ok=True)
                return log(sid, "already-gone")
            tr = transcript(sid)
            if not tr:
                mark.unlink(missing_ok=True)
                return log(sid, "kept", why="no-transcript")
            if spoke_since(tr, mark.stat().st_mtime):
                mark.unlink(missing_ok=True)
                return log(sid, "kept", why="operator-spoke")
            if st != "idle":
                continue
            subs = glob.glob(tr[:-6] + "/subagents/**/*.jsonl", recursive=True)
            if any(time.time() - os.path.getmtime(p) < QUIET for p in subs):
                continue
            live = agents()
            if live is None:
                continue
            me = [a for a in live if sid_of(a) == sid]
            if len(me) != 1 or me[0].get("focused") is not False:
                continue
            if not any(a.get("name") == mark.read_text().strip() and sid_of(a) != sid for a in live):
                mark.unlink(missing_ok=True)
                return log(sid, "kept", why="successor-gone")
            pane = me[0]["pane_id"]
            mark.unlink(missing_ok=True)
            r = subprocess.run(["herdr", "pane", "close", pane], capture_output=True, text=True, timeout=15)
            return log(sid, "closed" if r.returncode == 0 else "close-failed", pane=pane, rc=r.returncode)
        mark.unlink(missing_ok=True)
        log(sid, "kept", why="timed-out")
    finally:
        (state / (sid + ".lock")).unlink(missing_ok=True)


if mode == "hook":
    try:
        sid = str(json.loads(os.environ.get("PAYLOAD") or "{}").get("session_id") or "")
    except ValueError:
        sid = ""
    if re.fullmatch(r"[\w-]+", sid) and (state / (sid + ".mark")).exists():
        subprocess.Popen(["bash", os.environ["SELF"], "watch"], env={**os.environ, "HANDOFF_CLOSE_SID": sid},
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
    sys.exit(0)

sid = os.environ.get("HANDOFF_CLOSE_SID") or os.environ.get("CLAUDE_CODE_SESSION_ID") or ""
if not re.fullmatch(r"[\w-]+", sid):
    sys.exit("no session id: nothing marked")
state.mkdir(parents=True, exist_ok=True)
if mode == "watch":
    watch(sid)
elif mode == "unmark":
    (state / (sid + ".mark")).unlink(missing_ok=True)
    print("unmarked: this pane stays open")
elif mode == "mark":
    live = agents()
    if live is None:
        sys.exit("herdr did not answer: nothing marked, this pane stays open")
    if not any(sid_of(a) == sid for a in live):
        sys.exit("this session is not a herdr agent: nothing marked")
    nxt = [a for a in live if a.get("name") == arg and sid_of(a) != sid]
    if not arg or not nxt:
        sys.exit("no other live herdr agent is named %r: nothing marked, this pane stays open" % arg)
    if nxt[0].get("agent_status") != "working":
        sys.exit("%s is %s, not working: nothing marked. Check that it took its brief, then mark again"
                 % (arg, nxt[0].get("agent_status")))
    (state / (sid + ".mark")).write_text(arg + "\n")
    log(sid, "marked", successor=arg)
    print("marked: this pane closes by itself once this session is idle, no subagent has been active for %d minutes "
          "and it is not focused. Anything the operator types here cancels that." % (QUIET // 60))
else:
    sys.exit("usage: handoff-close.sh mark <successor> | unmark")
PY
)

if [ "$mode" != hook ]; then
  exec python3 -I -c "$PROG" "$@"
fi
SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")" PAYLOAD="$payload" \
  python3 -I -c "$PROG" hook
exit 0

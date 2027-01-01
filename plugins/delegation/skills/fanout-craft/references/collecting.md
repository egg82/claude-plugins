# Keeping and collecting results

Detail behind `SKILL.md` §4 and §5. Load when a child died or returned less than
expected, before a long tool-heavy fan-out, and to check what a run cost.

## 4. Keep the findings when an agent dies

**What the harness already does for you.** Every subagent transcript is persisted beside the session
(`<project>/<session>/subagents/agent-<id>.jsonl`), with a sidecar carrying `agentType`, `description`,
`toolUseId` and `spawnDepth`. A finished child's work therefore survives its parent's death on its own.
Don't build a relay upward to protect against that; the storage exists already, and a relay buys
attention rather than durability.

**Where it stops, and this is the sharp edge: the harness keeps text the child actually emitted.** An
agent killed mid-tool-call, having produced only tool calls and no prose, leaves nothing behind. One
reported run burned 5.8M tokens across 146 agents and kept none of it.

**So on any long or tool-heavy fan-out, brief children to write findings to a file as they go and
return a pointer, not a payload.** This is Anthropic's published multi-agent guidance, and it *lowers*
total token use rather than raising it: references stop large outputs being copied through conversation
history at every level.

**But do not name that file `findings.md`.** The Write tool refuses report-shaped `.md` filenames for
subagents — *"Do NOT Write report/summary/findings/analysis .md files"* — so a brief that says "write
your findings to `findings.md`" produces children that silently cannot persist anything and dump the
whole payload into the return channel instead. That is precisely the durability this section is trying
to buy, lost to a filename. Observed on an audit fan-out where two of five children hit it; both
reported it only in passing, so a brief can fail this way without looking broken. Ask for a data-shaped
artifact instead — `<area>-findings.jsonl`, `<area>-notes.txt`, one record per finding — which also
survives being concatenated across siblings.

**Locally, finished children are captured automatically.** A `SubagentStop` hook
(the delegation plugin's `subagent-digest` hook) appends each child's final message to
`~/.claude/agent-digests/<session-id>.jsonl` at zero token cost. After a session is killed, that file
is where the digests are. Note two observed quirks, both contradicting the documented payload:
`stop_reason` is `null` even on a clean finish, and `transcript_path` refers to the *parent* session —
the agent's own transcript arrives as `agent_transcript_path`.

**Whether the hook fires when a child is killed by a usage limit is untested.** Do not assume that
coverage.

## 5. Collect, and check the cost afterwards

**An agent showing `completed` is not proof it delivered.** Read what came back before treating a topic
as covered; a stalled or truncated agent reports the same status as a finished one.

**"Waiting on its own background work" is not disobedience.** The harness moves any foreground call past
10 minutes into the background, so a child briefed against backgrounding lands there anyway: usually a
suite, or a wait on a queued CI job. Orchestrators have read it as an ignored rule and proposed a gate. Ask
what the call was waiting on and fix the brief's wait (`references/brief-hazards.md`), not the child.

**A writer does not wait out its own PR's CI; the orchestrator's merge step does.** A writer briefed to
watch CI spends most of its life in the watch, and each fix-and-push restarts the whole pipeline. Brief
writers to push, open the PR, report and end. The orchestrator's merge step waits on CI and sends the writer back with
the failing check. A writer that keeps pushing to clear CI is a sign the expensive check's output isn't in
its hands. Don't replay a suite on the workstation to get it: CI's runners are parallel and the host is
shared. Have CI upload the output as an artifact, and give the writer a pull command, so one red run plus
one push settles it. (Measured case: `references/brief-incidents.md`, "Writers waiting out their own CI".
Enforced: `subagent-wait-gate.sh` blocks `gh run watch`, `gh pr checks --watch`, `glab ci status --live`,
`glab ci trace` and `glab ci view` in a subagent.)

**A child cannot see its siblings**, so its claims about "another session" are unreliable: sibling edits read as a
concurrent stranger. Three children in one run independently reported "this file was modified by another session,
left untouched"; every time the writer was a sibling, and one read the parent's own commit as "an unrelated
concurrent commit". Treat such claims as hearsay; check `git log`, mtimes and your dispatch list before repeating
them.

**A policy the user sets mid-run does not reach agents already running.** Their brief is frozen at spawn. When the
user changes how output ships ("batch the MRs", "no issues yet"), `SendMessage` every live child that could act on
it, in the same turn. A CI agent briefed to "open MRs" opened two after the user had said to open everything at once.

**A writer's code change gets a conformance check before you merge it:** the review checklist in the `agentic-engineering` skill (honest ledgers, structure separate from behaviour, tests proven able to fail, design narrowed). The writer's tests carry correctness; do not re-review it for taste.

**Anything you just started is load, and a measurement inside its wake measures the wake.** Your own children running queries (an endpoint read 2.25s mid-fan-out, 0.3s after), and equally a deploy, restart, migration, backfill, cache flush or VACUUM (an absurdly slow reading sixty seconds after a rollout). It is a plausibly slow number, exactly what a performance hunt hopes for, so it gets a real-code cause attached. Take baselines before or after, never during, and before believing a latency ask the system what else is running (`pg_stat_activity`, `top`, queue depth, run list). Same for any shared thing the children hammer: an API, a rate-limited upstream, a CI runner, the disk.

**Don't exit while a child is live** — and if you must, name what is outstanding, so the caller reads a
gap as a gap rather than as a null result.

**After an expensive run, the sidecars tell you what actually happened.** `spawnDepth` across
`subagents/*.meta.json` shows immediately whether depth held:

```
python3 - <<'PY'
import json, glob, os, collections
files = glob.glob(os.path.expanduser("~/.claude/projects/*/*/subagents/*.meta.json"))
c = collections.Counter()
for f in files:
    try:
        c[json.load(open(f)).get("spawnDepth")] += 1
    except Exception:
        c["unreadable"] += 1
print("scanned %d sidecar(s)" % len(files))
print(sorted(c.items(), key=lambda kv: str(kv[0])))
PY
```

**Read the scanned count before the histogram** — zero sidecars prints the same empty distribution as
"depth held". Narrow the glob to one session directory for a single run. A healthy research run is
mostly depth 1. On the run behind this skill it was 7 / 15 / 30 across depths
1 / 2 / 3, with 84% of the spend below the depth actually requested.

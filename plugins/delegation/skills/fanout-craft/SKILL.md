---
name: fanout-craft
description: "How to delegate to subagents or peer sessions affordably without losing work: model per agent, the brief, collecting results. Use BEFORE spawning subagents for research, sweeps or parallel work, before a controller session or rehearsing one on a fixture, when a fan-out returned less than expected, when a repo's sessions fill context fast or start slowly, and before heavy local work, CI or an API burst on a shared host. NOT whether you may fan out."
---

# Fan-out craft

The authorization to fan out is a standing one and lives in memory. This is the method: how to spend it without
burning a rate-limit window or losing the work at the end. The rules are here; the reasons, incidents and
measurements are in `references/`, so open one only when its row applies.

**The cost is roughly `agents × turns × context`, and the last term is the one that bites:** every agent re-reads its
whole context on every turn. Many short-lived agents are cheap; a few long-lived ones are not. So:

- **One bounded item per agent**, sized like a PR, with a stop condition the agent can check. When that condition is
  "until it works", add a budget and a handoff file to write when the budget runs out.
- **A follow-up that doesn't need the agent's accumulated context goes to a fresh agent** with a short handoff
  (branch, sha, what's left). Resume only for a quick fix inside what it just built.
- **Long work is a queue** (the forge's issues, or a file), one fresh agent per task. The queue is the memory.
- The delegation plugin's `subagent-context-gate` hook enforces this: messaging a subagent past 120k needs a leading `[same-task]`; a subagent
  is told to hand back at 200k and refused all but `SubagentHandback` at 250k. A prompt line `context-budget: <N>k`
  raises it for one agent that must stay one session.

**Which reference to load:**

| situation | file |
|---|---|
| sizing a fan-out, a gate refused a spawn, an agent ran far too long | `references/cost-and-models.md` |
| quoting a model ratio, or doubting the §1 rule after a model release | `references/model-choice-evidence.md` (re-measure with `model-golf`) |
| the task has a reference to match, or comes from a written queue | `references/brief-writing.md` |
| briefing a child that edits code or owns resources | `references/brief-writers.md` |
| briefing a research, review or audit child | `references/brief-readers.md` |
| a child that runs slow work, touches credentials or approvals, or might spawn | `references/brief-hazards.md` |
| a brief rule sounds arguable | `references/brief-incidents.md` |
| dealing a tree, a source list or a hunt out to several agents | `references/partitioning.md` |
| a child died or returned too little, a long tool-heavy run, or checking a run's cost | `references/collecting.md` |
| starting or driving a peer session (§4b) | `references/peer-sessions.md` |
| coordinating several peer sessions | `references/orchestrator-protocol.md` |
| testing an orchestrator (or its rules) on a fixture before trusting it with real peers | `references/orchestrator-trials.md` |
| a repo's sessions fill up fast, start slowly or hand off often | `references/session-economy.md` (measures that repo first) |
| heavy local work, a pipeline or an API burst while other sessions run | `references/shared-resources.md` |

## 1. Choose the model per agent

**Haiku for bounded, verifiable, single-source work; sonnet as the default worker; opus when the agent itself must
decide what "done" means** (synthesis, ambiguity, cross-source aggregation, an open-ended hunt).

- **Always name `model`.** Omitting it silently inherits the session's.
  The `spawn-model-gate` hook refuses a spawn without one, and refuses opus unless the prompt carries `[opus: <reason>]`.
- **Bound opus's scope in the brief**; on open-ended work it expands it.
- Pass `effort` only if the `Agent` schema you see lists it; older versions drop it silently.

## 2. Write the brief

- **What the run depends on goes in the prompt text.** Constraints written elsewhere often don't land.
- **Name the skill to load, don't summarize it**: *"load the `<name>` skill first"*. Read that skill yourself before
  writing the rest: the brief's scope wins over the skill's, so a narrower task silently drops the skill's other steps.
- **Brief against the artifact, not a description of it**, above all not your own from memory. If the real thing is
  on disk, at a URL or in a running system, hand it over and make matching it the acceptance criterion.
- **Check a queue item is still open before dispatching it.** One grep or API call.
- **Spawn `subagent_type: "worker"`** (`"delegation:worker"` from the plugin). It skips the user's preference files (~22k tokens cheaper) and its definition
  already carries the leaf, refusal, waiting, shared-checkout, secrets and report-filename rules. It also skips the
  project's CLAUDE.md, so it reads that before editing a repo. Write in anything else it needs from the preferences.

**Every brief carries these**; a `worker` needs only the task-specific ones:

- **Leaf:** *"do not spawn subagents, and no forks"* (`brief-hazards.md`).
- **Refusals:** *"if the permission classifier denies something, do not route around it; say what you needed and carry
  on without it."* Work needing the user's approval stays in the parent (`brief-hazards.md`).
- **Waiting:** no `run_in_background`, `Monitor` or foreground `sleep`; `timeout: 600000`, calls split under 10
  minutes. If a run is backgrounded anyway, end the turn, never poll (`brief-hazards.md`).
- **Its own scratch subdirectory**, and a **findings path written as it goes**, even for a read-only agent
  (`brief-readers.md`).
- **Siblings:** say they are running and what each owns; a child cannot see them.
- **Readers:** a numeric budget (`~12 searches and ~10 fetches, then report`), "a well-supported null is a valid
  answer", `search-craft` before the first search. Scope a reviewer or hunter to correctness and requirement gaps.
- **Writers:** a worktree under `$HOME`, its own test database and port, explicit worker counts, the target tests to
  run, a commit after each verified step, *"never raise a held count or loosen a check to pass"*, and push, open the
  PR, report and end: the merge step waits for CI, not the writer (`brief-writers.md`, `collecting.md`).
- **No `ps` while credentialed commands run**; hand secrets over by file or env var (`brief-hazards.md`).

## 3. Prefer breadth at the top to depth underneath

- **Partition first, then hand out named slices, and count what was covered afterwards.** "The repo" gets you the
  interesting tenth of it.
- **Readers fan out wide; writers stay few** (2-3), because their implicit decisions conflict.
- **The seams are the parent's job:** when a slice reports a defect in something with callers, grep the whole tree.
- **Hunts and audits duplicate instead of partitioning:** N identical briefs. Children write branches and findings,
  never MRs or issues; the parent dedupes them and files once.
- **One agent per distinct source** is real parallelism; several queued behind one rate limiter are not.
- **A child that discovers more breadth returns the list upward**; only the root sees total spend.

## 4. Keep the findings when an agent dies

The harness keeps only text a child actually emitted. So on a long or tool-heavy run, **children write findings to a
file as they go and return a pointer, not a payload.** Give it a data-shaped name (`<area>-findings.jsonl`,
`<area>-notes.txt`): the Write tool refuses subagents report-shaped names such as `findings.md`. Each finished child's
last message is also in `~/.claude/agent-digests/<session-id>.jsonl` (the `subagent-digest` hook).

## 4b. Peer SESSIONS, when the work should not land in your context

A subagent's report comes back into your context; a peer's transcript never does. **Use a peer for long-running work,
another repo, or a large result you need only the conclusion of.** For bounded work take the subagent: a peer cost
~1.4x more on a matched pair. Read `references/peer-sessions.md` before starting one, and
`references/orchestrator-protocol.md` before coordinating several.

- **Nothing wakes you when a peer finishes.** In the first message, tell it to message you when it finishes, stops early
  or blocks, to cap its reply, and to say *done, nothing armed* or *done, waiting on X*.
- **Keep the queue, the protocol and the list of outstanding peers** in the repo: compaction loses them. Name outstanding peers
  when you report.
- **Verify what a peer hands you before relaying it**; never retype an identifier it wrote, and never relay its
  list of the user's open items.
- **Never ask a peer to do something blocked in your own session.** Surface it to the user.

## 5. Collect, and check the cost afterwards

- **`completed` is not proof of delivery.** Read what came back before treating a topic as covered.
- **A child "waiting on its own background work" is not disobeying**; the harness backgrounds calls past 10 minutes.
  Fix the brief's wait.
- **Its claims about "another session" are hearsay**: usually a sibling, or you. Check `git log`.
- **A policy the user changes mid-run reaches running agents only if you `SendMessage` each one**, in the same turn.
- **Give a writer's change a conformance check before merging** (`agentic-engineering`'s review checklist).
- **Don't measure performance in your own wake**: children, deploys and migrations are load.
- **Don't exit while a child is live**, or name what is outstanding.

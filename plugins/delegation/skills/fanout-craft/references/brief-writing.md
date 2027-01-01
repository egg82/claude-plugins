# Writing the brief

Detail behind `SKILL.md` §2. Load when the task has a reference to match, comes from a
written queue, or a brief came back with the wrong thing done.

## 2. Write the brief

**Name the skill, don't summarize it.** A subagent that merely sees a skill in its listing usually does
not open it — measured at 9 of 25 on one fan-out, every one of which had it listed. Write *"load the
`<name>` skill first"* into the prompt. Don't paste the skill's rules into the brief instead: that copy
drifts the moment the skill is edited, the same defect as a button wired to nothing.

**Constraints in the brief land; constraints elsewhere often don't.** This is the single most reliable
finding about briefs. Anything the run genuinely depends on goes in the prompt text, even if it is also
written somewhere the agent theoretically reads.

**When the target exists as an ARTIFACT, brief against the artifact — never against someone's list
about it.** A screenshot of the desired result, a reference implementation, a captured known-good
output: hand the child the thing itself and say "match this". A summary of it, however good, is a
lossy projection, and the agent optimises the projection. (A reviewer's thirteen-item list that never
mentioned structure: `references/brief-incidents.md`.)

The tell is a brief that cites a document when a file would do: "per the review", "as the notes say",
"following the audit". If the artifact is on disk, name its path and make matching it the acceptance
criterion. Keep the summary as a ranked hint about *where to start*, not as the definition of done.

**The harder version: the summary you wrote YOURSELF, from memory, with no document to notice.**
The tell above assumes a write-up exists to point at. It does not fire when *you* are the write-up —
and recalling something well feels exactly like having it. **Actually look at the references,
generalize the design, then conform it to the app.**

So: **before briefing from a description, ask where the real thing is.** On disk, at a URL, in a
running system, in a screenshot you could take. If it is reachable, reaching it is the brief. And
when the reference is *several* things, say so explicitly — what they share is the generalizable
grammar, what is unique to one is that one's signature, and an agent told to match "the style"
will otherwise clone whichever it saw first.

**Before dispatching from a written queue, check the item is still open.** A queue entry is a claim
about the codebase from whenever it was written, and nothing marks it stale when someone ships it
without deleting the entry. Measured in one afternoon: two agents in a row were sent after items
that had shipped days earlier, and each spent its whole run proving so. One grep or one API call
answers "is this still true?" — run it before writing the brief, not inside it.

**Spawn `subagent_type: "worker"`** (the delegation plugin's `worker` agent, `"delegation:worker"` when installed
from the plugin; its `spawn-model-gate` hook steers general-purpose to it). It starts without the user's preference
files, which saves ~22k tokens per agent on every turn, and its definition already carries the leaf, refusal,
waiting, shared-checkout, secrets and report-filename rules below. So a worker brief needs only the task-specific
lines: scratch dir, siblings, findings path, budget, skills to load, writer specifics. It also skips the project's
CLAUDE.md, so it reads that itself before editing a repo. Anything a child needs from the user's preferences beyond
its definition must be written into the brief.

**Every brief also carries these lines** — each one exists because a child without it failed; the
detail and the incident are in the `references/` file named:

- **Spawning:** *"you are a LEAF agent: do not spawn subagents, and no forks"* — nothing enforces it, and
  a fork inherits the parent's worktree, containers and credentials (`brief-hazards.md`).
- **Refusals:** *"if the permission classifier denies something, do not route around it; say what you
  needed and carry on without it."* Work that needs the user's approval stays in the parent: approvals
  do not cross into a subagent (`brief-hazards.md`).
- **Waiting:** no `run_in_background`, no `Monitor`, no foreground `sleep`; blocking calls in small
  batches, and `timeout: 600000` with calls split under 10 minutes for suites and builds — or the child
  returns "waiting for…" and nothing else (`brief-hazards.md`). `Monitor` is refused in a subagent by the delegation plugin's `subagent-wait-gate` hook. A background shell is allowed (a run past ten minutes is backgrounded anyway, and its completion resumes the child), so the brief says: on a backgrounded run, end the turn, never poll.
- **Its own namespace:** a scratch subdirectory per agent, not just a unique final output path
  (`brief-readers.md`).
- **Siblings:** say that siblings are running and name what each owns; a child cannot see them.
- **A findings path, written as it goes** — even, especially, for a read-only agent (`brief-readers.md`;
  filename rule in §4).
- **For readers:** a numeric budget (`~12 searches and ~10 fetches, then report`), "a well-supported null
  is a valid answer", and for research *"load the `search-craft` skill before your first search"*
  (`brief-readers.md`). **Scope a reviewer or hunter to correctness and requirement gaps**: given an open
  "find anything" brief it always finds something, and chasing that adds abstraction layers and defensive code.
- **For writers:** a worktree under `$HOME` (not the scratchpad), its own test database and port, explicit
  worker counts, the target tests to run (a full-suite run in a subagent is gated), a commit after each
  verified step, and *"never raise a held count or loosen a check to
  pass"* — that rule is owned by `agentic-engineering` (`brief-writers.md`).
- **No `ps` while credentialed commands run** — argv leaks bearer tokens into the transcript; hand secrets
  over by file or env var (`brief-hazards.md`).

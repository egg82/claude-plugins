---
name: knowledge-routing
description: Route a fact by what would make it wrong, not by what it is about — skill, doc, keyed data file, or global memory.
metadata:
  type: feedback
---

Before writing a fact down, ask **what would make it wrong** — that decides where it lives:

| Goes stale when… | Home |
|---|---|
| you deliberately revise the method | the skill's `SKILL.md` |
| the code beside it changes | a doc in that directory |
| the world moves underneath you | a keyed data file beside the runs (`known-benign.md`, `decisions.jsonl`) |
| this session ends (branches, worktrees, paused agents, peer agreements) | the next session's **prompt**; if it won't fit, `~/.claude/HANDOFF-<topic>.md`, which the receiver reads and **deletes first** so no stale handoff outlives it. The queue stays in the repo's queue file, pointed to, never copied |
| never — it's how you want work done | global memory (`~/.claude/memory/`) — the **last** resort |

- **A skill must survive being handed to someone else**: MAC addresses, counts, dated "validated on…",
  device names go in a companion file beside it (a per-instance notes file, `config.json`).
- **A skill exists only when something loads it; a memory is always resident.** Agents skipped a skill
  named in their first line ~9% of the time under long multi-constraint briefs (0% on short focused
  ones). So memory = the trigger plus the rules that must fire unloaded; skill = the method; the overlap
  is deliberate. A skill's `description` is part of it: extend the trigger when you extend the skill.
- **Record no-op verdicts** ("looked, it's fine"), keyed by subject: nothing else records what was
  rejected, so it gets re-derived, sometimes wrongly.
- **Capture while it's live**, into the artifact that owns it; end-of-session retros leave platitudes.
- **A doc that REQUESTS an upstream change goes wrong the moment it lands**: write what will be true
  when they act. **Cite the SUBJECT, never a position or number** ("ADR-0007", "item 3", "step 4"):
  reordering breaks it with no diff at the citation site. Write the claim or a path whose name says its
  subject, and gate that cited paths resolve. Applied migrations (hash-checked at deploy) are exempt.
- Colocation is the forcing function: a doc beside the code moves and dies with it. Instead of
  "remember to update this", add a check that reports drift (`config-hygiene`).
- **Adding to anything that routes by symptom: the row names every entry answering that symptom.** Grep
  the neighbours for the mechanism you just wrote up; the one you duplicate is the one that contradicts you.

Reasoning and cases: `config-hygiene`'s `references/knowledge-organization.md`.

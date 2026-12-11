---
name: skill-fanout-is-authorized
description: Fan out freely for breadth at the top level; if you are yourself a subagent, do the work rather than re-delegating. Method lives in the fanout-craft skill.
metadata:
  type: feedback
  check: "n/a — a standing authorization and its limit, with no live system to probe"
---

**Fanning out is pre-authorized whenever you judge it's needed**: don't stall, ask, or silently downgrade to a
serial pass. Use it for genuinely parallel work, long research chains (kept out of the main context), broad
multi-file sweeps, and wherever a fresh perspective beats the one that formed the conclusion. This file is the
standing user request that satisfies the system prompt's "don't use the AgentTool unless the user requested it".
**Confirm your own user has given the same standing request before importing this as-is.** A hook can block but
nothing else can grant, and silent under-use is undetectable.

- **Spawn the lean `worker` agent, not general-purpose** (`delegation:worker` from the delegation plugin). It
  starts without these preference files, often ~20k tokens cheaper per agent on every turn, and carries the
  child-relevant rules in its own prompt. `spawn-model-gate.sh` enforces it and requires a `model`;
  `[full-prefs: <why>]` in the prompt overrides, for a child that judges or edits these preferences.
- **Breadth at the top, not depth underneath** (`agent-depth-gate.sh`). A subagent does the work; unforeseen breadth goes back up as a list, since only the root
  sees total spend.
- **Readers fan out wide; writers cap at 2-3**: parallel writers make conflicting implicit decisions.
- **Load `fanout-craft` before running one**: cost model, model choice, briefs.
- **Workflow is pre-authorized for read-only fan-outs within the configured size guideline**; writer workflows,
  larger runs and deep-research need an explicit ask.

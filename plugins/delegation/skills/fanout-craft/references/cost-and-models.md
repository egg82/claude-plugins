# Cost model and model choice

Detail behind `SKILL.md`'s opening and §1. Load when sizing a fan-out, when a gate
refuses a spawn, or when an agent ran far longer than its task.

## The cost model

**The cost model, because it is not intuitive.** A fan-out costs roughly `agents × turns × context`.
The first term is the one people watch and the last is the one that bites: every agent re-reads its
entire context on every turn, so a research agent that has fetched twenty pages pays for those twenty
pages again on turn 21, and on turn 50 — one research run spent 57% of a five-hour Max window this way.
Cached input is discounted (0.1x), not free.

The lever with the best ratio is therefore **turns and context per agent**, not agent count. A wide,
flat fan-out of short-lived agents is cheap. A narrow, deep one of long-lived agents is not.

**Builders hit the same wall by being resumed.** A writer handed follow-up after follow-up (measure, then
fix the ceiling, then clean the history, then rebase) grows into the deep shape, for hours (the user's observation: very
large, long work on one subagent usually uses more tokens than splitting it up). Split at the brief: one bounded item
per agent, and a follow-up that doesn't need the agent's accumulated context goes to a fresh agent with a
short handoff (branch, sha, what's left). Resume only for a quick fix inside what it just built.
Enforced by the delegation plugin's `subagent-context-gate` hook: a `SendMessage` to a subagent past 120k needs a
leading `[same-task]`, and a subagent is told to hand back at 200k and refused all but `SubagentHandback` at 250k; a
spawn prompt line `context-budget: <N>k` raises the budget for one agent that must stay one session (a playtester).

**More often they get there on a single brief** — nearly every very long agent measured was never
resumed. Their briefs were already "steps", but each step was still open-ended ("tune
until green") or several items in one ("fix D1–D4", "build X and Y"). Size a step the way a reviewer sizes
a PR: one item, with a stop condition the agent can check. When the stop condition is "until it
works", also give it a budget and a handoff file to write when the budget runs out.
For a long piece of work, run **one task per fresh agent from a queue** (the forge's issues, or a queue file)
whose items the agent only flips: a long-lived agent drifts and its context fills; the queue is the memory.

## 1. Choose the model per agent

**Read this section's own failure first, because it is the one that actually happens.** This rule and
its measurements have been in this skill, correct, and a 14-agent fan-out was still run with `model` omitted on
every single call — so all 14 inherited the session's Opus, at a cost that hit the session cap. Most of
those agents were bounded single-source work that sonnet clears at 94%.

The lesson is not "the guidance was missing." It was resident, in a loaded skill, named explicitly by
the memory that authorises fan-out. **Omitting `model` is a decision that does not feel like one** —
inheriting is silent, costs nothing at the call site, and shows up only on a bill. So treat an
unspecified `model` as an error in the brief, the same way you would treat a missing output path.

**That is now enforced, not advised.** The delegation plugin's `spawn-model-gate` hook is wired as a
`PreToolUse(Agent)` hook and blocks a spawn that omits `model`. Two exemptions: `subagent_type: "fork"`
(a fork ignores a `model` override by design, so the rule cannot be satisfied) and an agent type whose
own definition sets `model:` in its frontmatter (the definition is the deliberate choice). It separately
blocks a Fable caller spawning Fable, explicitly or by inheritance, and it fails open on anything it
cannot parse.

**It also refuses `opus` unless the prompt says why.** Naming opus is no longer sufficient: the spawn
must carry `[opus: <reason>]`, because opus subagents have been the largest single line of usage on
a typical setup by a wide margin (record your own dated figures and re-measure command in
`~/.claude/local/fanout-craft/instance.md`). Sonnet or haiku need no justification. The token is greppable, so whether the
stated reasons were real is itself auditable later — and one edit is the whole cost of overriding it,
which is deliberate: this is a nudge with teeth, not a prohibition.

The `Agent` tool takes `model` (`opus` / `sonnet` / `haiku` / `fable`); the default is to inherit the
session's, which is exactly what the gate above refuses — name one.
**Whether it takes `effort` depends on the version.** Some list it in the `Agent` schema; older ones have it
only on `Workflow` and silently drop it on a spawn, so the agent runs at the session effort no matter what the
call says. Check the schema, and don't label a run with an effort it never had.

**The measured tables** (opus / sonnet / haiku with model varied and everything else held identical;
on bounded single-source work sonnet passed 94% to opus's 100%, and on the Opus 5.5 re-run all three
tied) are in `references/model-choice-evidence.md` — read it before quoting any ratio. To re-measure on
your own workload after a model release, use the `model-golf` skill. What the runs show, in one line each:

- **Cheap models hold on bounded single-source work and break on multi-source aggregation.**
- **Judge by cost, not token count** — haiku took more turns and was still cheaper.
- **On open-ended work opus expands scope** (half its extra findings came from files outside the
  package it was told to examine). Bound the scope explicitly in the brief when you spawn opus.
- **On a subscription the constraint is the one weekly pool**, and the per-model meter is a sub-cap
  on it, not a separate allowance.

So: **haiku for bounded, verifiable, single-source work; sonnet as the default worker; opus when the
agent itself must decide what "done" means** — synthesis, ambiguity, cross-source aggregation.

# Design before you codify

The rest of this skill assumes you know what you are building. This file covers the time before that:
writing the design, reviewing it for gaps, and what happens when it changes once code exists. Evidence
comes from three agent-built game repos (A, B, C) built this way.
What's been measured is narrow. SlopCodeBench (arXiv 2603.24755, §3.4) ran a plan-first prompt
on agents extending their own code. It lowered initial erosion, but it also contained the style rules,
and the style rules alone lowered erosion more. Its abstract says neither changed the rate of decay.
A vendor benchmark of spec-first tickets (Uvik, October 2026, unreplicated, ±10pp noise) found fewer
review defects on features, none on fixes, and slower merges. Agents rebuilding libraries from recovered
architecture docs matched the original module structure better (arXiv 2610.20068). Nobody has measured
design quality or rework across a codebase's life, so treat what follows as observed practice, not
proven effect.

## Writing the design

- **Write the design into the repo, as a docs-only change, before building it.** Repo A designs each
  content "week" in a docs-only PR and builds it one to three days later. B kept its design doc and
  story bible outside the repo for its first eight days. In that time they drifted: the doc kept a
  clause that a later decision had ruled out. A design the agents can't read is one they can't follow,
  and nothing flags when it goes stale.
- **Decide every detail that would otherwise come back as a question.** That covers how it looks and
  how it works, not only what it is and why: screens and layout, what the user sees when something
  fails or is empty, wording and tone, the flow from one step to the next. Which details matter
  differs per repo. A game needs art direction and how each choice feels; a service needs its API
  shape, errors and config; a CLI needs flags and output. Test each one by asking whether an agent
  building it would have to stop and ask. Usually it won't ask: it guesses, and the guess quietly
  becomes the design, to be found later as a redesign.
- **Carry the last project's lessons in as day-one rules.** Most of the up-front design that held was
  inherited. A's `engineering.md`: "each rule below is something [the previous app] started the
  other way and later had to undo, so here it holds from the first line of code." B then imported A's
  rules and a `lessons.md`.
- **Choose between designs instead of refining the first one.** A's redesign was "chosen from six
  competing designs". A human can also stress-test designs with lenses they choose ("what would this
  person actually feel?"; the abuse lens below). The model doesn't
  question a premise unless someone asks it to.

## Reviewing a design for gaps: a PM, not a gatekeeper

When reviewing someone's design before it is built, find what they forgot to decide. In a sample of
57 later design changes across A's week designs and B's design, classed by judgment, about 1 in 6 was
genuinely unforeseeable (craft and taste found in play). The rest were questions nobody asked (roughly
55-60%) or things designed and then lost before the code (roughly 20-35%). The designs covered the
happy path and the mechanics, and missed the lifecycle around them.

**Sweep one category at a time, not a generic checklist.** Reviewers each assigned one defect class
found about 35% more defects than ad hoc reading, and generic checklists did no better than ad hoc
(Porter, Votta and Basili 1995, replicated). The categories the designs missed:

- **Change after release:** what happens to existing saves and data when content or rules change?
  (B: a content change made live saves refuse to replay.)
- **Time and absence:** for every way time passes or the user skips ahead, what promised work can it
  skip over? What fills a stretch with nothing scheduled? What happens when a pool runs dry?
- **Rules meeting:** what if one thing finishes before another is answered?
- **What each item owes:** its docs and systems rows, where the user sees it, what records it adds.
  Put these in the plan. Repo A missed docs rows in 14 follow-up PRs.
- **Unproven fit:** "no new engine work" needs proof. Trial-write one item against the real loader
  before claiming it. A's week six claimed none and then added five engine features.
- **Where the canonical design lives:** the code and checks can only follow it if it's in the repo.
- **After a pivot:** sweep already-shipped work against the new direction.
- **Who uses it, and on what:** the first session, devices, accessibility. B's first docs said
  nothing about any of them.
- **Does it hold together over time:** who is where, and when, and what happened in between? Most of
  B's redesigns were story timelines that didn't add up ("didn't she leave on this date?"), and
  fixing them meant rethinking systems too.
- **Concepts standing in for specifics:** an element built on a general idea instead of a concrete
  background reads as flat. Examples are a character who is just "the shopkeeper", a persona who is just
  "a user", or a service that is just "the cache". B's characters had to be fleshed out with real
  histories, then given lens passes (psychology, timeline).
- **Abuse:** how would someone exploit this for infinite gold, or the equivalent?
- **Who it's for, and which decisions stay theirs:** design for the user who wants to do the thing,
  not for a hypothetical one who has to be protected from it. Name the decisions that are the point,
  and keep automation away from them. Repo A designed for the worst possible player. The engine
  auto-balanced the player's choices and the next step popped up, so play became clicking whatever button appeared, and
  the fix was the game's largest overhaul. The players it should have served were the ones who want
  to adjust things and occasionally have a choice go wrong to get more story.

**Have cold agents use the thing and give notes.** B's timeline gaps were caught by subagents
playing the game as testers, not by reviewing the design doc. The testers were deliberately not
given the docs, and were asked to critique as they went and note every "huh?" moment. A tester who
has read the design fills its gaps from the doc, so the "huh?" only appears to someone who meets it
the way a user does. Run this as soon as there is anything to use.

Game-specific questions (pacing, filler days, consequences the player can see) belong to the
`game-design` skill (game-dev plugin).

**How to ask without being pushy:**
- **Set a budget in code, not prose,** and lead with the strongest flags. An LLM interviewer has no
  stopping point (it ran to the turn cap in ReqElicitGym, a preprint), and its useful questions
  came late.
- **Anchor every flag in the designer's own text:** "the plan says X; it doesn't say what happens
  when Y." That's checkable. Don't offer opinions on taste, which is the designer's call, but do
  flag a look or behaviour the design leaves undecided so the designer makes that call.
- **Offer a default they can accept in one word.** If they choose not to decide, record it as a
  non-goal so it isn't asked again.
- **Don't look for the unforeseeable.** Play and taste find that, so don't fill the budget hunting
  for it.

## When the design changes

- **A design pivot is expensive in days, even when the diff looks clean.** In A and B, each round of
  "the story doesn't actually work" cost about a day to fix, and a round that changed systems cost
  roughly another day to get back through CI (owner's account). One such round: the bible came into
  the repo, and the rest of the day went on reconciling shipped lines, the calendar and the systems
  with it. Up-front design aims to save those days. It doesn't eliminate them, because some pivots
  come from use and taste, not missing specs: a tester's save breaking on a rules change, the project owner's
  "choice, not protection" direction (A), and features cut after living with them (C).
- **Gates keep a pivot safe, not cheap.** Those reworks landed with no held count raised and no check
  loosened, so the code came out of each pivot as well structured as it went in. Judge a pivot's cost
  by elapsed time, not by its diff: a tidy commit can sit on top of a day of rounds.
- **A gate encodes a design premise; when the premise goes, retire the gate on purpose.** Repo A built
  a release lock and save-continuity checks for a premise ("saves must carry forward"). The owner then
  dropped that premise before the first release, and the gates went in their own commits. Delete such a gate with
  a stated reason. Never loosen it quietly to get past it.
- **Design rules can over-protect.** A's protection-era rules "simulated the worst possible
  player, which watered the game down". The audit kept as gates only the invariants (a softlock, a runaway
  spiral, a tool user forced to babysit, a shown number that doesn't come true; defined in `game-design`,
  "A simulation fails only on invariants") and turned the rest into readouts. That is §1's "taste is a readout" rule, applied
  to design.

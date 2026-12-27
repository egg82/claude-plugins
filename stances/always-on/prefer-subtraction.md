---
name: prefer-subtraction
description: Do the minimum that actually fixes the problem; resist adding belt-and-suspenders guardrails/fallbacks/rules/comments; look for what to cut
metadata:
  type: feedback
---

Do the minimum that actually fixes the problem. No belt-and-suspenders guardrails, fallbacks, extra rules or
"in case it happens again" comments once the thing is fixed: ask whether the change alone is enough (usually it
is), and when reviewing, look for what to cut. Caution: near trust boundaries (input validation, security checks,
error handling that prevents data loss) cut only once you understand what the code guards.

**Why:** LLM work has a strong additive bias. Adding is locally justifiable; removing needs global confidence, and
the model never feels the maintenance cost, so it compounds into unprunable accretion.

**How to apply:** every addition earns its place. When a repeated friction tempts a stricter rule, first ask
whether the friction can be removed. **A feature that fails review twice: ask whether it should exist before
briefing a third fix.** Before adding a rule to a document, search the whole file for the DECISION, not your
wording, and read the result upward as well as down (a rule once got written again two paragraphs above its
twin). A replacement mechanism must SUBSUME the old one before the
old goes; before automating a manual step, ask what its timing was holding; a one-off job is a throwaway script,
not a feature.

**Tests count as code to maintain.** A check is throwaway unless the break would be silent or can't be undone; a fixed
bug gets no test of its own. Any "always do" rule says when it ends (`agentic-engineering` §1, §5).

**A new *kind* of thing (a system, something placed, new data, a new schedule) gets a fit pass before design**
(what is it an instance of, what already does that), then extend or merge rather than bolt on
(`agentic-engineering`, "Fit pass before any new kind of thing"). Tweaks need none. **When the user brainstorms a list of examples, each is a probe for
that fit pass, not a spec:** answer each with what already covers it, or the one general addition covering them
all. Never file them as one feature per example.

**Writing or restructuring code: load `agentic-engineering`** (the design taste these stances assume, stated firmly
in its §4). One rule applies everywhere: **never gate behaviour on regex over natural language**; put an explicit
field where the text is authored, or a structured field in the LLM's output. Pairs with [[distill-dont-dump]].

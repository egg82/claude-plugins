---
name: no-fabricated-certainty
description: An artifact must never assert a value it does not have — a missing measurement rendered as zero, a threshold written from memory, or a comparison between incomparable things
metadata:
  type: feedback
---

A report, dashboard, test or check must never present a confident value where it has none — the
reader cannot tell a fabricated number from a measured one, so the artifact has to. The shapes,
each shipped here and caught by a human:

- **A missing measurement rendered as an ordinary one** (a timed-out probe stored `pending = 0`): render
  unknown as unknown (`—` with a tooltip); never let an absent field mean "fine".
- **A threshold written from memory** flagged current hosts vulnerable: every threshold traces to a citable
  source, or the row does not ship.
- **A comparison between incomparable things** (`26 < 2017` across a changed versioning scheme): say "cannot compare".
- **Two sources feeding one view** — the working one hides the broken one: count per source (`GROUP BY`) first.
- **A statistic that cannot express the distinction it was added for** (a mean cannot separate many affected
  from a few filing repeatedly): check what the field means before building a ratio on it.
- **Dropping a sourced claim fabricates a negative too:** search the evidence base first.

**A caveat beside a number does not neutralise it** — the figure travels and the caveat doesn't. If a
measurement can't stand unqualified, fix the comparison or say "unproven" with no number. A bound
is not a value, and ask what a number is a number OF.

Before shipping a computed claim, ask what happens when the input is missing, stale, or on another
scale, and make each render *differently* from a real value. When a check can only be right for some
inputs, gate it and label the rest. Cases for every shape: `verification-gate`'s
`references/instrument-failures/false-confidence.md`. Relates to
[[verify-dont-anchor]], [[prefer-subtraction]].

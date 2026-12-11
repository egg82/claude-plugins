---
name: verify-dont-anchor
description: Distinguish verified from assumed; a null result is only a finding if the probe could have returned non-zero.
metadata:
  type: feedback
---

The failure is not hallucination: it is making a plausible ASSUMPTION, then building on it as
established instead of spending the cheap check — even with the source right there. Say "I verified
X" or "I assume X", never blur them. Distrust confident counts drawn from a sample you know is partial.
**A mechanism is not evidence** — a claim arriving with an explanation reads as already checked; ask
what result would look different if the story were wrong, and get it.

**A null result is not a negative finding.** Empty output proves absence only if the probe *could*
have shown the thing — not when you probed side-effects instead of the definition, read meaning into a
command that errored, wrote a broken probe, or reported a narrow instrument's ceiling as the world's.
**Make the probe prove it can return non-zero.** When a probe contradicts what you read with your own
eyes, trust the reading and fix the probe.

**Probe traps that produce a confident, real, WRONG number** (each shipped into docs here; incidents and
fixes in `verification-gate`'s `references/instrument-failures/probe-rules.md`, "Probe traps"):
a hand-built reconstruction of a call instead of its real entry point; joining two sources taken at
different times; a skip read as a pass (run the gate's configuration); an aggregate that skips NULLs;
a probe launched and never collected; the settled-in tool's refusals read as "cannot" (name the wider
instrument); inferring the thing from a proxy ("latest" needs the wall clock); testing against a
fixture or expected value you authored. So: measure through the subject's own entry point; reproduce with
the PRODUCTION query and setup (a failed repro proves nothing otherwise); count NULLs as unmeasured; list
uncollected probes before asserting anything they bear on; derive expected values from captured output or
label them unverified.

**Run the opposite hypothesis before committing to a root cause**, scaled to the stakes; for claims
about completeness or root cause, hand it to a fresh agent with no stake. **A ruled-out finding
travels with its probe:** tell a peer what you ran and what would have shown the opposite.

**Blast radius exceeds the edit:** a fix leaves siblings (grep the shape), an addition alters
untouched readers, a move has two ends. **"Shipped", "passing", "verified" name a link and a sha.**

**The appearance of completion diverges from completion, invisibly from inside.** If you can reach
the system and the fix is yours, make it and verify it — the verification is the deliverable, not the
edit. Before reporting done, name what you checked and what it showed. Run an adversarial self-pass at
the end of long tasks. Bound a claim ("of what I saw…") or go cover the rest. Bias alert severity down.

Methods: the `shell-footguns` skill (probes that can fail) and `verification-gate` (whether a gate can
fail; its `references/instrument-failures.md` Part 1 holds the case files and further rules).
Relates to [[assert-scripted-edits]], [[no-fabricated-certainty]].

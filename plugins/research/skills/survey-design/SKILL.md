---
name: survey-design
description: "Design, word, send and report a survey or feedback form without baking in bias — who to ask (coverage, people who already left), who sends it and how anonymous it really is, question wording/scales/order, pretesting, invite and reminder sequence, and honest small-n reporting (distributions not means, n of N, small-cell suppression, coding free text). Use before drafting ANY survey, poll, feedback form, user-satisfaction check, exit survey or 'who likes or dislikes X' request, when critiquing someone's survey questions, or when reading/reporting survey results — especially when the person asking owns the thing being asked about."
---

# Survey design

A survey is a measuring instrument, and every step of it — the list you send it to, who signs the
invite, each word of each question, their order, what you report — moves the answers. The person
asking usually has a stake in the outcome, which is the bias that matters most and is the easiest to
miss. This skill is the method; the evidence, with citations and what was and wasn't verified, is in
`references/` (table at the bottom).

**Evidence strength, stated once:** the question-wording rules rest on Krosnick & Presser (read in
full) and Pew, and are solid. Sponsor effects, anonymity-vs-candour and invite framing are thinner —
plausible, cheap to mitigate, not quantified. Don't present the thin ones as measured effects.

## 0. Before any question: the decision

Write down, dated, before drafting: (a) the decision this survey informs, (b) the headline measures and
how each will be summarised, (c) what result would change the decision, (d) the only breakdowns you will
report. Cut every question that feeds none of these. This is also the guard against motivated reading
later — with a few dozen respondents there are enough cuts to find any story (`analysis-evidence.md` A4).

**A request phrased as camps (a "who likes or dislikes X" request) is an analysis outcome,
not a design.** Measure experience neutrally from everyone; the camps fall out of the results. Recruiting
by camp, or naming the camps in the invite, selects and primes respondents.

## 1. Who gets asked — the Total Survey Error checklist

Write one line per error type saying what you did about it; "nothing" goes in the report as a limit.

- **Coverage.** Define the population by the question, then build the list from records of everyone who
  *ever* had the thing (account or membership records, cancellation and opt-out
  requests), not from today's users — current users are the survivors. Read *why* each leaver left: an
  administrative change (moved away, membership lapsed) is not a verdict on the thing, and asking them "why did you leave" is
  noise. Leavers with a product-related reason or no recorded reason get a separate, 2–3 question personal ask.
- **Sampling.** Under a few hundred people, ask everyone (census). There is then no sampling error to
  quote.
- **Nonresponse.** Response *rate* is a weak proxy for bias (Groves & Peytcheva 2008); what matters is
  whether non-responders differ. With a named list, compare responders to the list on what you already
  know (team, tenure, usage history) and chase non-responders personally — via someone they
  don't answer to.
- **Measurement.** Everything in §2–§3.

## 2. Who sends it, and what "anonymous" means

- **The person who built or runs the thing designs the survey but should not send it or hold raw
  answers.** A neutral sender holds the data; the sponsor (whoever commissioned it) sees aggregates only, and
  is told so up front — that is the precondition for candour. If no neutral party exists, the builder
  sends it and says plainly who sees what.
- **Never write "anonymous" unless the tool records no identity.** A form that requires sign-in but doesn't store
  names is "your name isn't stored", not anonymous; say exactly that. In a group of a few dozen, any demographic
  (team, role, tenure) can re-identify a respondent — ask none, or only coarse ones whose every cell will
  hold 5+.
- **Keep identity unlinkable from answers.** A "can we contact you?" field on the same form ties the
  name to every earlier answer and raises courtesy bias on all of them. Put the contact ask last, opt-in,
  ideally as a separate form or channel.

## 3. The questions

**Wording**
- One judgment per question — split anything joined by "and/or".
- Don't presuppose the experience: gate first (*"Was there anything you tried to do that you could not
  get done? Yes / No / Not sure"*), then an open follow-up only for "Yes".
- No agree/disagree batteries; ask the dimension directly (*"How easy or difficult…"*). Acquiescence
  shifts agree/disagree results by roughly ten points.
- Neutral stems: *"how well or poorly"*, *"how helpful or unhelpful, if at all"*. Make the critical
  answer as easy to give as the flattering one.
- Use the respondents' words for things, not the maintainers' (the maintainers' nickname for a
  service, their jargon for a process). Replace vague quantifiers ("often") with a reference period and a count.

**Scales and options**
- 5–7 points, every point labelled in words, balanced, with a labelled midpoint. Not bare `1–5`.
- "Doesn't apply / never saw it" only where non-experience is a real state — and split states that
  differ ("never had the problem" ≠ "had it, got no help" ≠ "didn't notice").
- Closed option lists must be exhaustive and mutually exclusive, and built from what users say (an open
  pilot), not from your head; an "Other" box does not rescue a bad list. Shuffle unordered lists; never
  shuffle an ordinal scale.

**Order** — decide deliberately and write down why
- Specific items colour a general rating that follows them (part-whole, assimilation/contrast; Pew
  examples move 8–15 points). For an unprimed overall rating, ask it **before** the specific
  problem/feature items.
- Open questions go before closed items on the same topic, or they echo the closed items' concepts.
- Easy and on-topic first, sensitive and contact last; branch so nobody answers what doesn't apply.
- A comparison ("vs how you got tools before") needs the baseline asked first and branching — buying,
  borrowing from a neighbour and "none" are different questions.

**Open vs closed:** at this size coding free text by hand is cheap, so lean open — 2–3 gated open items.
Keep the whole thing to a few minutes.

**Pretest — the minimum:** take it yourself cold; 3–5 think-aloud interviews with people like the
audience ("what does this word mean to you? how did you pick that answer?"), drawn from outside the
real list when the list is small; fix; repeat if you changed much.

## 4. The invite and the contact sequence

- The invite is part of the instrument. State: who is asking, that everyone who uses *or used* it is
  wanted including people with no strong view, how long it takes (honest minutes), the close date, who
  sees raw answers and that results are reported as totals.
- Leave out: the complaint or anecdote that triggered it, your hypothesis, "like/dislike" camps, and
  "help us improve" framing that casts the sender as the one being helped.
- Sequence: short heads-up → invitation → reminder after ~4–5 days → final reminder → personal nudges.
  Most form tools can't target non-responders when identities aren't collected: remind everyone ("ignore if
  done"). Avoid busy or disrupted weeks (holidays, a recent change or breakdown), and check what else the audience was just asked.

## 5. Reading and reporting

- Every figure carries **n responded of N asked**, and per-item n where items were skipped.
- Lead each scaled item with its full distribution (counts at each point). A mean hides a split — "3.0"
  can be everyone neutral or half at each end. If one number is wanted, give the median or top-2-box
  beside the distribution.
- No margin of error on a census: sampling error is zero and the real uncertainty, nonresponse, isn't
  what an MoE measures. Don't narrate differences of 1–2 people; under ~30 per group, give counts
  ("7 of 26"), not percentages.
- Free text: read all of it, write a codebook (theme, definition, include/exclude), code everything,
  count ("mentioned by 12 of 60 who answered"), keep an "other/uncoded" bin, quote verbatim with at least
  one contrary quote per major theme. Say who coded and by what rule. Strip names and unique details —
  at this size writing style identifies people.
- Breakdowns only where every cell has 5+; watch differencing ("all" minus "all but team X").
- Report every question asked, unflattering ones included, with the instrument attached, the
  pre-registered criteria from §0 beside the result, and a limitations line (self-selected, who is
  missing, sender relationship).

## References

| need | file |
|---|---|
| wording, scales, order, pretest rules with citations; bad→better rewrites | `references/questions-evidence.md` |
| coverage, nonresponse, sponsor/anonymity, invite, workplace timing | `references/sampling-evidence.md` |
| small-n reporting, thematic coding, small-cell suppression | `references/analysis-evidence.md` |

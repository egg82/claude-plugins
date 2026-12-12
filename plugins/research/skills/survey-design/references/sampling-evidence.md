RESEARCH: WHO GETS ASKED AND HOW IT GOES OUT
Scope: coverage, sampling, nonresponse, sponsor/anonymity effects, invitation framing, workplace surveys.
Source status: search-result summaries and a few abstracts only. Primary PDFs (Krosnick anonymity paper,
Pew 2017 nonresponse report, NISS Olson review, Groves & Peytcheva full text) could not be read in full, and
the AAPOR page was not available when checked. Everything is tagged VERIFIED-ABSTRACT (abstract or
bibliographic record seen), SECONDARY (a summary of the source seen, not the source), or UNVERIFIED.
The honest summary: the nonresponse and TSE material is well established; the sponsor-effect and
anonymity-in-workplace evidence is thinner and more mixed than practitioner writing implies.

=== 0. ORGANIZING FRAME: TOTAL SURVEY ERROR (Groves) ===
Use it as a checklist before drafting: each error type has a different fix, and fixing one does not fix another.
  Coverage error      - people who should be in the population but are not on your list (e.g. ex-users).
  Sampling error      - you asked a subset, so the estimate varies by chance. Zero if you ask everyone (census).
  Nonresponse error   - the people who answered differ from those who did not, on what you are measuring.
  Measurement error   - the answers do not reflect the truth (wording, social desirability, sponsor effects).
Source: Groves et al., "Survey Methodology" (2nd ed., 2009), ch. 2 (inference and error) and ch. 3 (target
populations, frames, coverage). SECONDARY: AAPOR's TSE page was not available when checked; framework itself is standard.
Rule 0: Before sending, write one line per error type saying what you did about it. If a line says "nothing",
that is a known limitation to put in the report, not a reason to skip the line.

=== 1. COVERAGE: WHO IS ON THE LIST ===
R1. Define the target population by the question, not by who is convenient. "What do people think of the
    app" targets current users; "why does the app not hold people" targets leavers too.
    Why: a frame that omits the people with the most negative experience gives a biased estimate no matter how
    many respond. Source: Groves et al. ch. 3 (coverage error = target minus frame). SECONDARY.
R2. Surveying current users only is survivorship bias: the people who disliked it enough to leave are not in
    the frame. Build the frame from records of everyone who ever had the thing (account or membership records,
    support-request history, cancellation requests), not from who is on it today.
    Why: practitioner sources consistently flag that in-product or current-customer surveys never reach churners.
    Source: customer-research writing, e.g. https://www.koji.so/docs/survivorship-bias-customer-research
    (SECONDARY, vendor blog; the conceptual point is standard coverage error, the blog is not authoritative).
R3. Ask leavers with a short, separate, personal ask, not the main instrument. Former users are less
    invested and may skip a long form; send a 2-3 question version or offer a 10-minute conversation.
    Why: exit-survey response is typically low and over-represents easy answers ("too expensive", "role change").
    Source: same practitioner literature (https://qualaroo.com/blog/customer-exit-survey-questions/). SECONDARY;
    the "1-2% response" figure quoted there is a vendor number, UNVERIFIED, do not cite it.
R4. Record WHY each leaver left before asking. A departure through an administrative change (moved away, membership lapsed) is not a complaint about the
    product, and sending a "why did you leave" survey to someone who left that way is irritating and uninformative.
    Why: coverage fixes only help if the added people can speak to the question. (Reasoning, no citation.)
R5. Say in the report who the frame excluded and what that does to the direction of bias. State it as a bound:
    "current users only; likely over-represents satisfied users" - not as a finding.
    Why: AAPOR Transparency Initiative / Code expects disclosure of frame and response; unverified wording here
    (https://aapor.org/standards-and-ethics/ SECONDARY).

=== 2. NONRESPONSE ===
R6. Do not treat response rate as the quality number. A high rate does not prove low bias and a low rate does not
    prove high bias; bias depends on how much responders and nonresponders differ on the variable you measure.
    Why: Groves & Peytcheva meta-analysis of 59 studies found little correlation between nonresponse rate and
    nonresponse bias; bias varied more across survey items within a study than across studies.
    Source: Groves & Peytcheva (2008), Public Opinion Quarterly 72(2):167-189, doi:10.1093/poq/nfn011.
    VERIFIED-ABSTRACT (RTI record); "items vary more than studies" is from memory of the paper, UNVERIFIED here.
    Pew's 2017 methods report reaches the same conclusion (response rate unreliable as bias indicator) and
    notes participants skew toward the civically engaged. SECONDARY (PDF not read).
R7. Expect people with a stake in the topic to answer. Salience/leverage: a topic is positive leverage for people
    who care about it and negative for those who do not, so an invite that names the topic selects for the
    invested. When responders and nonresponders differ on the key variable, error results.
    Why: leverage-saliency theory. Source: Groves, Singer & Corning (2000), POQ 64(3):299-308. SECONDARY (abstract
    summary via census.gov FedCASIC slides: https://www.census.gov/fedcasic/fc2019/ppt/7ABoyleTopicSalience.pdf).
    The folk claim "voluntary surveys over-sample both extremes" is plausible and consistent with this theory
    but no direct primary source was found for the two-ended claim: treat the "both ends" shape as UNVERIFIED.
    What the theory supports: self-selection by interest, direction not guaranteed.
R8. Run a follow-up sequence; it is the cheapest bias lever you control. Pre-notice, invitation, one or two
    reminders; online reminders sooner than mail (days, not weeks, about 4-5 days per summaries).
    Why: Dillman's tailored design: more contacts raise response, prenotice often the strongest single contact.
    Source: Dillman, Smyth & Christian, "Internet, Phone, Mail, and Mixed-Mode Surveys" (4th ed.), the chapters on
    contact sequences and implementing the survey. SECONDARY (summaries of 4th edition; exact day counts UNVERIFIED).
R9. Know that reminders raise response but not necessarily representativeness. Late responders look like
    nonresponders on some items, so compare early vs late responders as a cheap nonresponse check.
    Why: "wave analysis" is a standard (weak) proxy for nonresponse bias. Source: Groves et al. ch. 6 (nonresponse).
    SECONDARY. Weak because late responders only stand in for nonresponders if the same mechanism operates.
R10. Chase named nonresponders individually in a small frame. With a known list of a few dozen, a personal nudge from a
    peer or a 2-minute chat counts as a follow-up and moves you toward census coverage.
    Why: the frame is known, so unit nonresponse is observable and can be worked. (Reasoning; consistent with
    Dillman's tailoring idea.) The nudge must come from someone the respondent does not fear (see R15-R18).
R11. Report who did not answer with whatever you already know about them (team, tenure, past support requests)
    rather than guessing. Compare responders to the frame on those known attributes.
    Why: the only nonresponse check available for a closed list. Source: Groves et al. ch. 6. SECONDARY.

=== 3. SPONSOR / SURVEYOR EFFECTS ===
R12. The person who built or runs the thing should not be the visible sender or the person who sees named
    answers. Have a neutral party send it and hold raw responses, or at least state clearly who sees what.
    Why: respondents want to be agreeable to the investigator ("good subject" effect) and fear evaluation
    (evaluation apprehension). Source: Orne (1962), "On the social psychology of the psychological experiment",
    American Psychologist 17:776-783. VERIFIED-ABSTRACT (https://pages.ucsd.edu/~cmckenzie/Orne1962AmPsychologist.pdf;
    seen via search). Orne is about experiments; applying it to a builder-run feedback survey is inference.
R13. Calibrate the strength of this claim. Direct experiments on survey sponsor effects are mixed: older work
    found sponsor effects (partisan and government sponsors), recent online experiments found little or none
    (Leeper & Thorson, J. Experimental Political Science 2020; Mohamed & Adali 2022). None tested "the developer
    asks about their own product", which is the strongest-demand case. So: the risk is plausible and cheap to
    mitigate, but cannot be quantified from the literature.
    Source: https://www.cambridge.org/core/journals/journal-of-experimental-political-science/article/abs/should-we-worry-about-sponsorshipinduced-bias-in-online-political-science-surveys/FA38C974C426137F1DD5700E87A28E38
    SECONDARY (abstract-level). Tourangeau, Presser & Sun (2014, POQ 78(2)) and Presser, Blair & Triplett (1992)
    exist on sponsor effects; findings UNVERIFIED.
R14. Ask the neutral-framed question about the thing, not about the person. "How well does X work for what you need" not
    "do you like what I built". Questions about the sender's work are where softening shows up.
    Why: demand characteristics operate through cues about what the asker hopes to hear (Orne). Wording itself
    is covered in questions-evidence.md; only the sponsor part is here.

=== 4. ANONYMITY VS CONFIDENTIALITY ===
R15. Distinguish the two and promise only what you deliver. Anonymous = nobody can link answers to a person.
    Confidential = someone can, and promises not to disclose. Most workplace surveys are confidential, not
    anonymous, because demographic fields re-identify. Never write "anonymous" if there are identifying fields,
    a login, or a small cell.
    Why: employees decide how candid to be from who they believe can see answers; a broken anonymity promise
    damages trust. Source: SHRM, https://www.shrm.org/resourcesandtools/hr-topics/employee-relations/pages/how-anonymous-is-that-employee-satisfaction-survey.aspx
    (SECONDARY, trade press; the confidential/anonymous distinction is standard).
R16. Lower perceived anonymity increases defensive answering. In a work-stress survey, defensive biasing
    (downplaying problems for fear of supervisor consequences) was predicted by perceived anonymity.
    Why/Source: Greulich, Koenig & Mohr, Int. J. Workplace Health Management (preprint seen at
    https://www.uni-saarland.de/fileadmin/upload/lehrstuhl/koenig/PDFs-Publikationen/IJWHM_preprint_inpress.pdf).
    SECONDARY (search summary of a preprint; check published version before quoting).
R17. Anonymity has a cost: it can reduce social desirability while also reducing accuracy and accountability,
    and prevents follow-up. Krosnick et al. (2012) title: "Anonymity: A Reduction in Social Desirability at the
    Expense of Accuracy" (J. Experimental Social Psychology). VERIFIED title only; findings not read.
    The same search summary says reviews of anonymity vs confidentiality studies are methodologically weak and do
    not support clear conclusions: so no strong claim either way. Joinson (1999, Eur. J. Social Psych 29)
    found web questionnaires reduce socially desirable responding; PubMed record seen, findings UNVERIFIED.
    A meta-analysis comparing anonymous and identified workplace responses: searched for, none found.
    Treat "anonymity increases honesty" as plausible and common-sense, not as a measured effect size.
R18. Design a split: anonymous (or tokenless) answers for the evaluative items, plus an optional, separate
    "contact me" channel (separate form or email) for people willing to be named. Keep the two unlinkable.
    Why: gets candor from the wary and follow-up from the willing without forcing a choice. (Design inference,
    consistent with R15-R17; no direct citation.)
R19. In a population of a few dozen, small cells defeat anonymity. Do not ask team, role or tenure that
    narrows to under about 5-6 people; report no cut below a minimum cell size. Some practitioner guidance uses a
    five-or-six-response minimum for reporting (SECONDARY, SHRM); the exact threshold is convention, not
    derived. Consider that even the free-text style can identify someone to a manager who knows them.
R20. Say plainly who sees the raw data and what will not be done with it (no individual attribution, no
    forwarding to managers, no HR). One sentence in the invite. Do not promise more than your tool can enforce:
    know whether the survey platform logs email/IP and whether the admin can see them.

=== 5. CENSUS VS SAMPLE (SMALL N) ===
R21. With a few dozen people, ask everyone. Sampling saves effort only when the population is large; here the cost
    of asking all is trivial and sampling adds error you can avoid.
    Why: the finite population correction sqrt((N-n)/(N-1)) goes to zero as n approaches N; the correction
    matters once the sample is more than about 5% of the population, and a census has no sampling error.
    Source: https://en.wikipedia.org/wiki/Sampling_fraction and Penn State STAT 415, section 6.3 (small finite
    populations) https://online.stat.psu.edu/stat415/book/export/html/863 . SECONDARY. Standard result.
R22. A census does not remove nonresponse, measurement or coverage error: with a few dozen people, each non-response is
    several percentage points and the responders' composition drives everything. Report counts (n of N asked), not
    percentages with decimals.
    Why: a census is exact only if everyone answers truthfully. (Reasoning.)
R23. Do not add a random-sample comparison group; the real risk in a small closed population is the handful of
    people who did not answer, so spend effort there (R10, R11).

=== 6. INVITATION WORDING ===
R24. The invite is part of the measurement: it tells people what the survey is about, who wants it, and what
    answers are wanted, and it selects who responds (leverage-saliency, R7). Keep it neutral on topic valence.
    Source: Groves, Singer & Corning (2000); Dillman et al. on cover letters. SECONDARY.
R25. Do not state your hypothesis, the complaint that triggered it, or the controversy ("we heard some people
    dislike X"). Naming a camp invites that camp and primes everyone else to defend or dismiss it. Say instead:
    "we want to hear from everyone who uses or used it, including if it does not work for you".
    Why: a stated hypothesis is a demand characteristic (Orne) and a salient controversy raises response from
    the aggrieved and the committed (R7). Inference from cited theory; no experiment isolating
    hypothesis-in-invite effects: UNVERIFIED as an effect size.
R26. Explicitly invite the lukewarm and the non-users: "even if you have no strong view". Quiet middle respondents
    are the ones a "who likes or dislikes X" request will lose.
    Why: salience-driven nonresponse selects for strong opinions; the invite is the one lever to counter it.
    (Inference from R7.)
R27. Tell people what will happen with answers, who reads them, how long it takes (honest minutes), and the
    closing date. Dillman's social-exchange framing: reduce perceived cost, raise trust and benefit.
    Source: Dillman, Smyth & Christian, ch. on trust and cover letters; see also
    https://news.nnlm.gov/nec/2017/10/20/social-exchange-theory-and-questionnaires-part-2-communication-and-distribution
    SECONDARY.
R28. Do not frame it as a vote or a ranking ("like vs dislike"). Sorting people into camps is the requester's wording,
    not the survey's; the instrument should measure experience, and the analysis can find the camps afterwards.
    Why: labelled-camp framing pressures people into the label. (Reasoning.)

=== 7. WORKPLACE / INTERNAL SPECIFICS ===
R29. Survey fatigue is real but its effect is modest and mixed in the evidence. Porter, Whitcomb & Weitzer
    (2004) found multiple surveys to the same students in a year suppressed later response; their own literature
    review found conflicting results. So: check what else this population was recently asked (HR check-ins,
    engagement surveys, satisfaction forms) and do not stack on top.
    Source: Porter, Whitcomb & Weitzer (2004), New Directions for Institutional Research 121:63-73.
    VERIFIED-ABSTRACT; students, not employees: transfer is inference.
R30. Manager visibility is the main candour threat in internal surveys. If a manager commissioned it, that
    manager is the implicit reader; say who actually gets raw data and give the sponsor only aggregates.
    Why: perceived reader identity drives defensive biasing (R16). SECONDARY.
R31. Time it away from launches, disruptions or busy seasons, and keep it short enough to
    finish in a few minutes. Send mid-week, give about two weeks, with the reminder schedule in R8.
    Why: salient recent events colour answers; timing matters for response (Dillman). Specific days UNVERIFIED.
R32. A single anecdote is one data point, not a population signal. Do not size the survey to
    "prove" it. Ask neutral questions and let the data show whether it is common.
    Why: confirmation: designing to find the anecdote finds it. (Reasoning; ties to R25, R28.)

=== OPEN ITEMS ===
Open items not settled from the literature (UNVERIFIED or not found):
- A quantified sponsor effect for builder-run surveys: none found.
- A meta-analysis of anonymous vs identified workplace responses: none found; evidence is trade press plus
  one preprint on defensive biasing.
- The "both extremes respond" claim as stated: plausible, no primary source seen.
- Exact Dillman reminder timings and contact-count effects from the 4th edition: secondary summaries only.

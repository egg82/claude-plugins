RESEARCH: ANALYSIS/REPORTING FOR SMALL SURVEYS

A1. Reporting Likert data
- RULE: Lead with the full distribution (count and % at each scale point, with n), not a mean.
  Why: Sullivan & Artino: "to describe the data, means are often of limited value unless the data follow a classic normal
  distribution" and "a frequency distribution of responses will likely be more helpful."
  Cite: https://pmc.ncbi.nlm.nih.gov/articles/PMC3886444
- RULE: If a one-number summary is wanted, give the median and/or "% agree + strongly agree" (top-2-box) alongside the
  distribution; never a mean alone. Why: the distance between "agree" and "strongly agree" is not known to equal the distance
  between "neutral" and "agree" (ordinal). Same source says some experts hold the median should be the central-tendency
  measure; the authors themselves do not adopt a hard rule, and note the parametric-robustness (Norman) counter-argument.
  So the honest stance is "means are not forbidden, but add nothing with a few dozen respondents and can hide a split".
- RULE: Show bimodality. Why: a mean of 3.0 can be "everyone neutral" or "half strongly agree, half strongly disagree";
  a Liddell & Kruschke paper reports ordinal-as-metric analyses can even invert the ordering of groups.
  Cite: https://scholarworks.iu.edu/dspace/items/9bcd0f5e-7837-4f9c-ac07-a114e595e146 (source status: search snippet only, paper not
  read; claim as summarised there: UNVERIFIED in detail)
- RULE: Decide how you will describe the data BEFORE looking, and state it in the method line. Why: Sullivan & Artino:
  "Authors should decide how to describe and analyze their data early, and explain their choice in the Methods" (paraphrase
  of a summary, not verbatim).
- RULE: Do not average several Likert items into a scale score and report it unless the items were designed as a scale
  (checked with Cronbach alpha / factor analysis per same source). With <100 respondents, report items individually.

A2. Small n, response rate, uncertainty
- RULE: Always state "n responded of N asked (x%)" next to every figure, and per-item n when items were skipped.
  Why: AAPOR disclosure standards require sample sizes, the unweighted base for each estimate, and dispositions so response
  rate can be computed (using AAPOR Standard Definitions if a rate is reported).
  Cite: https://www.aapor.org/standards-and-ethics/disclosure-standards (via search snippets; page itself not read;
  disclosure-elements details UNVERIFIED beyond those points).
- RULE: For a census of a few dozen do NOT print a margin of error or confidence interval as if it were a random sample's. Why: if
  you asked everybody, sampling error is moot; what remains is nonresponse error, which MoE does not measure. The finite
  population correction sqrt(1 - n/N) shrinks the standard error as the sampling fraction rises (apply it once n/N >~5%),
  reaching zero at a full census - so a naive MoE overstates uncertainty for sampling and understates the real problem.
  Cite: https://irene.vrbik.ok.ubc.ca/quarto/stat205/lectures/05-finite-correction.html and
  https://uregina.ca/~morrisev/Sociology/Sampling%20from%20small%20populations.htm (search snippets; "census when population
  under ~300" is a rule of thumb from the latter, UNVERIFIED).
- RULE: Say what the results describe: "the N people who responded", with response rate; flag that non-respondents may differ.
  If the response rate is low or uneven, say that and stop; do not weight or extrapolate at this size.
- RULE: Don't narrate differences of 1-2 people. Rule of thumb for the skill (judgment, no cite): a difference smaller than
  ~3 respondents or ~10 percentage points between groups at this size is not reportable as a finding; report counts and let the
  reader see it. Why: at n=10 per group one person is 10 points. UNVERIFIED as a numeric threshold; it is a heuristic.
- RULE: Prefer showing counts ("11 of 27") over percentages for groups under ~30. Why: percentages imply a precision the
  denominators don't have.

A3. Open-ended responses
- RULE: Use a simple, written thematic coding procedure: read everything, build a codebook (theme name, one-line definition,
  include/exclude example), code each response against it, count responses per theme (a response can carry several themes),
  then write up. Why: Braun & Clarke's six phases: familiarise, generate initial codes, search for themes, review themes,
  define/name themes, write up; coding is systematic across the WHOLE dataset, not on the memorable bits.
  Cite: Braun & Clarke 2006, Qualitative Research in Psychology 3(2):77-101, doi 10.1191/1478088706qp063oa (phases per search
  results/secondary sources; the paper's PDF was not available when checked, so pitfalls wording is UNVERIFIED).
  2022 revision (reflexive TA) renames the phases and says the process is recursive (BPS bulletin; via snippet).
- RULE: Two coders if possible (code a 20% subset independently, discuss disagreements, update codebook); if only one coder,
  state the rule ("one analyst; codebook written before final pass; ambiguous items assigned by X") and say it. Why: makes
  the limitation visible; a single motivated coder is the weak point. (Inter-coder practice is general convention, not
  sourced here: UNVERIFIED citation.)
- RULE: Counting themes is OK for a small survey and helps readers, but present as "mentioned by 12 of 60 who answered this
  question", and note that Braun & Clarke-style reflexive TA does not equate frequency with importance (UNVERIFIED
  quotation; common framing in their later work).
- RULE: Quote verbatim, lightly trimmed with [..] marked, no corrected spelling that changes meaning; choose quotes
  representative of the theme's range, include at least one dissenting/contrary quote per major theme, and say how many
  quotes were selected from how many responses. Remove identifying details (names, places, unique phrasing) - with a few dozen
  people writing style identifies authors. Why: cherry-picking and re-identification are the two failure modes.
  (Practice rule; no single cite.)
- RULE: Report the number of blank/"N/A" responses, and the share of all comments each theme covers; do not drop negative or
  off-topic comments silently - report an "other/uncoded" bin.

A4. Pre-specify to avoid motivated reading
- RULE: Before opening the data, write down (a) the decision(s) the survey informs, (b) the headline measures and how each
  will be summarised (e.g. "% agree+strongly agree; full distribution"), (c) what result would change the decision, and
  (d) planned breakdowns (only those with enough respondents, see A5). Date it and keep it with the survey. Why: an analyst
  with a stake picks the favourable cut after seeing the data; with a few dozen respondents there are enough cuts to find any story.
  Source basis: general pre-registration practice and Sullivan & Artino's "decide early" point (above). No survey-specific
  pre-registration standard was read: UNVERIFIED citation. Label any later-added analysis "exploratory".
- RULE: Report every question asked, including those that came out unflattering, in order; link/append the instrument.
  Why: AAPOR disclosure standards ask for the exact wording of questions and the instrument (UNVERIFIED, page not read; widely
  documented AAPOR element).

A5. Small-cell anonymity
- RULE: Do not publish a breakdown (by team/role/tenure etc.) in which any group has fewer than 5 respondents; merge
  categories or drop the breakdown. Why: small cells let readers identify individuals. UK Analysis Function says single-
  respondent cells are unsafe and counts of 2-3+ are the statistical-agency floor; the US federal FCSM paper treats groups
  under 5 as a disclosure concern; business-survey law uses below 5. Agencies vary; 5 is a common conservative floor, not a
  universal standard.
  Cites: https://analysisfunction.civilservice.gov.uk/policy-store/statistical-disclosure-control-for-tables-produced-from-surveys/
  (page read: cells of 1 unsafe; 2+ safe without response knowledge, 3+ where response knowledge possible; "fewer than five
  respondents unsafe in many circumstances" for business surveys; suppress primary then secondary; combine categories first;
  consider not supplying a table if >60% suppressed). FCSM Khare paper (search snippet only):
  https://apps.bea.gov/icsp/fcsm/assets/docs/2003FCSM_Khare.pdf
- RULE: Check for differencing: if you publish "all staff" and "all except team X", team X's answers are recoverable.
  Use fixed breakdowns; suppressing one cell is not enough, hide a second so it can't be back-calculated.
  Why: Analysis Function: suppression "does not generally provide protection from disclosure by differencing".
- RULE: In a group of ~20-100 where everyone knows who is in each team, the threshold needs to be higher than agencies'
  and also applies to the demographics combined (team x role x tenure). Use the fewest demographic questions possible;
  every extra demographic question multiplies uniqueness. Why: the "response knowledge" case in the same guidance.
  Form tools carry the same caveat: with few recipients, responses can be matched to individuals.
- RULE: Free-text comments are identifying too: strip names and unique detail, or report them only as themes, before
  circulating raw comments or the spreadsheet export. A form tool's export typically has timestamps (and names or emails if collected);
  delete those columns in a working copy before sharing.
  (The export column list is UNVERIFIED for any given tool: check it.)

A6. Reporting checklist (derived)
- One-line method: who was asked, how, when open, N asked, n responded, how anonymity worked, who analysed.
- Distribution per item with n; open-ended themes with counts; breakdowns only where all groups >=5 (or higher).
- Limitations sentence: respondents are self-selected; non-respondents unknown; no tests of significance at this size.
- Decision and prior criteria (A4) next to the result.
- Pew methods (not read; UNVERIFIED): Pew's methodology pages are a house-style model for "N, field dates, wording, response
  rate" boxes; not relied on above.

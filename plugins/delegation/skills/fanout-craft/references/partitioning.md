# Partitioning the work

Detail behind `SKILL.md` §3. Load when dealing a tree, a list of sources or a hunt out to
several agents.

## 3. Prefer breadth at the top to depth underneath

**Partition the work first, then hand out the partitions.** Reading a whole tree solo defeats the
point: coverage should be a property of how the work was dealt out, not of what caught one agent's
eye.

**Readers fan out wide; keep concurrent writers few.** Each writing agent needs a human diff review, and
their implicit decisions conflict. Holding readers to the writers' limit serializes the safe half.

**Enumerate the slice, and count afterwards.** An agent given twelve named files reads twelve; one given "the repo" reports on the exciting tenth. A named slice that came back empty is a finding; an unnamed one is indistinguishable from wandering. Afterwards count items covered against the source population: per-item success and consistent yield both look healthy while a fifth of the work is missing.

**A partition cuts the caller from the callee.** Each child reports honestly about half a defect, and "not in my files" gets heard as "not in the app". The seam is the parent's job and it is a pass, not a hope: when a slice reports a defect in something with callers, grep the whole tree for them yourself. Briefing children to look outside their slice spends the coverage the partition bought.

**Search-shaped work (bug hunts, audits) is the exception: duplicate, don't partition.** Run N identical briefs (only the findings path differs) so run-to-run variance does the work; the measured gain is in `bug-hunt`. Children write branches and findings, not MRs or issues; the parent dedupes the union by claim and files once, or the overlap reaches the reviewer as duplicate MRs. Asked for "two hunts", splitting the tree in half buys coverage but throws away the second draw. An open-ended hunt is opus work by §1 (`[opus: ...]`), not sonnet: when the MRs go to a reviewer who cannot catch a wrong fix, the weaker model's precision is the cost that matters.

**The discriminator is independence, not count.** One agent per *distinct source* — a site, a host, an
index — is real parallelism: the I/O overlaps and each agent meets a different rate limiter.
Re-delegating the same question one level down is not; it adds hops and contends for the resource the
parent was already waiting on. Ten agents across ten hosts ran fine in the same session where nineteen
queued behind one rate limiter — serialization wearing a fan-out costume, and indistinguishable from
real parallelism on the roster.

**When a child discovers breadth nobody could have predicted, it returns the work-list upward rather
than spawning.** "Research the competitor landscape" turns up twelve brands that deserve an agent each
— but the parent spawning them is blind to how many siblings already exist and how much of the window
is gone. The root can see both. A returned list of twelve names costs a few hundred tokens; the subtree
it replaces cost 189 million on the run this was learned from.

This is the scout-then-fan-out shape: discover the work-list cheaply, then fan out over it deliberately.

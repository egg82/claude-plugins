# Session economy: what to change in this repo

Load when a repo's sessions fill their context fast, start slowly, or hand off often, and when setting up how a repo's
sessions work. There is no default workflow here: a repo may have one session, a chain that hands off, roles that talk
to each other, or a person who opens a new session for each question. Find out which, in this order, and stop at the
first that settles it:

1. **What the operator has said.** The repo's `CLAUDE.md` and docs, their own instructions and memories. A way of working
   they asked for is a constraint, not a cost to remove: if it is expensive, show them the number and let them choose.
2. **How the work has gone so far.** `git log` (one branch or many, PRs or straight to main), the last few handoffs,
   the queue, and the measurement below. Describe what you see before you judge it.
3. **Ask**, when those two disagree or say nothing: one question, with what you found and what you would do.

```
python3 <this skill's folder>/session-costs.py <repo>     # this repo's own transcripts, its worktrees included
```

**Write the answer in the repo, a few lines in its `CLAUDE.md`:** how sessions run here, when they hand off and to whom,
what the next one reads first, and which row below was taken or turned down, and why. Later sessions follow that and
don't work it out again. Change it when the operator changes how they work.

**Sessions in different repos that work as a pair are one workflow.** Run the script on each repo, settle it together,
and write the same lines in both: which repo owns what, where the shared status lives (one file, in one of them), and
what is worth a message. When one of them hands off, its successor tells the other.

Then take only the rows the numbers support:

| it shows | take |
|---|---|
| a big gap between the first call and the first edit, and opening reads repeated from earlier sessions | A start-up command |
| most context re-read by turns another session, a subagent or a background task started | Fewer wake-ups |
| the same long command lines typed out again and again | Scripts worth keeping |
| most sessions ending very large | When to start fresh |
| small sessions, mostly woken by the operator | nothing: leave the repo alone |

Propose a change to the operator with its numbers before changing how their sessions work. Run the script again after
about ten sessions, and take the change out if its number didn't move. With fewer than five sessions to measure, go by
steps 1 and 3.

## A start-up command

One script in the repo that prints, in under about 3,000 characters, what every session gathers by hand before it can
start. Name it in the repo's `CLAUDE.md` and in each handoff.

- **Build it from the "files most sessions open first" row, and the first commands of two or three recent sessions.** Typical parts: branch and
  worktrees, open PRs with CI state, the next queue items, running jobs, and headings with line numbers for the long
  docs, so a session reads one section instead of the file.
- **It reports live state and points; it never copies a doc's text.** Print `unknown` when a part can't be reached.
- Two or three long docs on that row mean something else: split the doc, or move what every session needs to its top.
- Not worth it when sessions open on different things each time.

## Fewer wake-ups

Each message, report or finished job that wakes a session re-reads its whole context, so a one-line "merged" costs as
much as a question.

- **Send a message only if the receiver must act on it now:** a blocker, a decision, work handed over. Everything else
  goes in a shared status file the other session reads when it next needs it.
- **Collect before sending.** One message with five items, at a natural stop.
- **Say in a subagent's brief what it does on its own**, so it reports once, at the end.
- **One waiter for several jobs**, which returns when all are done or one fails, instead of one per job.
- Don't delay a blocker or a question for the operator to save a wake-up.

## Scripts worth keeping

A check typed out in three sessions belongs in the repo's tools folder, with a line in its `CLAUDE.md`. First look for
one that already does it. A one-off stays a throwaway.

## When to start fresh

- **End a session at the end of a task, not at a size.** The next task rarely needs this one's history.
- **A large session idle for over an hour pays for its whole context again when it wakes**, because the cache has
  expired. Hand off before a long wait if the next step needs little of what it holds.
- A session that only waits on others should be small: start it fresh for that.
- Splitting into more sessions has a cost too, the start-up gap above. Fix that first if it is large.

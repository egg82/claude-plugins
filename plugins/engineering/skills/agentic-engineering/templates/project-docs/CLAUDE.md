<!-- Template. A short router plus the few rules that must fire every session. Detail lives in docs/. Delete these comments,
but for the one under "The same in every repo". For repos that agents build, not for one whose code its owner writes. -->
# Pantry Ledger

<!-- What it is, in one line, and where it runs. Then what to read, the queue, and how a change lands. -->
A household recipe tracker with a web API, at `recipes.example.org`.
Read `README.md`, then `docs/decisions.md`, before designing anything. How code is built and shipped:
`docs/engineering.md`. The inventory of systems: `docs/systems.md`.
The queue is the forge's issues on the board named Work, top first (`docs/open-work.md` only in a repo with no forge); a
change that finishes one says `Closes #n`.
**Load the `agentic-engineering` skill before changing code here**, and name it in every writer's brief.
Every change goes through a merge request and merges once CI is green; a push to `main` deploys.

## The same in every repo

<!-- From agentic-engineering's templates/project-docs/CLAUDE.md. Change a line here only where this repo really differs;
a change that holds everywhere goes there first. -->
- **A new kind of thing starts with a fit pass, not a design** (a system, new data, a new schedule): what is it an instance
  of, what in `docs/systems.md` already does that, and which known pattern solves it? Extend or combine; build new only when
  nothing fits, and say why. Its issue has a "Fits into:" line. Tweaks need none.
- **Never raise a held count or loosen a check to get a change through**: fix the cause, or report it.
- **A refactor, port or move lands first and changes nothing**; a change in behaviour is its own commit after it.
- **Run the tests your change touches plus the structural gates**; CI runs the rest. A skipped test is not a pass.
- **A test is kept only where the break would be silent or can't be undone.** Any other test you write is throwaway: see it
  fail without the change, then delete it. A fixed bug's case joins the rule's one test, or there is none. A rule's tests go
  when the rule does. Ask of a slow test whether to keep it; never split it to fit. A removal says why (`docs/engineering.md`).
- **Behaviour keys on fields, never on words in text.**
- **Logs carry ids and counts, never people's content.** People's names are never committed.
- **A secret comes from the environment or the secret store**, never from a file in git or a command line; print that it is
  set, never its value.
- **Small files, each doing one thing**; the limits are in `docs/engineering.md`.

## Only here

<!-- Rules that must hold even if nothing else was read. One sentence each, plus a pointer to the decision that owns the
detail. A rule that only matters in one part of the repo goes in that part's doc. -->
- **Cooking-time estimates are never shown as exact** (`docs/decisions.md`, "Estimates are ranges").

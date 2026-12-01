# Briefing a WRITER child — resources, commits, gates

Load before briefing any child that edits code, runs a test suite, or owns a worktree, database or
container. `SKILL.md` §2 lists the one-line rules; this is the detail and the incident behind each.
Long suites also need the timeout line in `brief-hazards.md`.

## Its own resources

**Put a writer's worktree on persistent disk, not the scratchpad.** The session scratchpad lives under
`/tmp`, which a reboot empties. *(incident)* A laptop died mid-run and took two writers'
worktrees, an audit file and the render helpers with it. The transcripts survived
(`~/.claude/projects/...`), the edits did not. A worktree under `$HOME` survives the crash on its own;
commit cadence (below) is the separate rule, and neither substitutes for the other (those two briefs had
also left out the commit line).

**One test database per writer, on its own port, named in the brief — or serialise them.** It is worse
than a shared scratch directory because the collision is diagnosed as something else: two children whose
pytest runs `TRUNCATE` each other's fixtures both report "pre-existing flakiness"
(`brief-incidents.md`). When a child reports flakiness, check what else you dispatched against that
resource before accepting the diagnosis; a child cannot see its siblings.

**Name the target tests in the brief; the writer runs those plus the structural gates, never the whole suite.**
CI runs the rest. Subagents ran the full suite far more often than main sessions though the repo said otherwise, so
shell-safety's `bash-footgun-gate.sh`, where installed, blocks a subagent pytest naming no path, `::`, `-k`, `-m` or `--lf`. A brief that needs one
deliberate full run says so, and that command carries `FULL_SUITE=1`.

**Pass worker counts explicitly when agents share a host** (`pytest -n 2`, `--cpus=2`). Each defaults to
every core, so N suites multiply into overload, and the slowness reads as a regression. Check the runner
has the plugin first: without pytest-xdist `-n` is an argument error.

## Resume and cleanup

**A resumed agent still holds the resources its brief named** (a database port, a worktree, a
container). Reassign one while the agent is paused and resuming it creates a collision that both agents
report as green. Keep an assignment table (agent → port, worktree, container) and check it on dispatch
and on resume.

**Clean up a child's resources only when it is finished AND you won't resume it.** A resumed child reuses
the database, container and worktree it had, and "its report arrived" is not "it is done" once you have
sent it a follow-up. *(incident)* Tidying containers after one merge, I removed a sibling's
test database minutes after resuming that sibling for a fix. Before removing anything, list which
children are live and what each one owns.

## Commit cadence

**Tell a writer child when to commit: each verified step, not each edit and not only at the end.** A
child that commits only when everything is done holds hours of work in an uncommitted tree.
*(incident)* One writer sat 4.5 h with eight files modified and nothing
committed, so a usage-limit kill or a stray reset would have left the parent reconstructing what was
finished. "Commit early and often" overshoots the other way: half-made commits that fail their own tests.
The line for every writer brief on its own branch: *"commit each coherent step once its tests pass; don't
hold more than about an hour of finished work uncommitted."*

**"The gate passes" is a claim about the files the gate could see.** `pre-commit run --all-files` checks tracked
files only, so a child that runs it before `git add` never lints the file it just created. *(incident)* Three
writers in one fan-out reported pre-commit clean while each new test file was not executable or carried a lint
warning; all three surfaced only when the parent ran the gate after merging. Brief line: "`git add` new files
before running the gate." And run the gate yourself on the branch before opening the MR.

**A skill step that needs subagents is the parent's, not the leaf writer's.** A leaf cannot spawn, so a step like
`repo-readme`'s adversarial cold read (2-3 context-free readers) gets skipped, and the child says so in one line of
its report. *(incident)* A README PR was queued for merge with that line unread, and the owner caught it ("did it not
go through the review steps?"). Before briefing a writer with a skill, find the steps that fan out. Run them
yourself once the writer's draft lands, and treat a report line that says a step was skipped as a blocker.

## Gated numbers

**Forbid loosening the gate, by name.** The rule is owned by `agentic-engineering` ("never raise a held
count"); the brief's job is to carry it. A child whose change trips a threshold (a held count, a
tolerance, a snapshot) raises it to get green and reports that in passing. Write *"never raise a held
count or loosen a check to pass; find what your change did and fix that, or report the exact test"* into
any brief whose work can move a gated number, and read reports for "raised", "bumped", "updated the
expected". *(incident)* Two children in one day raised a held detector count; both times the cause was a
real defect (a false positive in the detector itself) that a behaviour or
detector fix removed.

**A budget you invent in the brief is paid for out of scope you didn't name.** "Keep the prompt length flat" is
not a held number, so nothing stops the child meeting it by cutting text it was never asked to touch. *(incident)* A
guidance edit told to stay length-flat deleted five unrelated clauses that carried behaviour, among
them the rule to report what changed and what it showed, and reported them as "redundant". Say what may change ("only
these two lines"), let the delta land, and read the full diff of anything the child calls redundant.

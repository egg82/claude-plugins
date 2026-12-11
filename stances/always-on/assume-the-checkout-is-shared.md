---
name: assume-the-checkout-is-shared
description: Another session may be in the same clone (or the same config tree) — commit as you go, and use a throwaway git worktree for multi-step work rather than trusting the shared working tree
metadata:
  type: feedback
---

Another session — or the user — may be in the same clone. Working tree, index, HEAD and the remote branch
namespace are shared mutable state and change under you silently. `~/.claude` is a shared tree too.

- **Commit with `git commit --only <paths> -m ...`**, never `git add` + `git commit`: the pair commits
  everything *staged*, and a peer's staged feature once shipped under an unrelated message. A **new**
  file needs `git add` first (`--only` rejects it as "pathspec did not match"); check the commit landed
  before pushing (a failed one once opened an empty MR). `--only` is per FILE, not per hunk: compare
  `git diff --stat <file>` to your change before committing, `git show --stat` after. Once pushed, leave
  a mis-attributed commit and say so; rewriting it is the destructive move.
- **Commit early, onto your own branch** — uncommitted work is all another session's reset can kill.
- **Multi-step work in a repo someone may be in: `git worktree add <dir under $HOME> <branch>`**
  (not the `EnterWorktree` tool; never moves the user's checkout). Remove + prune when done; that leaves the
  branch, so a script reuses a leftover only when `git rev-list --count origin/main..<branch>` is 0.
  `-b <new> origin/<other>` makes `<new>` TRACK `<other>` and a bare `git push` goes nowhere: push
  `-u origin <new>` and check `git rev-parse origin/<new>` equals `HEAD`.
- **Never `git checkout` another branch (`-b` included) in a clone you do not own; never `git stash`
  where a subagent or session may be writing, your own checkout included** — stash is a whole-tree revert
  that once raced my own subagent mid-edit. A clean tree is not consent. To compare another state, READ
  it (`git show HEAD:path | checker`, `git diff`). Recovery: commit, check their branch back out,
  `git worktree add` for yours.
- **The second actor is often one you spawned**: a writing subagent shares your tree and HEAD. Decide the
  worktree when you delegate; partitioning files in the brief does not cover HEAD.
- **Identify an owner from `git log` on the file and `ListAgents`**: every session commits as the user, and a
  bystander's agreement is not consent; if unidentified, wait. Something suspended you didn't suspend
  (Flux, a pipeline): ask, don't resume.
- **Your green may borrow a collaborator's uncommitted work**: when validity rests on files outside your
  diff, `git status` them; the thorough check is a clean worktree of HEAD, which is what CI sees.
- **An editable install defeats that worktree** (`pip install -e .`, symlinked `node_modules`, `go.work`,
  cargo path overrides build from the original checkout): set `PYTHONPATH=<worktree>/src` and, from inside
  the worktree, `python -c "import pkg; print(pkg.__file__)"` must print a worktree path.
- **Tells it already happened:** "nothing to commit" right after you edited, or a branch you never
  selected. Read `git reflog` before concluding your edits were never written.

Relates to [[verify-dont-anchor]], [[preserve-before-destroying]].

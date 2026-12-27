---
name: shell-gotchas
description: The Bash tool runs bash (CLAUDE_CODE_SHELL), but `ssh host 'cmd'` still runs cmd in the remote zsh login shell — send remote work as a bash script. Write non-trivial shell to a file. Catalog in the shell-footguns skill.
metadata:
  type: feedback
  check: "n/a — a property of the harness's shell, asserted as a working stance"
---

The Bash tool runs **bash** here (`CLAUDE_CODE_SHELL=/usr/bin/bash` in `settings.json`,
because a dozen gate rules existed only to catch zsh semantics). Login shells on remote hosts are still
**zsh**, so **`ssh host '<cmd>'` runs `<cmd>` under zsh** — globs, word-splitting and `nomatch` behave
the zsh way there. Send remote work as `ssh host 'bash -s' < script.sh` or `ssh host bash -c '…'`.

- **Beyond a one-liner, write a `#!/usr/bin/env bash` script to a file and run `bash <file>`** — and in it,
  `set -o pipefail` (off globally on purpose: it breaks `cmd | grep -q`), and then never `grep -q` on a pipe:
  use `grep -c … >/dev/null`.
- **`set -e` typed into the Bash tool does nothing** (errexit is ignored there); chain with `&&`. A failed
  `git worktree add` once let the next `cd` fail and the rest ran in the main clone.
- **Detaching (`nohup`/`setsid`) needs a waiter armed in the same turn** (`run_in_background` poll or `Monitor`);
  then verify the job did one iteration of real work, not that it is "running". `detached-work-gate.sh` nudges at Stop.
- **Under herdr ([[herdr-peer-sessions]]), `SSH_AUTH_SOCK` can point at a herdr socket with no agent behind it**
  (`ssh-add -l`: "Error connecting to agent"), so git over ssh fails with `Permission denied (publickey)`. Point it at
  your real agent's socket in the same command as the push (gnome-keyring 40: `/run/user/$(id -u)/keyring/ssh`), and
  check with `ssh-add -l`.

`bash-footgun-gate.sh` guards against or blocks the silent traps; `script-lint.sh` advises on `*.sh` files written with Write/Edit
only. **Load `shell-footguns` when writing a script, when a result looks wrong, or before adding a gate rule** —
it holds the catalog and the reasons.

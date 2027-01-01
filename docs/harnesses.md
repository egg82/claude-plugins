# Using these plugins with OpenCode and pi

The plugins here are written for Claude Code, but most of them work in OpenCode and pi too. Skills are plain
`SKILL.md` folders that all three read. Hooks stay Claude Code hook scripts, and one small adapter per harness
runs them there, so nothing is written twice.

Install by hand, as below. There is no installer here; `adapters/install.json` and `setup-ai.json` are for
anyone writing one.

## What works where

| | Claude Code | OpenCode, pi |
|---|---|---|
| Skills | all | all except those marked `compatibility: claude-code` |
| Stances | all | all except those marked `compatibility: claude-code` |
| Hooks before and after a tool call | all | through the adapter, for the tools in [`map.json`](../adapters/claude-hooks/map.json) |
| Hooks on prompt submit | all | through the adapter |
| Hooks at session start, turn end, subagent end | all | none |

In practice that means `shell-safety`'s `bash-footgun-gate`, `glab-merge-gate` and `script-lint`,
`secret-guard`'s `secret-redact` and `continuity`'s `prompt-clock` run in OpenCode and pi. The `Stop` hooks
don't, because the adapter has no turn-end event and most of them read Claude Code's session transcript, which
the other harnesses don't write. `research`'s `search-craft-gate` counts searches
from the same transcript, so it is marked Claude-Code-only.

## How the adapter works

`adapters/claude-hooks/` holds:

- `pi.ts`, a pi extension, and `opencode.js`, an OpenCode plugin. They are thin wrappers.
- `core.mjs`, which does the work both of them share.
- `map.json`, the one place the event, tool and field names are mapped. An installer can read it too.

On each tool call and each prompt the adapter reads every chosen pack's `hooks/hooks.json` and runs the
matching commands as Claude Code would:

- **Input:** Claude-shaped JSON on stdin. The tool name and the argument names are translated to Claude's
  (`bash` → `Bash`, `filePath` or `path` → `file_path`, pi's `edit` → `Edit` or `MultiEdit`). There is no
  `transcript_path`. On prompt submit the payload adds `context_tokens`, the harness's own count of the
  context the next call sends; it is absent or 0 before the first reply.
- **On prompt submit:** stdout, or `hookSpecificOutput.additionalContext`, reaches the model as hidden context
  beside the prompt; `systemMessage` is shown as a notice (pi) or toast (OpenCode). Exit 2 can't hold the
  prompt back; its stderr goes to the model instead.
- **Environment:** `CLAUDE_PLUGIN_ROOT` is the pack's directory. `AGENT_HARNESS` is `pi` or `opencode`.
- **Before a tool call:** exit 2 blocks the call, and stderr is the reason the model sees.
  A hook can't rewrite the call here (`updatedInput` is ignored), so `bash-footgun-gate` blocks where in Claude
  Code it would add a guard line and let the command run.
- **After a tool call:** a hook's `hookSpecificOutput.updatedToolOutput` replaces the output the model sees.
  Exit 2 appends stderr to that output.
- **Anything else:** any other exit, a crash, or a timeout is ignored, as Claude Code ignores it. An entry's
  `timeout` is honoured; the default is 60 seconds.
- **Log:** every outcome other than a plain allow is one logfmt line in
  `${XDG_STATE_HOME:-~/.local/state}/agent-hooks/adapter.log`, which starts over past 1 MB. The `outcome`
  field is one of `block`, `feedback`, `replace`, `error`, `timeout`, `skipped` (an unreadable `hooks.json`) or
  `adapter_error`. A line about a hook also names the event, harness, pack, hook, tool and session. Command text, tool output and hook stderr are never
  logged, since any of them can hold a secret.

A matcher is matched against the translated name. So a hook on `Agent`, `Monitor` or `WebSearch` in pi
never fires, and neither does a hook on a tool `map.json` doesn't list. One example of the latter is OpenCode's
`apply_patch`.

## Install by hand

Reference the adapter where it sits in a checkout of this repo. Don't copy it: it imports `core.mjs` and
`map.json` from beside its real path.

| | Skills | Hooks |
|---|---|---|
| Claude Code | `/plugin install <plugin>@egg82` | come with the plugin |
| OpenCode | link `plugins/<plugin>/skills/*` into `~/.agents/skills/` | symlink `adapters/claude-hooks/opencode.js` into `~/.config/opencode/plugin/` |
| pi | link `plugins/<plugin>/skills/*` into `~/.agents/skills/` | add `<checkout>/adapters/claude-hooks/pi.ts` to `extensions` in `~/.pi/agent/settings.json` |

For pi, use absolute paths in that `extensions` list. `pi -e <file>` also loads an extension, but only into that
one process: the subagents it starts would run without your hooks.

**If OpenCode hangs at startup once a plugin is installed,** start it with `npm_config_audit=false` in its
environment, or put `audit=false` in `~/.npmrc`, which turns off npm's audit everywhere. OpenCode (seen on 1.19.6)
installs its plugin package with npm on first start, and the security audit at the end of that can run for minutes.

`~/.agents/skills/` is read by both, so one set of links serves both. Skip skills marked
`compatibility: claude-code`.

**Load [`adapters/claude-tools.md`](../adapters/claude-tools.md) with the skills.** The skills name Claude
Code's tools (subagents, `AskUserQuestion`, `WebSearch`, …), and this short note tells the assistant what to
use instead. Add it to OpenCode's `instructions` in `opencode.json`, or pass it to pi with
`--append-system-prompt`.

**Give pi a `task` tool:** add `<checkout>/adapters/pi-task.ts` to the same `extensions` list. pi has no subagent tool;
OpenCode has its own `task` tool. Each subagent is a `pi -p --no-session` run through the `pi` on `PATH`, on the
caller's model unless the task picks another. Depth is capped as Claude Code caps it, by
`CLAUDE_MAX_SPAWN_DEPTH` (default 2: a grandchild cannot delegate); in OpenCode the worker plugin sets
OpenCode's own `subagent_depth` to that value and lets `general` and the workers use `task`. The models a task may
pick come from `AGENT_TASK_MODELS`, a JSON array of `{"model": "provider/id", "name": …, "use": …}`, best
first. List only models your key may call; the `use` notes are what the orchestrator chooses by. Unset or
unparsable, the tool has no `model` field.

**Give both a `bash_bg` tool,** which runs a command in the background and messages the session when it exits.
For pi, add `<checkout>/adapters/pi-bg.ts` to `extensions`. For OpenCode, copy `adapters/opencode-bg.js` into the
config's `plugin/` directory.

The harness's own `bash` joins in: a command that still runs after 10 minutes goes on as such a job, without being
restarted, and the tool call answers with the output so far. A shorter `timeout` still ends the command, and the end
of the session ends every job. `pi -p`, `opencode run` and subagents keep their plain `bash`, and so does an agent
box (a launcher that sets `SETUP_AI_BOX_RUNTIME`), which brings its own. In OpenCode this needs `"shell"` to be bash,
and OpenCode's own limit of two minutes no longer applies to the main session.

In pi the subagents run in the background: the call names them and returns, and each one's report arrives as a
message (`customType` `task`, starting `[task ID "DESCRIPTION" STATUS]`) that starts a new turn. The footer shows
which ones run, `/tasks` stops one or all, and the end of the session ends them. Esc ends only the turn. The call
waits for the reports where nothing would be left to report to (`pi -p`, a subagent that delegates), and in an
agent box unless `AGENT_TASK_BACKGROUND=on`. OpenCode has background subagents of its own.

**Give subagents a lean `worker` type,** as Claude Code's `worker` agent is. Both harnesses otherwise send
a subagent everything the parent loads: the stances, your own rules and AGENTS.md. A worker starts without any of them and gets
[`adapters/worker.md`](../adapters/worker.md) (the rules every child needs) and `claude-tools.md` instead. Its
parent asks for one with `subagent_type: "worker"` on the `task` tool. A file a worker must still load goes in
`AGENT_WORKER_KEEP`, a `:`-separated list of paths.

- **pi:** built into `adapters/pi-task.ts`, and the default when a task names no type. The child runs with
  `--no-context-files`, and its system prompt's `--append-system-prompt` text is swapped for the worker
  rules. `worker.md` and `claude-tools.md` must sit beside `pi-task.ts`; without them every task runs as
  general.
- **OpenCode:** put `adapters/opencode-worker.js` in the config's `plugin/` directory, with `worker.md` and
  `claude-tools.md` beside it (copies, or a symlink to the checkout). It defines the
  `worker` agent (a `worker` entry in `opencode.json`'s `agent` overrides it) and, for that agent's sessions,
  removes every `instructions` file and AGENTS.md from the system prompt. An agent definition alone can't do
  this: its `prompt` replaces only OpenCode's base prompt, and `instructions` reach every agent.
  OpenCode's `task` takes no model, so each `AGENT_TASK_MODELS` entry becomes its own lean agent,
  `worker-<id>` (the part after the `/`), on that model, described by the entry's `name` and `use`.

**An installer reads [`adapters/install.json`](../adapters/install.json)** to learn which adapters to put
where, so a new adapter ships with a change here and none in the installer:

- `schema`: `1`. An installer that doesn't know the number keeps what it installed before.
- `pi`: extensions to load. `opencode`: plugins to place in the config's `plugin/` directory.
- `support`: files every adapter reads from beside itself. Install them next to each copy.
- Every entry is a bare filename in `adapters/`, with no `/`.
- **A support file is never `.js` or `.ts`.** OpenCode loads every `*.js` and `*.ts` in `plugin/`, so one
  copied there beside a plugin would load as a plugin.

`claude-hooks/` isn't listed: it loads in place from the checkout, as described above.

**[`setup-ai.json`](../setup-ai.json) is a suggested starting set** for a first install: `default_packs` names
directories in `plugins/`, `default_stances` names files in `stances/always-on/`. It lists no models, because
which ones you can call depends on your provider and key.

**Choose packs with `AGENT_HOOK_PACKS`:** a `:`-separated list of plugin directories, for example
`$HOME/src/claude-plugins/plugins/shell-safety:$HOME/src/claude-plugins/plugins/secret-guard`. Set but
empty means no packs. Unset means every pack in the checkout.

Two hooks need things on the machine:

- `bash-footgun-gate` assumes commands run in bash. pi's shell tool runs bash. OpenCode's follows `$SHELL`, so if
  yours is zsh, set `"shell": "/bin/bash"` in `opencode.json`.
- `secret-redact` needs `gitleaks` on `PATH` or in `~/.local/bin`, recent enough to have `gitleaks stdin`
  (see the README).

## Marking what only works in Claude Code

- **A skill or stance** that is useless outside Claude Code says so in its frontmatter:
  `compatibility: claude-code`. This is a standard Agent Skills field; OpenCode and pi accept it and ignore
  it, and an installer should leave the file out. Naming a Claude Code tool is not a reason to mark one:
  `claude-tools.md` maps the common tools. Mark a skill when its scripts call `claude` or read Claude Code's
  own files (`skill-golf`, `config-hygiene`). Mark a stance only when the behaviour it steers exists only
  there; `skill-fanout-is-authorized` isn't one, because models in all three harnesses hold back from
  spawning agents unless told to.
- **A stance is read on every turn in every harness**, so keep a harness-specific clause to a few words in
  parentheses ("(`ListAgents` in Claude Code, `herdr agent list` under herdr)").
- **A hook entry** whose job only exists in Claude Code carries `"harnesses": ["claude-code"]` beside its
  `command`. `memory-write-gate` is one: it guards Claude Code's memory files. `delegation`'s subagent gates are
  others: they need the agent id Claude Code puts in the payload. Claude Code ignores the key; the
  adapter skips the entry anywhere not listed, and an installer shouldn't count it when deciding which packs to
  offer. An entry without the key runs everywhere its event and matcher allow.

## Declaring the tools a hook needs

A hook entry that can't do its job without a tool beyond bash, Python 3, git and coreutils names it:
`"requires": ["gitleaks"]`, beside `command`. `secret-redact` is the one that does. Claude Code and the adapter
ignore the key. An installer should install each named tool and leave the pack's hooks off until it works. A hook
that only *matches* a command, as `bash-footgun-gate` matches `kubectl` or `podman`, doesn't require that
command. Nor does `glab-merge-gate`, which only looks at `glab` commands and lets them through when `glab` can't
answer it.

## Limits of `secret-redact` outside Claude Code

The model never sees the redacted value of a tool call in either harness. Two copies on disk are out of the adapter's reach:

- OpenCode writes the shell output into `opencode.db` while the command is still streaming, before the
  after-tool hook runs. That row keeps the raw value. The stored final result and its UI copies are redacted.
- Both harnesses save the full output to a file when they truncate a long result. That file is not redacted.

The message a background job or subagent ends with doesn't pass the after-tool hook either, so a secret in it
is not redacted. That includes the rest of a `bash` command that went to the background after 10 minutes.

Treat a secret that reached a terminal as exposed, in any harness. The redaction banner says the same.

## Testing

- `bash ci/run-tests.sh` runs the hook suites and the adapter suites, each under a fresh `HOME`, and names any it
  skips. CI runs it on every pull request. It needs Node 18 or newer, Python 3, `jq`, `git` and `gitleaks`.
- `node --test adapters/claude-hooks/test-adapter.mjs` runs only the adapter against the real hook scripts in
  this checkout, under both harnesses' names.
- `adapters/claude-hooks/as-gate.mjs` lets an existing hook suite run through the adapter unchanged. The
  `shell-footguns` suite, for example, takes a `GATE=` script; its header shows how. Expect its Monitor cases
  and its skill-sync checks to fail that way: there is no Monitor tool outside Claude Code, and the sync check
  reads the gate file itself. The cases that expect code 3 (a rewrite) fail too, with 2: here they block.

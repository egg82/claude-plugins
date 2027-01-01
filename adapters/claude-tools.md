# Skills written for Claude Code

Many skills here were written for Claude Code and name its tools. When a step names one you don't have,
use the stand-in below. Don't skip the step, and say which stand-in you used.

- **A subagent, fresh agent or cold read** (`Agent`, "spawn", "delegate"): use one whenever a job splits
  into independent parts that each need more than a few tool calls (a review or sweep across several
  files or directories, research, a second opinion), and run the parts at once. Do a small job, a few
  short files, yourself. Use the `task` tool (OpenCode's own; pi's from `adapters/pi-task.ts`). In a pi
  without it, run `pi -p --no-session "<brief>"` with bash, several at once with `&` and `wait`, and start
  each brief with "You are a subagent: do the work yourself and start no other agents." The agent sees
  only its brief, which is the point of a cold read.
  **Subagents in the background:** when `task` answers that they were started, each report arrives as a
  message. Go on with other work or end your turn; don't wait, poll or do their work yourself.
- **A model named for a subagent** (`haiku`, `sonnet`, `opus`, or a `model` argument): `opus` means your
  own model. `sonnet` or `haiku` means the cheapest listed model whose note fits the work: in pi, from the
  `task` tool's `model` list; in OpenCode, the matching `worker-<model>` subagent type. With no such list,
  your own model. An agent you start yourself (`pi -p --model`, a herdr
  session) gets your own model or one from that same list. Never pick a model outside
  that list.
- **`SendMessage` to a running agent:** there is none. Put everything in the first brief, or start a new
  agent with the extra context.
- **`AskUserQuestion`:** ask in prose, with numbered options.
- **`WebSearch`:** in OpenCode, `webfetch` a known URL. In pi there is no web access. Either way, say
  plainly that a search wasn't run rather than answering as if it had.
- **`run_in_background` or `Monitor`:** use `bash_bg` (pi's from `adapters/pi-bg.ts`, OpenCode's from
  `adapters/opencode-bg.js`); its exit arrives as a message. For a `Monitor` that reports every event,
  make the command exit on the first one and start it again after each. Without `bash_bg`, run the
  command in the foreground with a `timeout`. A `bash` command that still runs after 10 minutes becomes
  such a job by itself, and the answer says so: don't start it again.
- **`claude -p`:** `pi -p --no-session` or `opencode run`.
- **Claude Code's files:** `~/.claude/memory/` and `CLAUDE.md` mean your global
  `AGENTS.md` (`~/.config/opencode/` or `~/.pi/agent/`). Session transcripts are under `~/.pi/agent/sessions/` in
  pi; `opencode export <session>` dumps one from OpenCode.

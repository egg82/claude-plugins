---
name: herdr-peer-sessions
description: Start new Claude sessions as herdr agents (a tab per session) so the user can see and track them
metadata:
  type: feedback
---

When the user runs Claude Code inside herdr (`HERDR_ENV=1`), **a new session they should see and track is a herdr
agent, not a `claude --bg` or `claude -p` worker**, which herdr's tabs never show. A long-running session gets its
own tab; a short helper can be a sibling pane (`pane split --current --no-focus`).

**How:** method is `herdr --skill` (the installed binary is the authority on syntax). The shape is
`herdr tab create --workspace "$HERDR_WORKSPACE_ID" --cwd <repo> --label <name>`, then
`herdr agent start <name> --kind claude --pane <root_pane> -- --model <model>`, then
`herdr agent prompt <name> "<brief>"`.

**Confirm the agent came up before prompting it**: a new pane opens a login shell, and a shell-framework update
question can eat the typed start command. Not a running claude? Close that tab and start again.

**After the first prompt, talk to a peer only with `SendMessage`, never `herdr agent prompt` again.** Prompting types
into the pane's input box and splices into whatever the user is typing there, even mid-word. This holds for a
successor too. Only if a just-started agent is not yet reachable ("No agent named ... is reachable") fall back to a
short `herdr agent prompt`, anything long in its handoff file.

**Handing off at a context limit leaves your subagents reporting to YOU, not the successor.** Keep the old tab open to
relay their reports (append each to the handoff, then message the successor) and tell the user. As soon as the successor works
and nothing waits on the user, mark yourself finished: the `continuity` plugin's `handoff-close` hook closes your tab once
your subagents and shells are done, and its context nudge gives the command. A late report goes to whoever its `where
<successor>` names, since that one may have handed off too.

**One session has two names**: its herdr label and its `ListAgents` name, so a parent can report "two sessions on one
handoff" and you negotiate with yourself. The tell: `herdr agent prompt`'s `agent_session.value` is your own session id
(the uuid in your scratchpad path). Check that before telling a "duplicate" to stop.

**Watch every peer you prompt, all at once, in the background** — never `herdr agent wait` or `agent prompt --wait`,
which hold your turn on one session while another sits stuck. Once each name shows `working` in `herdr agent list`
(just after a prompt a peer can still read idle, and the loop returns at once), start this with `run_in_background`,
then keep working or end your turn:
`until herdr agent list | jq -e --args 'any(.result.agents[]; (.name as $n | $ARGS.positional | index($n)) and .agent_status != "working")' <names> >/dev/null; do sleep 30; done`.
It returns when any of them stops working; `herdr agent read` that one, act, and re-arm with the rest. A misspelled
name never matches, and an unnamed agent has no `name` field at all. A `blocked` peer stays stuck until answered:
deal with it first, reading the dialog and asking the user before answering it.

Relates to [[skill-fanout-is-authorized]].

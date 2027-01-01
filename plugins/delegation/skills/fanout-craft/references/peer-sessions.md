# Peer SESSIONS — mechanics and measurements

Detail behind `SKILL.md` §4b. Open it before starting or driving a peer session.

Discover peers with `ListAgents`; address them by the name it prints.

**You can start and drive them yourself — none of this needs a human at a terminal.** There are two
distinct modes, they are alternatives rather than complements, and the choice determines whether the
worker can live on another machine. All of the below is tested, including the parts that failed.

**Mode A — `--bg`, for a worker you want in the message channel.**

```bash
cd /path/to/other/repo && claude --bg --model sonnet "<bounded prompt>"
```

Starts a background session **in that directory** and returns immediately; it then appears in
`ListAgents` as `bg` and takes `SendMessage` by name, round-trip confirmed. `claude agents --json`
lists every session with its `cwd`. **Local machine only** — see below.

One sharp edge: a *running* `--bg` agent **cannot** be resumed from the CLI. `--resume` on one errors
out and tells you to attach (needs a TTY) or `--fork-session` (which branches a copy rather than
continuing the original). So `--bg` buys you the message channel at the cost of CLI drivability.

**Mode B — a session id you choose, for a worker you drive by CLI.**

```bash
SID=$(uuidgen)
claude -p --session-id "$SID" --model haiku "<first task>"
claude -p --resume    "$SID" --model haiku "<follow-up, same conversation>"
```

This is the general mechanism and the more capable one. No TTY, no socket, full conversational
continuity across invocations — verified by having turn 1 memorise a token and turn 2 recall it.
Because you pick the id up front, there is nothing to discover: the address is whatever you generated.

**Across machines, Mode B works and Mode A does not.** Peer discovery uses unix sockets under
`/run/user/<uid>/cc-socks` on the **local** machine, so a session on another host never appears in
your `ListAgents` and cannot be messaged. But driving one over SSH with `--session-id` / `--resume`
works exactly as it does locally, continuity included — confirmed on a second host, in a chosen
directory, on a cheap model, across two turns.

Two traps when doing that over SSH, both hit here:

- **Use the absolute path to the binary.** A non-interactive SSH shell does not source the profile
  that puts `~/.local/bin` on `PATH`, so `command -v claude` reports it missing when it is plainly
  installed. That null nearly got filed as "not supported".
- **Give the call a real timeout.** Two `-p` turns comfortably exceed a default two-minute tool
  timeout, and the second turn silently never ran.

**`--model` and `--effort` are accepted in both modes**, and that is the cost lever. A human-opened
interactive session runs whatever the default is — often the expensive model. A worker you start can
be `sonnet` or `haiku`, which is worth doing. It does **not** reverse the matched-pair measurement
below — that one held the model constant (checked before dispatch, not assumed) and the peer still
cost ~1.4x more, so the peer's disadvantage is structural, not a model artifact. Starting a worker
yourself removes the *accidental* premium of an expensive default on top of it; it does not make a
peer the cheap option. Other flags a worker may need: `--add-dir`, `--settings`, `--agents`,
`--append-system-prompt`, `--permission-mode`.

**How far apart are they, actually? Measured, matched.** Same task, byte-identical prompts, the same
150-word cap, both on the same model (checked before dispatch, not assumed) — so the only difference
left is the mechanism:

| | subagent | peer session |
|---|---|---|
| requests | 5 | 9 |
| tool calls | 2 | 5 |
| delegate-side spend | 0.81 units | **1.13 units** |
| payload returned | ~1.1k chars | ~1.1k chars |

**The peer cost ~1.4x MORE, and returned the same amount.** A peer pays a full session's startup —
its own system prompt and resident prefix — where a subagent starts leaner. With the caps matched,
the returned payloads were indistinguishable, which retrospectively demolishes an earlier unmatched
comparison here that had claimed a large peer advantage: that ratio was measuring the briefing, not
the mechanism, and it was wrong.

Quality was comparable and neither dominated: on an identical audit task both correctly enumerated
every rule and both independently found the same real over-match; each then found one further defect
the other missed, and both of those were confirmed by execution. Two independent readings of the same
artifact were worth more than either alone — which is an argument for pairing them, not for choosing.

What is *structurally* different, and cannot be briefed away:

- a subagent's report is **forced** into the controller's context — you cannot opt out of receiving it;
- a peer's transcript **never enters yours at all**, and you choose what to ask back;
- a subagent's completion notifies you; a peer's does not.

**A peer is a whole session**, so it pays its own resident prefix and its own context growth;
splitting work across peers cuts the *quadratic* re-read term that makes long sessions expensive, but
it does not make the fixed per-request overhead disappear. Modelled on one machine's real sessions,
splitting into four cut context tokens re-read to ~29% of actual, while the share attributable to the
irreducible resident prefix rose from 6% to 20% — which is why trimming residency and splitting
sessions are complements, not alternatives.

## 4b. Peer SESSIONS, when the work should not land in your context

A subagent's report comes back **into** your context; a peer session's does not. That single
difference decides which to reach for, and it matters more than it sounds, because a controller's
context is re-read on every one of its subsequent requests.

**Reach for a peer session when** the work is long-running, spans a repo or checkout you are not in,
or would return a large artifact you only need the conclusion of. The classic shape is a controller
coordinating one session per repo — the answer to "these two repos should really be one" without
merging them. **Reach for a subagent when** you want the findings in hand to reason over immediately,
and the volume is small enough that absorbing it is fine.

**A peer session is not the cheap option for bounded work — it is the more expensive one** (~1.4x
on a matched pair, same payload). It wins only when the alternative is a large payload landing in your
context, or a long-running job whose whole transcript would otherwise accumulate there. For a task that
fits in 150 words either way, take the subagent. So the decision is not "which is cheaper" — it is
**whether you want the work in your context**. If you need to reason over the detail immediately, take
the subagent and cap its report. If you only need the conclusion, or the work is large and
long-running, a peer keeps the whole transcript out of your context permanently, which is the part no
briefing discipline can replicate.

**How to start and drive one** — `claude --bg` (local, message channel) versus a chosen
`--session-id` driven by `claude -p --resume` (works over SSH too), the SSH traps, the flags a worker
needs, and the matched measurement — is at the top of this file.

**The one thing that does not come for free: completion.** A subagent's finish notifies you
automatically. A peer session's does not — nothing wakes you when it is done, so a controller that
assumes otherwise either blocks or silently proceeds on stale state. So make it part of the protocol
in the very first message:

- tell each peer to **message you back when it finishes**, and to say so explicitly if it is
  stopping early or blocked, rather than going quiet;
- **cap the reply length in the brief**. A peer that returns a transcript has thrown away the entire
  benefit; ask for a conclusion, and a pointer to a file for anything longer;
- keep a list of who you dispatched and what you are still waiting on, and **name outstanding peers
  when you report** — an unanswered peer is an open question, not a null result;
- if a peer needs to be sequenced after another, say so when you dispatch it, or wake it yourself
  when its dependency lands. There is no scheduler doing this for you.
- **"Done" is not enough: peers say *done, nothing armed* or *done, waiting on X*** — the difference
  is the whole signal, and on receiving it you send work or say resting is correct. The fleet can go
  idle all at once with work outstanding and nothing will wake it.
- **The protocol dies in compaction** — write it, and the queue, into the working repo (`CLAUDE.md`,
  `NEXT.md`), not only into a chat message.
- **Verify what a peer hands you before relaying it to the operator** — a good peer is the dangerous
  case. Never relay a peer's list of the user's open items; never retype an identifier a peer wrote.

When coordinating peers, read `references/orchestrator-protocol.md` — the full protocol and the
incidents behind each rule.

**Permission boundaries are per-session**: never ask a peer to do something blocked in your own
session — that launders the user's decision, and the correct move is to surface it to the user instead.

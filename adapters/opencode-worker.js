/**
 * A `worker` subagent for OpenCode: Claude Code's lean `worker` agent. A `task` call with
 * `subagent_type: "worker"` starts a child without the `instructions` files (stances, the user's own
 * rules) and AGENTS.md, which OpenCode otherwise sends to every agent, and with the rules in
 * `worker.md` and the tool stand-ins in `claude-tools.md` instead.
 *
 * It also sets OpenCode's own `subagent_depth` (default 1: subagents cannot delegate) to
 * CLAUDE_MAX_SPAWN_DEPTH, the knob Claude Code's agent-depth-gate reads: default 2, so main, a child
 * and a grandchild may run and the grandchild may not delegate. An unparsable value means 2; a
 * `subagent_depth` in the user's config wins.
 *
 * Install in the config's `plugin/` directory with `worker.md` and `claude-tools.md` beside it (a copy of all
 * three, or a symlink to the checkout: they are read from beside its real path). A `worker` entry in opencode.json's `agent` overrides the definition here.
 */
import { readFileSync, realpathSync } from "node:fs"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"

const HERE = dirname(fileURLToPath(import.meta.url))
const RULES = ["worker.md", "claude-tools.md"].map((f) => readFileSync(join(HERE, f), "utf8")).join("\n")
const HEADER = /^Instructions from: (.+)$/gm
// The header names a file as opencode.json spells it, so compare real paths (/home may be a symlink).
const real = (p) => {
  try {
    return realpathSync(p)
  } catch {
    return p
  }
}
// AGENT_WORKER_KEEP: `:`-separated instructions files a worker still loads.
const KEEP = new Set((process.env.AGENT_WORKER_KEEP ?? "").split(":").filter(Boolean).map(real))

const AGENT = {
  description:
    "Default subagent for delegated work: research, review, code and doc changes, sweeps. Same tools as " +
    "general but starts without the user's stances, rules and AGENTS.md (much cheaper, " +
    "every turn); the rules a child needs are in its own prompt. Use instead of general unless the " +
    "task is about the user's preferences themselves.",
  mode: "subagent",
}

const MAX_DEPTH = /^\d+$/.test(process.env.CLAUDE_MAX_SPAWN_DEPTH ?? "") ? Number(process.env.CLAUDE_MAX_SPAWN_DEPTH) : 2

// AGENT_TASK_MODELS: the models a subagent may run on instead of the caller's, as a JSON array of
// `{model: "provider/id", name, use}`, best first; list only models your key
// may call. OpenCode's `task` takes no model, so each becomes its own
// `worker-<id>` agent; plain `worker` stays on the caller's model. Unset or unparsable: none.
function taskModels() {
  try {
    const list = JSON.parse(process.env.AGENT_TASK_MODELS ?? "[]")
    return Array.isArray(list) ? list.filter((m) => m && typeof m.model === "string" && m.model.includes("/")) : []
  } catch {
    return []
  }
}
const MODEL_WORKERS = Object.fromEntries(
  taskModels().map((m) => [
    `worker-${m.model.slice(m.model.indexOf("/") + 1)}`,
    {
      ...AGENT,
      model: m.model,
      description:
        `Worker on ${m.name ?? m.model}${m.use ? `: ${m.use}` : ""}. Pick the cheapest worker-<model> whose note ` +
        "fits the task; plain worker runs on your own model.",
    },
  ]),
)
const WORKERS = new Set(["worker", ...Object.keys(MODEL_WORKERS)])

export const Worker = async () => {
  const agent = new Map()
  return {
    config: async (cfg) => {
      cfg.agent = { worker: AGENT, ...MODEL_WORKERS, ...cfg.agent }
      cfg.subagent_depth ??= MAX_DEPTH
      // A subagent sees `task` only when its agent has an explicit `task` rule; subagent_depth alone
      // leaves the tool hidden. Grant it where the user's config hasn't decided.
      for (const name of ["general", ...WORKERS]) {
        const a = (cfg.agent[name] ??= {})
        a.permission ??= {}
        if (typeof a.permission === "object" && !("task" in a.permission)) a.permission.task = "allow"
      }
    },
    "chat.message": async (input) => {
      if (input.agent) agent.set(input.sessionID, input.agent)
    },
    "experimental.chat.system.transform": async (input, output) => {
      if (!WORKERS.has(agent.get(input.sessionID))) return
      // OpenCode reads back the array it passed in, so edit it in place.
      const system = output.system
      for (let i = 0; i < system.length; i++) {
        for (const [header, path] of [...system[i].matchAll(HEADER)]) {
          if (KEEP.has(real(path))) continue
          let body
          try {
            body = readFileSync(path, "utf8")
          } catch {
            continue
          }
          system[i] = system[i].replace(`${header}\n${body}`, "")
        }
      }
      system[system.length - 1] += `\n${RULES}`
    },
  }
}

/**
 * A `task` tool for pi: Claude Code's Agent and OpenCode's task, which pi lacks. Models reach for a
 * named tool far more readily than for a bash recipe, so this closes most of pi's delegation gap.
 *
 * Subagents run in the background: the call returns at once, and each one's report arrives as a message
 * that starts a new turn, or queues behind the current one. `/tasks` shows and stops them, and the end of
 * the session ends them. The call waits for the reports instead where nothing would be left to report to
 * (no screen: `pi -p`, a subagent that delegates), and in an agent box (SETUP_AI_BOX_RUNTIME) unless
 * AGENT_TASK_BACKGROUND=on says that the box can follow them.
 *
 * Each task runs as `pi -p --no-session` through the `pi` on PATH, so a child loads whatever your pi
 * settings load, this extension included, and runs on the caller's model. A task may pick another `model` from
 * AGENT_TASK_MODELS: a JSON array of `{model: "provider/id", name, use}`, best first; list only
 * models your key may call. With it unset or unparsable the option does not exist.
 *
 * Depth is capped as Claude Code's agent-depth-gate caps it: PI_TASK_DEPTH counts (the main session 0,
 * a child 1, its child 2), and the tool registers only below CLAUDE_MAX_SPAWN_DEPTH (default 2, so a
 * depth-2 agent cannot delegate). A missing or unparsable value fails open: depth 0, maximum 2.
 *
 * A task with `subagent_type: "worker"` is Claude Code's lean `worker` agent: the child starts without
 * the --append-system-prompt files (stances, the user's own rules) and AGENTS.md, and with the rules in
 * `worker.md` and the tool stand-ins in `claude-tools.md` instead.
 * Load it from `extensions` in ~/.pi/agent/settings.json, so children get it too; `worker.md` and `claude-tools.md` are read from beside it.
 */

import { spawn } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

const count = (v: string | undefined, fallback: number) => (/^\d+$/.test(v ?? "") ? Number(v) : fallback);
const DEPTH = count(process.env.PI_TASK_DEPTH, 0);
const MAX_DEPTH = count(process.env.CLAUDE_MAX_SPAWN_DEPTH, 2);
const CHILD_IS_LEAF = DEPTH + 1 >= MAX_DEPTH;

const PREAMBLE =
  "You are a subagent started by another agent, which sees only your final message. " +
  (CHILD_IS_LEAF ? "Do the work yourself; you cannot start other agents. " : "") +
  "End with a self-contained report of what you found or did.\n\n";

const HERE = dirname(fileURLToPath(import.meta.url));
// An installer that copies only this file leaves the worker rules behind, and a child that can't read
// them would fail to start; until they are beside it, every task runs as general.
const WORKER_READY = ["worker.md", "claude-tools.md"].every((f) => existsSync(join(HERE, f)));
// The only models a task may name instead of the caller's. The enum below keeps the agent off the
// provider's full menu, and execute() checks again, since this list is all that stands between them.
type TaskModel = { model: string; name?: string; use?: string };
function taskModels(): TaskModel[] {
  try {
    const list = JSON.parse(process.env.AGENT_TASK_MODELS ?? "[]");
    return Array.isArray(list) ? list.filter((m) => m && typeof m.model === "string" && m.model) : [];
  } catch {
    return [];
  }
}
const TASK_MODELS = taskModels();
const TASK_MODEL_IDS = TASK_MODELS.map((m) => m.model);

function startChild(prompt: string, agent: string, model: string | undefined, cwd: string) {
  const worker = agent === "worker" ? ["--no-context-files"] : [];
  const args = ["-p", "--no-session", ...worker, ...(model ? ["--model", model] : []), PREAMBLE + prompt];
  const child = spawn("pi", args, {
    cwd,
    env: { ...process.env, PI_TASK_DEPTH: String(DEPTH + 1), PI_TASK_AGENT: agent },
    stdio: ["ignore", "pipe", "pipe"],
  });
  const done = new Promise<{ ok: boolean; text: string }>((resolve) => {
    let out = "";
    let err = "";
    child.stdout.on("data", (d) => (out += d));
    child.stderr.on("data", (d) => (err += d));
    child.on("error", (e) => resolve({ ok: false, text: `could not start pi: ${e.message}` }));
    child.on("close", (code) => {
      if (code === 0) resolve({ ok: true, text: out.trim() });
      else resolve({ ok: false, text: `exit ${code}${err.trim() ? `: ${err.trim().slice(-500)}` : ""}${out.trim() ? `\n${out.trim()}` : ""}` });
    });
  });
  return { pid: child.pid, stop: () => void child.kill("SIGTERM"), done };
}

/** Is there somebody to report to later? */
const inBackground = (ctx: ExtensionContext) =>
  ctx.hasUI && (!process.env.SETUP_AI_BOX_RUNTIME || process.env.AGENT_TASK_BACKGROUND === "on");

type Job = { description: string; stop: () => void; stopped?: boolean };

export default function (pi: ExtensionAPI): void {
  if (DEPTH > 0) {
    // A child. A worker swaps the appended prompt files for its own rules.
    if (process.env.PI_TASK_AGENT === "worker") {
      // AGENT_WORKER_KEEP: `:`-separated prompt files a worker still loads.
      const keep = (process.env.AGENT_WORKER_KEEP ?? "").split(":").filter(Boolean);
      const rules = [...keep, ...["worker.md", "claude-tools.md"].map((f) => join(HERE, f))]
        .map((f) => readFileSync(f, "utf8"))
        .join("\n");
      pi.on("before_agent_start", async (event) => {
        const appended = event.systemPromptOptions.appendSystemPrompt;
        return { systemPrompt: appended ? event.systemPrompt.replace(appended, rules) : `${event.systemPrompt}\n\n${rules}` };
      });
    }
  }
  if (DEPTH >= MAX_DEPTH) return;

  const running = new Map<number, Job>();
  let next = 1;
  let closed = false;

  const show = (ctx: ExtensionContext) => {
    if (closed || !ctx.hasUI) return;
    const names = [...running.values()].map((j) => j.description).join(", ");
    ctx.ui.setStatus("task", running.size ? `${running.size} subagent${running.size > 1 ? "s" : ""} running: ${names} (/tasks to stop)` : undefined);
  };

  pi.registerCommand("tasks", {
    description: "Show the subagents that run, and stop one or all",
    handler: async (_args, ctx) => {
      if (!running.size) return ctx.ui.notify("No subagents are running.", "info");
      const lines = new Map([...running].map(([id, j]) => [`Stop ${id}: ${j.description}`, [j]]));
      if (running.size > 1) lines.set("Stop all", [...running.values()]);
      const chosen = await ctx.ui.select("Running subagents (Esc leaves them running)", [...lines.keys()]);
      for (const job of lines.get(chosen ?? "") ?? []) {
        job.stopped = true;
        job.stop();
      }
    },
  });

  pi.on("session_shutdown", async () => {
    closed = true;
    for (const job of running.values()) job.stop();
  });

  pi.registerTool({
    name: "task",
    label: "Task",
    description:
      "Hand work to subagents, each a fresh pi with its own context window and the same tools. " +
      "Use it when a job splits into independent parts that each need more than a few tool calls (a review " +
      "or sweep across several files or directories, research, a second opinion), or to keep a long search " +
      "out of your own context. Pass several tasks to run them at once. Do a small job, a few short files, " +
      "yourself. Each subagent sees only its prompt, so brief it fully: the goal, what is ruled out, which " +
      "files, the scope, and what to report back. Only its final message comes back to you. " +
      "Subagents run in the background when the answer says so: it then only names them, and each one's " +
      "report comes to you as a message when it finishes. Go on with other work or end your turn; don't " +
      "wait for them, check on them or ask how far they are.",
    parameters: Type.Object({
      tasks: Type.Array(
        Type.Object({
          description: Type.String({ description: "3-6 words naming the task" }),
          prompt: Type.String({ description: "The complete brief for the subagent" }),
          subagent_type: Type.Optional(
            Type.Union([Type.Literal("general"), Type.Literal("worker")], {
              description:
                "worker (the default): starts without the user's stances, rules " +
                "and AGENTS.md, with a subagent's rules instead, so it is much cheaper per turn. general: loads " +
                "everything you do; use it only when the task is about the user's preferences themselves.",
            }),
          ),
          ...(TASK_MODELS.length
            ? {
                model: Type.Optional(
                  Type.Union(TASK_MODEL_IDS.map((m) => Type.Literal(m)), {
                    description:
                      "The subagent's model. Pick the cheapest one whose note fits the task; leave it out to run " +
                      "on your own model, for work that needs your full strength. Best first:\n" +
                      TASK_MODELS.map((m) => `- ${m.model}${m.name ? ` (${m.name})` : ""}${m.use ? `: ${m.use}` : ""}`).join("\n"),
                  }),
                ),
              }
            : {}),
        }),
        { minItems: 1, maxItems: 8, description: "One entry per subagent; all run in parallel" },
      ),
    }),
    async execute(_id, params, signal, onUpdate, ctx) {
      const own = ctx.model ? `${ctx.model.provider}/${ctx.model.id}` : undefined;
      const asked = params.tasks.map((t) => (t as { model?: string }).model).filter((m): m is string => !!m);
      const refused = asked.filter((m) => !TASK_MODEL_IDS.includes(m));
      if (refused.length) throw new Error(`model not allowed for a task: ${refused.join(", ")}; leave model out to use your own`);
      const start = (t: (typeof params.tasks)[number]) => {
        const model = (t as { model?: string }).model ?? own;
        const child = startChild(t.prompt, WORKER_READY ? (t.subagent_type ?? "worker") : "general", model, ctx.cwd);
        const id = next++;
        const job: Job = { description: t.description, stop: child.stop };
        running.set(id, job);
        const done = child.done.finally(() => running.delete(id));
        return { id, job, pid: child.pid, done };
      };

      if (inBackground(ctx)) {
        const started = params.tasks.map((t) => {
          const { id, job, pid, done } = start(t);
          done.then((r) => {
            if (closed) return; // the session this belonged to is gone, and pi would throw
            show(ctx);
            const status = job.stopped ? "stopped by the user" : r.ok ? "finished" : "failed";
            pi.sendMessage(
              { customType: "task", content: `[task ${id} "${t.description}" ${status}]\n${r.text || "(no output)"}`, display: true },
              // Whoever stopped it is there and decides what comes next.
              { triggerTurn: !job.stopped, deliverAs: "followUp" },
            );
          });
          return { id, pid, description: t.description };
        });
        show(ctx);
        const names = started.map((s) => `- task ${s.id} "${s.description}"${s.pid ? ` (pid ${s.pid})` : ""}`);
        const text =
          `Started in the background:\n${names.join("\n")}\n\nEach one's report comes to you as a message when it finishes. ` +
          "Go on with work that doesn't need it, or end your turn: the message starts a new one. Don't wait, " +
          "check on them or do their work yourself. `kill <pid>` stops one.";
        return { content: [{ type: "text", text }], details: { tasks: started } }; // an agent box can read the pids
      }

      let done = 0;
      const results = await Promise.all(
        params.tasks.map(async (t) => {
          const child = start(t);
          signal?.addEventListener("abort", child.job.stop, { once: true });
          const r = await child.done;
          signal?.removeEventListener("abort", child.job.stop);
          done++;
          onUpdate?.({ content: [{ type: "text", text: `${done}/${params.tasks.length} subagents finished` }], details: {} });
          return { ...r, description: t.description };
        }),
      );
      const text = results
        .map((r) => `## ${r.description}${r.ok ? "" : " (failed)"}\n\n${r.text || "(no output)"}`)
        .join("\n\n");
      return { content: [{ type: "text", text }], details: { tasks: results.length, failed: results.filter((r) => !r.ok).length } };
    },
  });
}

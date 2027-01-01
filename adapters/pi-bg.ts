/**
 * A `bash_bg` tool for pi: Claude Code's `run_in_background`, which pi lacks. The command runs
 * detached from the turn; when it exits, its exit code and the end of its output arrive as a message
 * that starts a new turn (or queues behind the current one). An agent can end its turn while a wait
 * loop runs instead of blocking in bash until the loop finishes.
 *
 * pi's own `bash` joins in: a command that still runs after 10 minutes goes on as a `bash_bg` job. Nothing
 * is restarted: the tool call answers with the output so far, and the same process runs on. A shorter
 * `timeout` still ends it. Where another extension replaced `bash` (an agent box does), that one stays.
 * AGENT_BASH_BACKGROUND_AFTER sets another number of seconds, for trying this out.
 *
 * Children of pi-task and print mode (`pi -p`) get neither: nothing would be left to notify.
 * Load it from `extensions` in ~/.pi/agent/settings.json. Hooks and guards that gate `bash` should gate
 * `bash_bg` too (adapters/claude-hooks/map.json does).
 */

import { spawn } from "node:child_process";
import { randomUUID } from "node:crypto";
import { readdirSync, readFileSync } from "node:fs";
import { createBashToolDefinition, createLocalBashOperations, type ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

const TAIL = 2000;
const AFTER_S = Number(process.env.AGENT_BASH_BACKGROUND_AFTER) || 600;
const MARK = "AGENT_BASH_CALL";

/** The shell pi started with this mark in its environment; pi's bash tool doesn't say which pid it got. */
function markedChild(mark: string): number | undefined {
  try {
    for (const pid of readdirSync("/proc").filter((d) => /^\d+$/.test(d))) {
      try {
        if (!readFileSync(`/proc/${pid}/status`, "utf8").includes(`\nPPid:\t${process.pid}\n`)) continue;
        if (readFileSync(`/proc/${pid}/environ`, "utf8").split("\0").includes(`${MARK}=${mark}`)) return Number(pid);
      } catch {
        // ended meanwhile, or not ours to read
      }
    }
  } catch {
    // no /proc (macOS): the job runs on, without a pid to show
  }
  return undefined;
}

const textOf = (result: any): string => (result?.content ?? []).map((c: any) => c.text ?? "").join("\n");

export default function (pi: ExtensionAPI): void {
  if (process.env.PI_TASK_DEPTH) return;

  const running = new Map<number, () => void>(); // how to stop each job
  let next = 1;
  let closed = false;

  function report(id: number, description: string, status: string, output: string) {
    running.delete(id);
    if (closed) return; // the session this belonged to is gone, and pi would throw
    pi.sendMessage(
      { customType: "bash_bg", content: `[bash_bg ${id} "${description}" ${status}]\n${output.trim() || "(no output)"}`, display: true },
      { triggerTurn: true, deliverAs: "followUp" },
    );
  }

  pi.registerTool({
    name: "bash_bg",
    label: "Background bash",
    description:
      "Run a shell command in the background and get a message when it exits, with its exit code and " +
      "the end of its output. Use it for a wait loop (`until <check>; do sleep 30; done`), a long build " +
      "or test, or watching other sessions, instead of blocking in bash. Keep working or end your turn: " +
      "the message starts a new one. Stop it with `kill <pid>`.",
    parameters: Type.Object({
      command: Type.String({ description: "The shell command; runs under bash in the current directory" }),
      description: Type.String({ description: "3-6 words naming what it waits for or does" }),
    }),
    async execute(_id, params, _signal, _onUpdate, ctx) {
      if (!ctx.hasUI) {
        return { content: [{ type: "text", text: "bash_bg needs an interactive session to report back to; use bash" }], details: {} };
      }
      const id = next++;
      const child = spawn("bash", ["-c", params.command], { cwd: ctx.cwd, detached: true, stdio: ["ignore", "pipe", "pipe"] });
      let out = "";
      const keep = (d: Buffer) => (out = (out + d).slice(-TAIL));
      child.stdout?.on("data", keep);
      child.stderr?.on("data", keep);
      running.set(id, () => child.pid && process.kill(-child.pid, "SIGTERM"));
      const done = (status: string) => report(id, params.description, status, out);
      child.on("error", (e) => done(`could not start: ${e.message}`));
      child.on("close", (code, sig) => done(sig ? `killed by ${sig}` : `exited ${code}`));
      return {
        content: [{ type: "text", text: `started bash_bg ${id} (pid ${child.pid}); you'll get a message when it exits` }],
        details: { id, pid: child.pid },
      };
    },
  });

  // Here and not at load: only now is it known whether there is a screen, and whose `bash` this is.
  pi.on("session_start", async (_event, ctx) => {
    if (!ctx.hasUI || process.env.SETUP_AI_BOX_RUNTIME) return;
    if (!pi.getAllTools().find((t) => t.name === "bash")?.sourceInfo.path.startsWith("builtin:")) return;

    const own = createBashToolDefinition(ctx.cwd);
    pi.registerTool({
      ...own,
      description:
        `${own.description} A command that still runs after ${AFTER_S / 60} minutes goes on in the background: ` +
        "you get the output so far, and a message when it ends.",
      async execute(callId, params, signal, onUpdate, ctx) {
        const { shellPath, shellCommandPrefix } = pi.getSettings();
        const local = createLocalBashOperations({ shellPath });
        const mark = randomUUID();
        const bash = createBashToolDefinition(ctx.cwd, {
          commandPrefix: shellCommandPrefix,
          operations: {
            exec: (command, cwd, options) => local.exec(command, cwd, { ...options, env: { ...options.env, [MARK]: mark } }),
          },
        });
        // The turn's own signal reaches the command only until it goes to the background.
        const stop = new AbortController();
        const abort = () => stop.abort();
        if (signal?.aborted) abort();
        signal?.addEventListener("abort", abort, { once: true });
        let moved = false;
        let soFar: any;
        const result = bash.execute(callId, params, stop.signal, (update) => {
          if (moved) return;
          soFar = update;
          onUpdate?.(update);
        }, ctx);

        let timer: NodeJS.Timeout | undefined;
        const late = new Promise<"late">((resolve) => (timer = setTimeout(() => resolve("late"), AFTER_S * 1000)));
        try {
          if ((await Promise.race([result, late])) !== "late") return await result;
        } finally {
          clearTimeout(timer);
          signal?.removeEventListener("abort", abort);
        }

        moved = true;
        const id = next++;
        const pid = markedChild(mark);
        const line = params.command.trim().replace(/\s+/g, " ").replaceAll('"', "'");
        const description = line.length > 60 ? `${line.slice(0, 57)}...` : line;
        running.set(id, abort);
        result.then(
          (r: any) => report(id, description, `exited ${r.structuredContent?.exit_code ?? "unknown"}`, textOf(r)),
          // pi's bash throws for a time limit and for a stop, with the output and the reason as the text.
          (e: Error) => report(id, description, "ended", e.message),
        );
        const file = soFar?.details?.fullOutputPath;
        const note =
          `[Still running after ${AFTER_S / 60} minutes, so it goes on in the background as bash_bg ${id}${pid ? ` (pid ${pid})` : ""}. ` +
          "It wasn't interrupted, so don't start it again. You'll get a message when it ends: go on with other work or end your turn." +
          `${file ? ` All its output: ${file}` : ""}${pid ? ` Stop it with \`kill -- -${pid}\`.` : ""}]`;
        return { content: [{ type: "text", text: `${textOf(soFar).trim() || "(no output yet)"}\n\n${note}` }], details: soFar?.details };
      },
    });
  });

  pi.on("session_shutdown", async () => {
    closed = true;
    for (const stop of running.values()) {
      try {
        stop();
      } catch {
        // already gone
      }
    }
  });
}

/**
 * A `bash_bg` tool for pi: Claude Code's `run_in_background`, which pi lacks. The command runs
 * detached from the turn; when it exits, its exit code and the end of its output arrive as a message
 * that starts a new turn (or queues behind the current one). An agent can end its turn while a wait
 * loop runs instead of blocking in bash until the loop finishes.
 *
 * Children of pi-task and print mode (`pi -p`) don't get it: nothing would be left to notify.
 * Load it from `extensions` in ~/.pi/agent/settings.json. Hooks and guards that gate `bash` should gate
 * `bash_bg` too (adapters/claude-hooks/map.json does).
 */

import { spawn, type ChildProcess } from "node:child_process";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

const TAIL = 2000;

export default function (pi: ExtensionAPI): void {
  if (process.env.PI_TASK_DEPTH) return;

  const running = new Map<number, ChildProcess>();
  let next = 1;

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
      running.set(id, child);
      const report = (status: string) => {
        running.delete(id);
        pi.sendMessage(
          {
            customType: "bash_bg",
            content: `[bash_bg ${id} "${params.description}" ${status}]\n${out.trim() || "(no output)"}`,
            display: true,
          },
          { triggerTurn: true, deliverAs: "followUp" },
        );
      };
      child.on("error", (e) => report(`could not start: ${e.message}`));
      child.on("close", (code, sig) => report(sig ? `killed by ${sig}` : `exited ${code}`));
      return {
        content: [{ type: "text", text: `started bash_bg ${id} (pid ${child.pid}); you'll get a message when it exits` }],
        details: { id, pid: child.pid },
      };
    },
  });

  pi.on("session_shutdown", async () => {
    for (const child of running.values()) {
      try {
        if (child.pid) process.kill(-child.pid, "SIGTERM");
      } catch {
        // already gone
      }
    }
  });
}

/**
 * A `bash_bg` tool for OpenCode: Claude Code's `run_in_background`, which OpenCode's bash lacks. The
 * command runs detached from the turn; when it exits, its exit code and the end of its output are
 * posted to the session as a prompt, which starts a new turn or queues behind the current one.
 *
 * It asks OpenCode's own `bash` permission first, so opencode.json's `bash` rules (`curl *`: ask)
 * apply unchanged. Install as a file in the config's `plugin/` directory.
 */
import { spawn } from "node:child_process"
import { tool } from "@opencode-ai/plugin"

const TAIL = 2000

export const BashBg = async ({ client }) => {
  const running = new Set()
  const cleanup = () => {
    for (const pid of running) {
      try {
        process.kill(-pid, "SIGTERM")
      } catch {
        // already gone
      }
    }
  }
  process.once("exit", cleanup)
  let next = 1
  // The report must run on the session's model and agent; promptAsync without them uses the defaults.
  const last = new Map()

  return {
    "chat.message": async (input, output) => {
      const model = input.model ?? output.message?.model
      last.set(input.sessionID, { model, agent: input.agent ?? output.message?.agent })
    },
    tool: {
      bash_bg: tool({
        description:
          "Run a shell command in the background and get a message when it exits, with its exit code and " +
          "the end of its output. Use it for a wait loop (`until <check>; do sleep 30; done`), a long build " +
          "or test, or watching other sessions, instead of blocking in bash. Keep working or end your turn: " +
          "the message starts a new one. Stop it with `kill <pid>`.",
        args: {
          command: tool.schema.string().describe("The shell command; runs under bash in the project directory"),
          description: tool.schema.string().describe("3-6 words naming what it waits for or does"),
        },
        async execute(args, ctx) {
          await ctx.ask({ permission: "bash", patterns: [args.command], always: [], metadata: { command: args.command } })
          const id = next++
          const child = spawn("bash", ["-c", args.command], { cwd: ctx.directory, detached: true, stdio: ["ignore", "pipe", "pipe"] })
          let out = ""
          const keep = (d) => (out = (out + d).slice(-TAIL))
          child.stdout.on("data", keep)
          child.stderr.on("data", keep)
          if (child.pid) running.add(child.pid)
          const report = (status) => {
            running.delete(child.pid)
            const text = `[bash_bg ${id} "${args.description}" ${status}]\n${out.trim() || "(no output)"}`
            client.session
              .promptAsync({ path: { id: ctx.sessionID }, body: { ...last.get(ctx.sessionID), parts: [{ type: "text", text }] } })
              .catch((e) => console.error(`bash_bg: could not report job ${id}: ${e}`))
          }
          child.on("error", (e) => report(`could not start: ${e.message}`))
          child.on("close", (code, sig) => report(sig ? `killed by ${sig}` : `exited ${code}`))
          return `started bash_bg ${id} (pid ${child.pid}); you'll get a message when it exits`
        },
      }),
    },
  }
}

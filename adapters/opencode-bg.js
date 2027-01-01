/**
 * A `bash_bg` tool for OpenCode: Claude Code's `run_in_background`, which OpenCode's bash lacks. The
 * command runs detached from the turn; when it exits, its exit code and the end of its output are
 * posted to the session as a prompt, which starts a new turn or queues behind the current one.
 *
 * It asks OpenCode's own `bash` permission first, so opencode.json's `bash` rules (`curl *`: ask)
 * apply unchanged. Install as a file in the config's `plugin/` directory.
 *
 * OpenCode's own `bash` joins in: a command that still runs after 10 minutes goes on as a `bash_bg` job.
 * Nothing is restarted: the tool call answers with the output so far, and the same process runs on. A
 * shorter `timeout` still ends it; OpenCode's own limit of two minutes no longer applies. A plugin can't
 * take a running command out of OpenCode's hands, so this one starts it: the shell OpenCode starts reads
 * STAND_IN (through BASH_ENV), which only passes on the output of the real command. OpenCode still sees
 * the command itself, so its permission rules, its display and its limits work as ever.
 * Left as it was: subagents and `opencode run` (nothing would be left to report to), a shell other than
 * bash, and an agent box (SETUP_AI_BOX_RUNTIME), which has a `bash` of its own.
 * AGENT_BASH_BACKGROUND_AFTER sets another number of seconds, for trying this out.
 */
import { execFile, spawn } from "node:child_process"
import { closeSync, constants, createWriteStream, existsSync, mkdtempSync, openSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { constants as os, tmpdir } from "node:os"
import { basename, join } from "node:path"
import { setTimeout as sleep } from "node:timers/promises"
import { promisify } from "node:util"
import { tool } from "@opencode-ai/plugin"

const TAIL = 2000
const MOVED_TAIL = 50_000 // of a moved command: as much as bash itself would have shown
const AFTER_MS = (Number(process.env.AGENT_BASH_BACKGROUND_AFTER) || 600) * 1000
const DEFAULT_MS = Number(process.env.OPENCODE_EXPERIMENTAL_BASH_DEFAULT_TIMEOUT_MS) || undefined
// What a call without a limit gets, so that OpenCode's own doesn't end it. The model sees it in the call and repeats it.
const NO_LIMIT_MS = 24 * 3600 * 1000
const HEADLESS = process.argv[2] === "run"

const STAND_IN = `exec 3<"$AGENT_BASH_JOB/out" && echo $$ >"$AGENT_BASH_JOB/pid" && cat <&3
exit "$(<"$AGENT_BASH_JOB/code")"
`

const alive = (pid) => {
  try {
    return process.kill(pid, 0)
  } catch {
    return false
  }
}

export const BashBg = async ({ client }) => {
  const running = new Set()
  const stop = (pid, signal = "SIGTERM") => {
    try {
      process.kill(-pid, signal)
    } catch {
      // already gone
    }
  }
  const cleanup = () => running.forEach((pid) => stop(pid))
  process.once("exit", cleanup) // for `opencode serve`; the TUI runs plugins in a worker, which only gets dispose
  let next = 1
  // The report must run on the session's model and agent; promptAsync without them uses the defaults.
  const last = new Map()
  const report = (sessionID, id, description, status, out) => {
    const text = `[bash_bg ${id} "${description}" ${status}]\n${out.trim() || "(no output)"}`
    client.session
      .promptAsync({ path: { id: sessionID }, body: { ...last.get(sessionID), parts: [{ type: "text", text }] } })
      .catch((e) => console.error(`bash_bg: could not report job ${id}: ${e}`))
  }

  let takesOver = false
  const calls = new Map() // callID -> the bash call, from its permission question to its shell
  const main = new Map() // sessionID -> is it the person's own, not a subagent's?
  async function isMain(id) {
    if (!main.has(id)) {
      const { data } = await client.session.get({ path: { id } })
      if (!data) return false
      main.set(id, !data.parentID)
    }
    return main.get(id)
  }

  /** Runs the command of `call` once the stand-in is there, and passes its output on until it ends or 10 minutes are over. */
  async function run(call, dir, envOf, keepOpen) {
    let standIn
    try {
      for (let i = 0; i < 1000 && !standIn; i++) {
        await sleep(10)
        standIn = Number(existsSync(join(dir, "pid")) && readFileSync(join(dir, "pid"), "utf8"))
      }
      if (!standIn) return // it was stopped before it began
    } catch (e) {
      console.error(`bash_bg: could not run a command: ${e}`)
      return
    } finally {
      // From here on the stand-in is the only reader, so a write fails once it is gone.
      if (standIn) call.pipe = createWriteStream(null, { fd: openSync(join(dir, "out"), constants.O_WRONLY) }).on("error", () => {})
      closeSync(keepOpen)
      if (!standIn) rmSync(dir, { recursive: true, force: true })
    }

    const { command } = call.args
    const child = spawn("bash", ["-c", command], { cwd: call.cwd, env: envOf(), detached: true, stdio: ["ignore", "pipe", "pipe"] })
    if (child.pid) running.add(child.pid)
    let out = ""
    let id // set once it is in the background
    let timedOut = false
    const keep = (d) => {
      out = (out + d).slice(-MOVED_TAIL)
      if (!id) call.pipe.write(d)
    }
    child.stdout.on("data", keep)
    child.stderr.on("data", keep)
    const answer = (code, text = "") => {
      clearInterval(watch)
      clearTimeout(late)
      if (!existsSync(dir)) return // the stand-in was stopped
      writeFileSync(join(dir, "code"), String(code))
      call.pipe.end(text, () => setTimeout(() => rmSync(dir, { recursive: true, force: true }), 5000).unref())
    }
    const kill = () => {
      stop(child.pid)
      setTimeout(() => running.has(child.pid) && stop(child.pid, "SIGKILL"), 3000).unref()
    }
    // OpenCode ends the stand-in at the person's Esc and at a time limit; the command goes with it.
    const watch = setInterval(() => {
      if (alive(standIn)) return
      clearInterval(watch)
      clearTimeout(late)
      kill()
      rmSync(dir, { recursive: true, force: true })
    }, 200)
    const line = command.trim().replace(/\s+/g, " ").replaceAll('"', "'")
    const description = line.length > 60 ? `${line.slice(0, 57)}...` : line
    const late = setTimeout(() => {
      if (!alive(standIn)) return
      id = next++
      answer(
        0,
        `\n\n[Still running after ${AFTER_MS / 60_000} minutes, so it goes on in the background as bash_bg ${id} (pid ${child.pid}). ` +
          "It wasn't interrupted, so don't start it again. You'll get a message when it ends: go on with other work or end your turn. " +
          `Stop it with \`kill -- -${child.pid}\`.]`,
      )
      if (call.timeout > AFTER_MS) {
        setTimeout(() => {
          if (!running.has(child.pid)) return
          timedOut = true
          kill()
        }, call.timeout - AFTER_MS).unref()
      }
    }, AFTER_MS)
    const ended = (code, status, text) => {
      running.delete(child.pid)
      if (id) report(call.sessionID, id, description, timedOut ? `ended at its limit of ${call.timeout} ms` : status, out)
      else answer(code, text)
    }
    child.on("error", (e) => ended(127, "failed", `could not start: ${e.message}`))
    child.on("close", (code, sig) => ended(code ?? 128 + (os.signals[sig] ?? 0), sig ? `killed by ${sig}` : `exited ${code}`))
  }

  return {
    dispose: async () => cleanup(),
    config: async (cfg) => {
      takesOver = !HEADLESS && !process.env.SETUP_AI_BOX_RUNTIME && basename(cfg.shell ?? process.env.SHELL ?? "") === "bash"
    },
    "tool.definition": async (input, output) => {
      if (input.toolID !== "bash" || !takesOver) return
      output.description = output.description.replace(
        /If not specified, commands will time out after \d+ms\./,
        `Leave it out unless the command must be ended: without it, one that still runs after ${AFTER_MS / 60_000} minutes goes on in the ` +
          "background, and you get the output so far and a message when it ends.",
      )
    },
    "tool.execute.before": async (input, output) => {
      if (input.tool !== "bash" || !takesOver || !(await isMain(input.sessionID).catch(() => false))) return
      const asked = output.args.timeout === NO_LIMIT_MS ? undefined : output.args.timeout
      const timeout = asked ?? DEFAULT_MS
      calls.set(input.callID, { args: output.args, timeout, sessionID: input.sessionID })
      output.args.timeout = timeout ?? NO_LIMIT_MS
    },
    "shell.env": async (input, output) => {
      const call = calls.get(input.callID)
      if (!call) return
      calls.delete(input.callID)
      let dir, keepOpen
      try {
        dir = mkdtempSync(join(tmpdir(), "opencode-bash-"))
        await promisify(execFile)("mkfifo", ["-m", "600", join(dir, "out")])
        writeFileSync(join(dir, "stand-in"), STAND_IN)
        // Open at both ends, so that neither side waits for the other.
        keepOpen = openSync(join(dir, "out"), constants.O_RDWR)
      } catch (e) {
        console.error(`bash_bg: this command can't go to the background: ${e}`)
        return // OpenCode runs it itself, as without this plugin
      }
      const ours = { BASH_ENV: output.env.BASH_ENV ?? process.env.BASH_ENV, AGENT_BASH_JOB: undefined }
      Object.assign(output.env, { BASH_ENV: join(dir, "stand-in"), AGENT_BASH_JOB: dir })
      // Read when the command starts: another plugin may still add to it.
      const envOf = () => ({ ...process.env, ...output.env, ...ours })
      run({ ...call, cwd: input.cwd }, dir, envOf, keepOpen)
    },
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
          const done = (status) => {
            running.delete(child.pid)
            report(ctx.sessionID, id, args.description, status, out)
          }
          child.on("error", (e) => done(`could not start: ${e.message}`))
          child.on("close", (code, sig) => done(sig ? `killed by ${sig}` : `exited ${code}`))
          return `started bash_bg ${id} (pid ${child.pid}); you'll get a message when it exits`
        },
      }),
    },
  }
}

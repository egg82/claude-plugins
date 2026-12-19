// Runs packs' Claude Code hook scripts for another harness. The harness wrappers (pi.ts,
// opencode.js) translate their own events into the calls below; everything harness-neutral
// lives here, and the event/tool/field names live in map.json, which an installer can read too.
//
// What a hook sees is what Claude Code would send it: Claude-shaped JSON on stdin, Claude tool
// names, Claude field names, CLAUDE_PLUGIN_ROOT set to its pack. There is no transcript_path,
// because no other harness writes Claude's transcript; hooks treat its absence as "unknown".
//
// Fails OPEN, as Claude Code does: only exit 2 blocks. A hook that crashes, times out, or
// cannot be spawned is logged and ignored, so a broken hook never wedges a session.

import { spawn } from "node:child_process";
import { appendFileSync, existsSync, mkdirSync, readFileSync, readdirSync, statSync, truncateSync } from "node:fs";
import { homedir } from "node:os";
import { basename, dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
export const MAP = JSON.parse(readFileSync(join(HERE, "map.json"), "utf8"));
const TIMEOUT_MS = 60_000; // Claude Code's default; an entry's own `timeout` (seconds) wins

const LOG_MAX = 1 << 20;
export const logDir = () => join(process.env.XDG_STATE_HOME || join(homedir(), ".local", "state"), "agent-hooks");

/**
 * Append one logfmt line (`ts=... k=v ...`). Names, ids, outcomes and durations only: never command
 * text, tool output or hook stderr, any of which can hold a secret.
 */
export function log(fields) {
  const line = Object.entries({ ts: new Date().toISOString(), ...fields })
    .filter(([, v]) => v !== undefined && v !== null && v !== "")
    .map(([k, v]) => {
      const s = String(v);
      return `${k}=${/[\s"=]/.test(s) ? JSON.stringify(s) : s}`;
    })
    .join(" ");
  try {
    const dir = logDir();
    const file = join(dir, "adapter.log");
    mkdirSync(dir, { recursive: true });
    if (existsSync(file) && statSync(file).size > LOG_MAX) truncateSync(file, 0);
    appendFileSync(file, `${line}\n`);
  } catch {
    // nowhere left to report it
  }
}

/** The fields that say which hook ran on what: event, harness, pack, hook script, tool. */
function who(hook, payload, harness) {
  const script = hook.command.match(/([\w.-]+)\.(?:sh|py|mjs|js|ts)\b/g);
  return {
    event: payload.hook_event_name,
    harness,
    pack: basename(hook.root),
    hook: script ? script[script.length - 1].replace(/\.\w+$/, "") : "inline",
    tool: payload.tool_name,
    session: payload.session_id,
  };
}

/** Pack directories: AGENT_HOOK_PACKS (":"-separated; set but empty = none), else every pack here. */
export function packDirs(env = process.env) {
  if (env.AGENT_HOOK_PACKS !== undefined) return env.AGENT_HOOK_PACKS.split(":").filter(Boolean);
  const plugins = join(HERE, "..", "..", "plugins");
  try {
    return readdirSync(plugins).map((p) => join(plugins, p));
  } catch {
    return [];
  }
}

/** [{root, event, matcher, command}] for every hook entry on an event this adapter supports. */
export function loadHooks(dirs = packDirs()) {
  const out = [];
  for (const root of dirs) {
    const file = join(root, "hooks", "hooks.json");
    if (!existsSync(file)) continue;
    let spec;
    try {
      spec = JSON.parse(readFileSync(file, "utf8"));
    } catch (e) {
      log({ event: "load", file, outcome: "skipped", error: e.name });
      continue;
    }
    for (const [event, groups] of Object.entries(spec.hooks || {})) {
      if (!MAP.events[event]) continue;
      for (const g of groups) {
        for (const h of g.hooks || []) {
          if (h.type !== "command" && !h.command) continue;
          out.push({ root, event, matcher: g.matcher || "", command: h.command, timeout: h.timeout, harnesses: h.harnesses });
        }
      }
    }
  }
  return out;
}

/**
 * Whether hook entry `h` runs for this call. An entry may carry `"harnesses": [...]` (Claude Code
 * ignores the key) to say where it is meaningful; absent means everywhere. An installer can read
 * the same key to decide which packs to offer.
 */
export function applies(h, event, harness, toolName) {
  if (h.event !== event) return false;
  if (Array.isArray(h.harnesses) && !h.harnesses.includes(harness)) return false;
  return matches(h.matcher, toolName);
}

export function matches(matcher, toolName) {
  if (!matcher || matcher === "*") return true;
  try {
    return new RegExp(`^(?:${matcher})$`).test(toolName);
  } catch {
    return false;
  }
}

function renameFields(value, names) {
  if (Array.isArray(value)) return value.map((v) => renameFields(v, names));
  if (!value || typeof value !== "object") return value;
  return Object.fromEntries(Object.entries(value).map(([k, v]) => [names[k] || k, renameFields(v, names)]));
}

/** The harness's tool call as Claude would have named it: {toolName, toolInput}. */
export function claudeTool(harness, tool, args) {
  let toolName = MAP.tools[harness]?.[tool] || tool;
  let toolInput = renameFields(args || {}, MAP.fields[harness] || {});
  // pi's edit takes a list of replacements; Claude splits that into Edit (one) and MultiEdit (many).
  if (toolName === "Edit" && Array.isArray(toolInput.edits)) {
    const { edits, ...rest } = toolInput;
    if (edits.length === 1) toolInput = { ...rest, ...edits[0] };
    else toolName = "MultiEdit";
  }
  return { toolName, toolInput };
}

/** Claude's tool_response shape for the tools a PostToolUse hook may rewrite. */
function claudeResponse(toolName, toolInput, text) {
  if (toolName === "Bash") return { stdout: text, stderr: "", interrupted: false, isImage: false };
  if (toolName === "Read") return { type: "text", file: { filePath: toolInput.file_path || "", content: text } };
  return text;
}

function responseText(toolName, resp) {
  if (typeof resp === "string") return resp;
  if (toolName === "Bash" && resp && typeof resp.stdout === "string") {
    return resp.stderr ? `${resp.stdout}\n${resp.stderr}` : resp.stdout;
  }
  if (toolName === "Read" && typeof resp?.file?.content === "string") return resp.file.content;
  return undefined;
}

function run(hook, payload, harness) {
  return new Promise((resolve) => {
    let child;
    try {
      child = spawn("sh", ["-c", hook.command], {
        cwd: payload.cwd || process.cwd(),
        env: { ...process.env, CLAUDE_PLUGIN_ROOT: hook.root, AGENT_HARNESS: harness },
        stdio: ["pipe", "pipe", "pipe"],
      });
    } catch (e) {
      log({ ...who(hook, payload, harness), outcome: "error", error: e.code || e.name });
      return resolve({ code: null, stdout: "", stderr: "" });
    }
    const started = Date.now();
    let stdout = "";
    let stderr = "";
    let timedOut = false;
    const timer = setTimeout(() => {
      timedOut = true;
      child.kill("SIGKILL");
    }, hook.timeout ? hook.timeout * 1000 : TIMEOUT_MS);
    child.stdout.on("data", (d) => (stdout += d));
    child.stderr.on("data", (d) => (stderr += d));
    child.on("error", (e) => log({ ...who(hook, payload, harness), outcome: "error", error: e.code || e.name }));
    child.on("close", (code) => {
      clearTimeout(timer);
      // Every outcome except a plain allow gets a line: a block is what someone looks for later.
      const outcome = timedOut ? "timeout"
        : code === 2 ? (payload.hook_event_name === "PreToolUse" ? "block" : "feedback")
        : code !== 0 ? "error" : undefined;
      if (outcome) log({ ...who(hook, payload, harness), outcome, exit: code, duration_ms: Date.now() - started });
      resolve({ code, stdout, stderr, started });
    });
    child.stdin.on("error", () => {}); // a hook that exits without reading stdin
    child.stdin.end(JSON.stringify(payload));
  });
}

/**
 * PreToolUse. Returns {block: reason} when a hook exits 2, else {}.
 * `ctx` is {harness, tool, args, sessionId, cwd}: the harness's own names and values.
 */
export async function preToolUse(ctx, hooks = loadHooks()) {
  const { toolName, toolInput } = claudeTool(ctx.harness, ctx.tool, ctx.args);
  const payload = {
    hook_event_name: "PreToolUse",
    session_id: ctx.sessionId || "",
    cwd: ctx.cwd || process.cwd(),
    tool_name: toolName,
    tool_input: toolInput,
  };
  for (const h of hooks) {
    if (!applies(h, "PreToolUse", ctx.harness, toolName)) continue;
    const r = await run(h, payload, ctx.harness);
    if (r.code === 2) return { block: r.stderr.trim() || `blocked by ${h.command}` };
  }
  return {};
}

/**
 * A function applying, to any string or nested object, every replacement that turned `before`
 * into `after`, so copies of a tool's output the harness keeps elsewhere (previews, UI text) get
 * the same redaction. Works line by line, keeping only the part of each line that changed, so a
 * copy cut off mid-line is still scrubbed as long as the changed part itself survived the cut.
 */
export function scrubber(before, after) {
  const a = before.split("\n");
  const b = after.split("\n");
  const pairs = [];
  for (let i = 0; i < a.length && i < b.length; i++) {
    if (a[i] === b[i]) continue;
    let p = 0;
    while (p < a[i].length && p < b[i].length && a[i][p] === b[i][p]) p++;
    let s = 0;
    while (s < a[i].length - p && s < b[i].length - p && a[i][a[i].length - 1 - s] === b[i][b[i].length - 1 - s]) s++;
    const old = a[i].slice(p, a[i].length - s);
    if (old.trim()) pairs.push([old, b[i].slice(p, b[i].length - s)]);
  }
  const scrub = (v) => {
    if (typeof v === "string") return pairs.reduce((t, [o, n]) => t.split(o).join(n), v);
    if (Array.isArray(v)) return v.map(scrub);
    if (v && typeof v === "object") return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, scrub(x)]));
    return v;
  };
  return scrub;
}

/**
 * PostToolUse. `ctx` adds `output`, the tool's text as the model would see it. Returns
 * {output} when a hook replaced it (Claude's hookSpecificOutput.updatedToolOutput) or fed back
 * a message (exit 2: stderr is appended, as Claude Code shows it to the model), else {}.
 */
export async function postToolUse(ctx, hooks = loadHooks()) {
  const { toolName, toolInput } = claudeTool(ctx.harness, ctx.tool, ctx.args);
  let text = ctx.output;
  let changed = false;
  for (const h of hooks) {
    if (!applies(h, "PostToolUse", ctx.harness, toolName)) continue;
    const payload = {
      hook_event_name: "PostToolUse",
      session_id: ctx.sessionId || "",
      cwd: ctx.cwd || process.cwd(),
      tool_name: toolName,
      tool_input: toolInput,
      tool_response: claudeResponse(toolName, toolInput, text),
    };
    const r = await run(h, payload, ctx.harness);
    if (r.code === 0 && r.stdout.trim()) {
      try {
        const updated = JSON.parse(r.stdout).hookSpecificOutput?.updatedToolOutput;
        const next = updated === undefined ? undefined : responseText(toolName, updated);
        if (next !== undefined) {
          text = next;
          changed = true;
          log({ ...who(h, payload, ctx.harness), outcome: "replace", duration_ms: Date.now() - r.started });
        }
      } catch {
        log({ ...who(h, payload, ctx.harness), outcome: "error", error: "unparseable_stdout" });
      }
    } else if (r.code === 2 && r.stderr.trim()) {
      text = `${text}\n\n${r.stderr.trim()}`;
      changed = true;
    }
  }
  return changed ? { output: text } : {};
}

/**
 * UserPromptSubmit. `ctx` is {harness, prompt, sessionId, cwd, contextTokens}. There is no
 * transcript, so the payload carries `context_tokens`, the harness's own count of the context
 * the next call will send (not a Claude Code field; hooks that want the size read it first).
 * Returns {context, notice}: text for the model (plain stdout, or
 * hookSpecificOutput.additionalContext) and text for the person (systemMessage). Exit 2 cannot
 * hold the prompt back here; its stderr goes to the model, so the hook's objection still lands.
 */
export async function userPromptSubmit(ctx, hooks = loadHooks()) {
  const payload = {
    hook_event_name: "UserPromptSubmit",
    session_id: ctx.sessionId || "",
    cwd: ctx.cwd || process.cwd(),
    prompt: ctx.prompt || "",
  };
  if (Number.isFinite(ctx.contextTokens)) payload.context_tokens = Math.round(ctx.contextTokens);
  const context = [];
  const notice = [];
  for (const h of hooks) {
    if (!applies(h, "UserPromptSubmit", ctx.harness, "")) continue;
    const r = await run(h, payload, ctx.harness);
    if (r.code === 2) {
      if (r.stderr.trim()) context.push(r.stderr.trim());
      continue;
    }
    if (r.code !== 0) continue;
    const out = r.stdout.trim();
    if (!out) continue;
    let parsed;
    try {
      parsed = JSON.parse(out);
    } catch {
      context.push(out); // plain stdout is context for the model, as in Claude Code
      continue;
    }
    if (!parsed || typeof parsed !== "object") {
      context.push(out);
      continue;
    }
    const add = parsed.hookSpecificOutput?.additionalContext;
    if (typeof add === "string" && add.trim()) context.push(add.trim());
    if (typeof parsed.systemMessage === "string" && parsed.systemMessage.trim()) notice.push(parsed.systemMessage.trim());
  }
  return { context: context.join("\n"), notice: notice.join("\n") };
}

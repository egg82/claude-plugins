/**
 * claude-hooks for OpenCode: runs packs' Claude Code hook scripts on OpenCode's tool events.
 * Install by symlink into OpenCode's plugin/ folder, not a copy: it imports core.mjs and
 * map.json from beside its real path. Which packs: AGENT_HOOK_PACKS, see core.mjs.
 */
import { loadHooks, log, postToolUse, preToolUse, scrubber, userPromptSubmit } from "./core.mjs"

/** Tokens the next call will send: the last assistant reply's input plus cache, as Claude counts it. */
async function contextTokens(client, sessionID) {
  const res = await client.session.messages({ path: { id: sessionID } })
  const msgs = Array.isArray(res?.data) ? res.data : []
  for (let i = msgs.length - 1; i >= 0; i--) {
    const t = msgs[i]?.info?.role === "assistant" ? msgs[i].info.tokens : undefined
    if (!t) continue
    const n = (t.input || 0) + (t.cache?.read || 0) + (t.cache?.write || 0)
    if (n > 0) return n
  }
  return undefined
}

export const ClaudeHooks = async ({ directory, client }) => {
  const hooks = loadHooks()
  if (hooks.length === 0) return {}

  return {
    // The hooks' text joins the person's message as a synthetic part the model reads; their
    // systemMessage becomes a toast.
    "chat.message": async (input, output) => {
      try {
        let tokens
        try {
          tokens = await contextTokens(client, input.sessionID)
        } catch {
          tokens = undefined // unknown size: hooks treat a missing count as "unknown"
        }
        const prompt = (output.parts || []).filter((p) => p.type === "text" && !p.synthetic).map((p) => p.text).join("\n")
        const r = await userPromptSubmit({ harness: "opencode", prompt, sessionId: input.sessionID, cwd: directory, contextTokens: tokens }, hooks)
        if (r.context) {
          // A part needs an id; deriving it from the prompt's own keeps it sorting right after it.
          const first = output.parts?.[0] || {}
          const id = first.id ? `${first.id}-hooks` : `prt_hooks${Date.now()}`
          output.parts.push({ id, sessionID: first.sessionID ?? input.sessionID, messageID: first.messageID ?? output.message?.id, type: "text", text: r.context, synthetic: true })
        }
        if (r.notice) await client.tui?.showToast?.({ body: { message: r.notice, variant: "info" } }).catch(() => {})
      } catch (e) {
        log({ event: "UserPromptSubmit", harness: "opencode", outcome: "adapter_error", error: e.name })
      }
    },
    // Throwing is how OpenCode blocks a tool call, so only a hook's exit 2 may throw; an adapter
    // failure is logged and the call proceeds.
    "tool.execute.before": async (input, output) => {
      let r = {}
      try {
        r = await preToolUse({ harness: "opencode", tool: input.tool, args: output.args, sessionId: input.sessionID, cwd: directory }, hooks)
      } catch (e) {
        log({ event: "PreToolUse", harness: "opencode", outcome: "adapter_error", error: e.name })
      }
      if (r.block) throw new Error(r.block)
    },
    "tool.execute.after": async (input, output) => {
      try {
        if (typeof output.output !== "string") return
        const r = await postToolUse({
          harness: "opencode",
          tool: input.tool,
          args: input.args,
          sessionId: input.sessionID,
          cwd: directory,
          output: output.output,
        }, hooks)
        if (r.output !== undefined) {
          // Tools keep more copies in metadata (bash: output, preview, display.text) and OpenCode
          // stores them in opencode.db; a redaction that left them would only hide the secret
          // from the model.
          if (output.metadata && typeof output.metadata === "object") {
            const scrub = scrubber(output.output, r.output)
            for (const k of Object.keys(output.metadata)) output.metadata[k] = scrub(output.metadata[k])
          }
          output.output = r.output
        }
      } catch (e) {
        log({ event: "PostToolUse", harness: "opencode", outcome: "adapter_error", error: e.name })
      }
    },
  }
}

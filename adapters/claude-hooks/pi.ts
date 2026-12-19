/**
 * claude-hooks for pi: runs packs' Claude Code hook scripts on pi's tool events.
 * Load it in place, from `extensions` in ~/.pi/agent/settings.json; it imports core.mjs and
 * map.json beside it. Which packs: AGENT_HOOK_PACKS, see core.mjs.
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
// @ts-ignore -- plain ES module shared with the OpenCode adapter
import { loadHooks, log, postToolUse, preToolUse, userPromptSubmit } from "./core.mjs";

export default function (pi: ExtensionAPI): void {
  const hooks = loadHooks();
  if (hooks.length === 0) return;

  // A throwing tool_call handler blocks the tool in pi, so every failure here is caught: the
  // adapter fails open like the hooks it runs.
  pi.on("tool_call", async (event, ctx) => {
    try {
      const r = await preToolUse(
        { harness: "pi", tool: event.toolName, args: event.input, sessionId: ctx.sessionManager.getSessionId(), cwd: ctx.cwd },
        hooks,
      );
      if (r.block) return { block: true, reason: r.block };
    } catch (e) {
      log({ event: "PreToolUse", harness: "pi", outcome: "adapter_error", error: (e as Error).name });
    }
    return undefined;
  });

  pi.on("tool_result", async (event, ctx) => {
    try {
      const texts = event.content.filter((c) => c.type === "text");
      if (texts.length === 0) return undefined;
      const r = await postToolUse(
        {
          harness: "pi",
          tool: event.toolName,
          args: event.input,
          sessionId: ctx.sessionManager.getSessionId(),
          cwd: ctx.cwd,
          output: texts.map((c) => (c as { text: string }).text).join("\n"),
        },
        hooks,
      );
      if (r.output !== undefined) {
        // structuredContent is left out on purpose: pi drops it when content is replaced, and
        // a redacted result must not keep an unredacted copy beside it.
        return { content: [...event.content.filter((c) => c.type !== "text"), { type: "text", text: r.output }] };
      }
    } catch (e) {
      log({ event: "PostToolUse", harness: "pi", outcome: "adapter_error", error: (e as Error).name });
    }
    return undefined;
  });

  // A prompt the person typed (not a run an extension started). The hooks' text reaches the model
  // as a hidden message in the session; their systemMessage is shown as a notice.
  pi.on("before_agent_start", async (event, ctx) => {
    if (event.messageType !== "user") return undefined;
    try {
      const r = await userPromptSubmit(
        {
          harness: "pi",
          prompt: event.prompt,
          sessionId: ctx.sessionManager.getSessionId(),
          cwd: ctx.cwd,
          contextTokens: ctx.getContextUsage()?.tokens ?? undefined,
        },
        hooks,
      );
      if (r.notice) ctx.ui.notify(r.notice, "info");
      if (r.context) return { message: { customType: "claude-hooks", content: r.context, display: false } };
    } catch (e) {
      log({ event: "UserPromptSubmit", harness: "pi", outcome: "adapter_error", error: (e as Error).name });
    }
    return undefined;
  });
}

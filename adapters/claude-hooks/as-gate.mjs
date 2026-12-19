// Test shim: acts like a Claude PreToolUse hook (Claude JSON on stdin, exit 2 + stderr = block)
// but routes the call through the adapter as $ADAPTER_HARNESS would deliver it, so an existing
// hook suite runs unchanged against the adapter:
//   printf '#!/bin/sh\nexec node %s\n' "$PWD/as-gate.mjs" > /tmp/gate; GATE=/tmp/gate bash test-gate.sh
import { readFileSync } from "node:fs";
import { MAP, preToolUse } from "./core.mjs";

const harness = process.env.ADAPTER_HARNESS || "opencode";
const d = JSON.parse(readFileSync(0, "utf8"));
// Claude name -> this harness's name, so the adapter's own mapping is what gets exercised.
const native = Object.entries(MAP.tools[harness]).find(([, claude]) => claude === d.tool_name)?.[0];
if (!native) process.exit(0); // no such tool in this harness: nothing to gate
const args = harness === "pi" ? { command: d.tool_input.command } : { command: d.tool_input.command, description: "" };
const r = await preToolUse({ harness, tool: native, args, sessionId: "as-gate", cwd: process.cwd() });
if (r.block) {
  process.stderr.write(r.block);
  process.exit(2);
}

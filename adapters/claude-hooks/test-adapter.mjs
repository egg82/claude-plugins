// Adapter tests against the real hook scripts in this checkout: `node --test adapters/claude-hooks/test-adapter.mjs`.
// The bash-footgun-gate regression suite runs through the adapter separately; see docs/harnesses.md.
import assert from "node:assert/strict";
import { createHash, randomBytes } from "node:crypto";
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { claudeTool, loadHooks, logDir, packDirs, postToolUse, preToolUse, scrubber, userPromptSubmit } from "./core.mjs";

const PLUGINS = join(dirname(fileURLToPath(import.meta.url)), "..", "..", "plugins");
const pack = (...names) => loadHooks(names.map((n) => join(PLUGINS, n)));
const FOOTGUN = "for f in $(ls *.log); do tail -1 $f; done";
// Fixed, not random: gitleaks' generic-api-key rule skips ~2% of random strings (no digit, or an
// allowlisted word inside), so a random one would fail now and then. Derived at runtime so the repo holds no literal.
const fake = (n, label) => createHash("sha256").update(`adapter-test ${label}`).digest("base64url").slice(0, n);
const SECRET = fake(40, "secret");
const AWS_CREDS = `aws_access_key_id = AKIA${fake(16, "key-id").toUpperCase()}\naws_secret_access_key = ${SECRET}\n`;
process.env.XDG_STATE_HOME = mkdtempSync(join(tmpdir(), "adapter-state-")); // keep the real log clean
const logLines = () => {
  try {
    return readFileSync(join(logDir(), "adapter.log"), "utf8").trim().split("\n");
  } catch {
    return [];
  }
};

test("a block and a redaction each log one logfmt line, without command or output text", async () => {
  const before = logLines().length;
  await preToolUse({ harness: "pi", tool: "bash", args: { command: FOOTGUN }, sessionId: "s1" }, pack("shell-safety"));
  await postToolUse({ harness: "opencode", tool: "bash", args: { command: "cat creds" }, sessionId: "s2", output: AWS_CREDS }, pack("secret-guard"));
  const added = logLines().slice(before);
  assert.equal(added.length, 2);
  assert.match(added[0], /^ts=\S+ event=PreToolUse harness=pi pack=shell-safety hook=bash-footgun-gate tool=Bash session=s1 outcome=block exit=2 duration_ms=\d+$/);
  assert.match(added[1], /^ts=\S+ event=PostToolUse harness=opencode pack=secret-guard hook=secret-redact tool=Bash session=s2 outcome=replace duration_ms=\d+$/);
  const all = added.join("\n");
  assert.ok(!all.includes(SECRET) && !all.includes("$(ls") && !all.includes("cat creds"));
});

test("AGENT_HOOK_PACKS: unset is every pack, empty is none, a list is exactly those", () => {
  assert.ok(packDirs({}).length > 5);
  assert.deepEqual(packDirs({ AGENT_HOOK_PACKS: "" }), []);
  assert.deepEqual(loadHooks(packDirs({ AGENT_HOOK_PACKS: "" })), []);
  assert.deepEqual(packDirs({ AGENT_HOOK_PACKS: "/a::/b" }), ["/a", "/b"]);
});

test("only events map.json names load: no Stop, SessionStart or SubagentStop", () => {
  const events = new Set(pack("shell-safety", "delegation", "memory-discipline", "continuity").map((h) => h.event));
  assert.deepEqual([...events].sort(), ["PostToolUse", "PreToolUse", "UserPromptSubmit"]);
});

for (const harness of ["opencode", "pi"]) {
  test(`${harness}: prompt-clock gets the context size and asks for a handoff past 450k`, async () => {
    const home = process.env.HOME;
    process.env.HOME = mkdtempSync(join(tmpdir(), "adapter-home-")); // prompt-clock keeps per-session state there
    try {
      const sid = `t-${harness}-${randomBytes(4).toString("hex")}`;
      const small = await userPromptSubmit({ harness, prompt: "hi", sessionId: sid, contextTokens: 40_000 }, pack("continuity"));
      assert.match(small.context, /^\[clock\]/);
      assert.equal(small.notice, "");
      const big = await userPromptSubmit({ harness, prompt: "hi", sessionId: sid, contextTokens: 500_000 }, pack("continuity"));
      assert.match(big.context, /HANDOFF-/);
      assert.match(big.notice, /500k/);
      const unknown = await userPromptSubmit({ harness, prompt: "hi", sessionId: `${sid}-u` }, pack("continuity"));
      assert.match(unknown.context, /^\[clock\]/);
    } finally {
      process.env.HOME = home;
    }
  });
}

for (const harness of ["opencode", "pi"]) {
  test(`${harness}: bash-footgun-gate blocks a footgun and allows a plain command`, async () => {
    const hooks = pack("shell-safety");
    const bad = await preToolUse({ harness, tool: "bash", args: { command: FOOTGUN }, sessionId: "t" }, hooks);
    assert.match(bad.block, /bash-footgun-gate/);
    const ok = await preToolUse({ harness, tool: "bash", args: { command: "ls -la" }, sessionId: "t" }, hooks);
    assert.deepEqual(ok, {});
  });

  test(`${harness}: bash_bg (adapters/${harness === "pi" ? "pi-bg.ts" : "opencode-bg.js"}) is gated like bash`, async () => {
    const bad = await preToolUse({ harness, tool: "bash_bg", args: { command: FOOTGUN }, sessionId: "t" }, pack("shell-safety"));
    assert.match(bad.block, /bash-footgun-gate/);
  });

  test(`${harness}: script-lint feeds findings back after a script write`, async () => {
    const dir = mkdtempSync(join(tmpdir(), "adapter-"));
    const file = join(dir, "x.sh");
    writeFileSync(file, `#!/usr/bin/env bash\n${FOOTGUN}\n`);
    const key = harness === "pi" ? "path" : "filePath";
    const r = await postToolUse(
      { harness, tool: "write", args: { [key]: file, content: "" }, sessionId: "t", output: "Wrote file" },
      pack("shell-safety"),
    );
    assert.match(r.output, /^Wrote file\n\n/);
    assert.match(r.output, /word-splits|\$\(ls/);
  });

  test(`${harness}: secret-redact replaces a credential in bash output`, async () => {
    const r = await postToolUse({ harness, tool: "bash", args: { command: "cat creds" }, sessionId: "t", output: AWS_CREDS }, pack("secret-guard"));
    assert.ok(r.output, "expected a replacement (is gitleaks installed?)");
    assert.ok(!r.output.includes(SECRET));
    assert.match(r.output, /REDACTED/);
  });

  test(`${harness}: secret-redact leaves clean output alone`, async () => {
    const r = await postToolUse({ harness, tool: "bash", args: { command: "ls" }, sessionId: "t", output: "a\nb\n" }, pack("secret-guard"));
    assert.deepEqual(r, {});
  });

  test(`${harness}: memory-write-gate is marked claude-code and never runs here`, async () => {
    const hooks = pack("memory-discipline");
    assert.ok(hooks.some((h) => h.harnesses?.includes("claude-code")), "the marker was read");
    const key = harness === "pi" ? "path" : "filePath";
    // Unmarked, the gate refuses this write (no frontmatter on a Claude memory path).
    const mem = await preToolUse({ harness, tool: "write", args: { [key]: "/x/.claude/memory/n.md", content: "hi" } }, hooks);
    assert.deepEqual(mem, {});
  });
}

test("scrubber carries a redaction into other copies, including one cut mid-line", () => {
  const before = "id = AKIA1234\nkey = s3cr3tVALUEs3cr3tVALUE\nend";
  const after = "id = AKIA1234\nkey = <REDACTED aws len=22>\nend\n[secret-redact] 1 removed";
  const scrub = scrubber(before, after);
  const meta = { output: before, preview: "key = s3cr3tVALUEs3cr3tVALUE\ne", display: { text: before }, n: 3 };
  const out = scrub(meta);
  assert.ok(!JSON.stringify(out).includes("s3cr3tVALUE"));
  assert.equal(out.preview, "key = <REDACTED aws len=22>\ne");
  assert.equal(out.n, 3);
});

test("a hook on Agent never fires outside Claude Code", async () => {
  const r = await preToolUse({ harness: "opencode", tool: "task", args: { prompt: "x" } }, pack("delegation"));
  assert.deepEqual(r, {});
});

test("search-craft-gate stays silent without a transcript", async () => {
  const r = await preToolUse({ harness: "opencode", tool: "websearch", args: { query: "x" }, sessionId: "t" }, pack("research"));
  assert.deepEqual(r, {});
});

test("pi edit maps to Edit for one replacement and MultiEdit for several", () => {
  const one = claudeTool("pi", "edit", { path: "/f", edits: [{ oldText: "a", newText: "b" }] });
  assert.deepEqual(one, { toolName: "Edit", toolInput: { file_path: "/f", old_string: "a", new_string: "b" } });
  const many = claudeTool("pi", "edit", { path: "/f", edits: [{ oldText: "a", newText: "b" }, { oldText: "c", newText: "d" }] });
  assert.equal(many.toolName, "MultiEdit");
  assert.deepEqual(many.toolInput.edits[1], { old_string: "c", new_string: "d" });
});

test("a hook that crashes or exits 1 fails open", async () => {
  const root = mkdtempSync(join(tmpdir(), "adapter-pack-"));
  mkdirSync(join(root, "hooks"));
  const spec = { hooks: { PreToolUse: [{ matcher: "Bash", hooks: [{ type: "command", command: "exit 1" }, { type: "command", command: "/nonexistent" }] }] } };
  writeFileSync(join(root, "hooks", "hooks.json"), JSON.stringify(spec));
  const r = await preToolUse({ harness: "pi", tool: "bash", args: { command: "ls" } }, loadHooks([root]));
  assert.deepEqual(r, {});
});

test("CLAUDE_PLUGIN_ROOT and AGENT_HARNESS reach the hook", async () => {
  const root = mkdtempSync(join(tmpdir(), "adapter-pack-"));
  mkdirSync(join(root, "hooks"));
  const cmd = 'echo "$CLAUDE_PLUGIN_ROOT|$AGENT_HARNESS" >&2; exit 2';
  writeFileSync(join(root, "hooks", "hooks.json"), JSON.stringify({ hooks: { PreToolUse: [{ matcher: "*", hooks: [{ type: "command", command: cmd }] }] } }));
  const r = await preToolUse({ harness: "opencode", tool: "bash", args: { command: "ls" } }, loadHooks([root]));
  assert.equal(r.block, `${root}|opencode`);
});

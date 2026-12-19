// The OpenCode worker plugin's config hook: spawn depth and the `task` grant. `node --test adapters/test-opencode-worker.mjs`.
// The end-to-end behaviour (a depth-2 subagent refused by OpenCode itself) was checked against
// opencode 1.19.6; this pins the config the plugin hands OpenCode.
import assert from "node:assert/strict";
import { test } from "node:test";

let n = 0;
async function configFor(env, cfg = {}) {
  const saved = { ...process.env };
  for (const [k, v] of Object.entries(env)) v === undefined ? delete process.env[k] : (process.env[k] = v);
  try {
    // The plugin reads its environment at load, so load a fresh copy each time.
    const { Worker } = await import(`./opencode-worker.js?case=${n++}`);
    await (await Worker({})).config(cfg);
    return cfg;
  } finally {
    process.env = saved;
  }
}

test("subagent_depth follows CLAUDE_MAX_SPAWN_DEPTH; unset or unparsable is 2", async () => {
  for (const [value, want] of [[undefined, 2], ["", 2], ["abc", 2], ["-1", 2], ["2x", 2], ["0", 0], ["1", 1], ["3", 3]]) {
    const cfg = await configFor({ CLAUDE_MAX_SPAWN_DEPTH: value, AGENT_TASK_MODELS: undefined });
    assert.equal(cfg.subagent_depth, want, `CLAUDE_MAX_SPAWN_DEPTH=${JSON.stringify(value)}`);
  }
});

test("a subagent_depth in the user's config wins", async () => {
  const cfg = await configFor({ CLAUDE_MAX_SPAWN_DEPTH: "2" }, { subagent_depth: 5 });
  assert.equal(cfg.subagent_depth, 5);
});

test("general and every worker get task, unless the user's config already decided", async () => {
  const cfg = await configFor(
    { AGENT_TASK_MODELS: JSON.stringify([{ model: "p/m", name: "M", use: "u" }]) },
    { agent: { general: { permission: { task: "deny" } }, "worker-m": { permission: "ask" } } },
  );
  assert.equal(cfg.agent.worker.permission.task, "allow");
  assert.equal(cfg.agent.general.permission.task, "deny");
  assert.equal(cfg.agent["worker-m"].permission, "ask");
  const fresh = await configFor({ AGENT_TASK_MODELS: JSON.stringify([{ model: "p/m", name: "M", use: "u" }]) });
  assert.equal(fresh.agent.general.permission.task, "allow");
  assert.equal(fresh.agent["worker-m"].permission.task, "allow");
  assert.equal(fresh.agent["worker-m"].model, "p/m");
});

import test from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, realpathSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import plugin from "./index.ts";

// A private ledger directory, so that no test writes to the default one.
const ledgerDir = () => mkdtempSync(join(tmpdir(), "pcm-ledger-"));

async function exercise(options, ids) {
  const entries = ids.map((id) => ({ id }));
  const initial = entries.slice();
  const clonedOptions = structuredClone(options);

  const callbacks = [];
  const tool = { transform: async (fn) => callbacks.push(fn) };
  const permission = { hook: async (name, fn) => {} };

  await plugin.setup({
    options,
    permission,
    tool: { ...tool, hook: async () => {} },
    session: { hook: async () => {} },
  });
  assert.equal(callbacks.length, 1);

  const editor = {
    list: () => entries,
    remove: (id) => {
      const index = entries.findIndex((e) => e.id === id);
      assert.ok(index >= 0);
      entries.splice(index, 1);
    },
  };

  await callbacks[0](editor);
  const firstSlice = entries.slice();
  await callbacks[0](editor);

  assert.deepStrictEqual(entries, firstSlice);
  assert.deepStrictEqual(options, clonedOptions);
  assert(firstSlice.every((entry) => initial.includes(entry)));
  return entries.map((e) => e.id);
}

test("read and edit survive in registry order while unrelated tools are removed", async () => {
  const expectedIds = ["read", "edit"];
  assert.deepEqual(
    await exercise({ tools: ["edit", "read"] }, [
      "write",
      "execute",
      "read",
      "shell",
      "opencode_worktree_remove",
      "future",
      "edit",
    ]),
    expectedIds,
  );
});

test("tools with repeated and absent entries", async () => {
  assert.deepEqual(
    await exercise({ tools: ["write", "shell", "shell"] }, [
      "read",
      "write",
      "edit",
      "shell",
      "execute",
    ]),
    ["write", "shell"],
  );
});

test("empty results for various invalid options", async () => {
  const emptyTests = [
    {},
    { tools: [] },
    { tools: null },
    { tools: "read" },
    { tools: ["read", "unknown"] },
    { tools: ["read", 123] },
    { tools: ["READ", "edit"] },
    { tools: ["read ", "edit"] },
  ];

  for (const options of emptyTests) {
    assert.deepEqual(await exercise(options, ["read", "write", "edit", "shell", "execute"]), []);
  }
});

test("tools with write only", async () => {
  assert.deepEqual(await exercise({ tools: ["write"] }, ["read", "edit", "write"]), ["write"]);
});

test("tools with write only and no write in registry", async () => {
  assert.deepEqual(await exercise({ tools: ["write"] }, ["read"]), []);
});

test("edit permission hook validation", async () => {
  const callbacks = [];
  const options = { tools: ["write"] };
  const tool = { transform: async (fn) => callbacks.push(fn) };

  let capturedHook;
  const permission = {
    hook: async (name, fn) => {
      if (name === "evaluate") {
        capturedHook = fn;
      }
    },
  };

  await plugin.setup({ options, tool, permission });

  const evaluate = async (sessionID, action, effect) => {
    const event = { sessionID, action, effect };
    await capturedHook(event);
    return event;
  };

  let result = await evaluate("A", "edit", "allow");
  assert.strictEqual(result.effect, "allow");

  result = await evaluate("A", "edit", "allow");
  assert.strictEqual(result.effect, "deny");
  assert.strictEqual(result.message, "PCM single-change limit reached");

  result = await evaluate("A", "edit", "ask");
  assert.strictEqual(result.effect, "deny");

  result = await evaluate("B", "edit", "ask");
  assert.strictEqual(result.effect, "ask");

  result = await evaluate("B", "edit", "allow");
  assert.strictEqual(result.effect, "deny");
  assert.strictEqual(result.message, "PCM single-change limit reached");

  result = await evaluate("A", "read", "allow");
  assert.strictEqual(result.effect, "allow");
});

async function setupPair(first, second) {
  let after, context;
  const checks = [];

  await plugin.setup({
    options: {
      tools: [first, second],
    },
    tool: {
      async transform() {},
      hook: async (name, fn) => {
        assert.equal(name, "execute.after");
        after = fn;
      },
    },
    session: {
      hook: async (name, fn) => {
        assert.ok(["context", "experimental.idle"].includes(name));
        if (name === "context") context = fn;
      },
    },
    permission: {
      hook: async (name, fn) => {
        assert.equal(name, "evaluate");
        checks.push(fn);
      },
    },
  });

  assert.equal(checks.length, 2);

  async function visible(sessionID, messages = []) {
    const tools = { read: {}, edit: {}, write: {}, shell: {} };
    await context({ sessionID, tools, messages });
    return Object.keys(tools);
  }

  async function decide(sessionID, tool) {
    const event = {
      sessionID,
      action: tool === "write" ? "edit" : tool,
      effect: "allow",
    };

    for (const check of checks) {
      await check(event);
    }

    return event.effect;
  }

  return { after, visible, decide };
}

test("session A lifecycle", async () => {
  for (const [first, second] of [
    ["read", "edit"],
    ["write", "read"],
  ]) {
    const { after, visible, decide } = await setupPair(first, second);
    assert.deepEqual(await visible("A"), [first]);
    assert.equal(await decide("A", second), "deny");
    await after({ sessionID: "A", tool: first, status: "error" });
    assert.deepEqual(await visible("A"), [first]);
    assert.equal(await decide("A", first), "allow");
    await after({ sessionID: "A", tool: first, status: "completed" });
    assert.equal(await decide("A", second), "deny");
    assert.deepEqual(await visible("A"), [second]);
    assert.deepEqual(await visible("B"), [first]);
    assert.equal(await decide("A", second), "allow");
    await after({ sessionID: "A", tool: second, status: "completed" });
    assert.deepEqual(await visible("A"), []);
    assert.equal(await decide("A", first), "deny");
    assert.equal(await decide("A", second), "deny");
  }
});

async function setupShell(options) {
  let context, idle;
  const checks = [];

  await plugin.setup({
    options,
    tool: {
      async transform() {},
    },
    session: {
      hook: async (name, fn) => {
        assert.ok(["context", "experimental.idle"].includes(name));
        if (name === "context") context = fn;
        else idle = fn;
      },
    },
    permission: {
      hook: async (name, fn) => {
        assert.equal(name, "evaluate");
        checks.push(fn);
      },
    },
  });

  const limited = options.singleShell === true && options.tools?.length === 1 && options.tools[0] === "shell";
  assert.equal(checks.length, limited ? 2 : 1);

  async function visible(sessionID, messages = []) {
    const tools = { read: {}, edit: {}, write: {}, shell: {} };
    const system = [];
    await context({ sessionID, tools, system, messages });

    if (tools.shell !== undefined) {
      assert.equal(system.length, 0);
    } else {
      assert.equal(system.length, 1);
      assert.match(system[0].text, /command output/);
    }

    return Object.keys(tools);
  }

  async function decide(sessionID, effect) {
    const event = {
      sessionID,
      action: "shell",
      effect,
    };

    for (const check of checks) {
      await check(event);
    }

    return event.effect;
  }

  return { visible, decide, forget: (sessionID) => idle({ sessionID, background: [] }) };
}

test("singleShell limit", async () => {
  const { visible, decide } = await setupShell({ tools: ["shell"], singleShell: true });
  assert.equal(await decide("A", "deny"), "deny");
  assert.equal(await decide("A", "allow"), "allow");
  assert.equal(await decide("A", "allow"), "deny");
  assert.deepEqual(await visible("A"), []);
  assert.deepEqual(await visible("B"), ["shell"]);
  assert.equal(await decide("B", "ask"), "ask");
  assert.equal(await decide("B", "allow"), "deny");

  for (const options of [
    { tools: ["shell"] },
    { tools: ["shell"], singleShell: false },
    { tools: ["shell"], singleShell: "true" },
    { tools: ["shell", "edit"], singleShell: true },
  ]) {
    const { decide } = await setupShell(options);
    assert.equal(await decide("A", "allow"), "allow");
    assert.equal(await decide("A", "allow"), "allow");
  }
});

const call = (name) => ({ role: "assistant", content: [{ type: "tool-call", name, id: name }] });
const result = (name, type = "text") => ({ role: "tool", content: [{ type: "tool-result", name, id: name, result: { type, value: "x" } }] });
const prompt = { role: "user", content: [{ type: "text", text: "Run it." }] };

test("singleShell keeps the limit after a restart, a continued session or a fork", async () => {
  const history = [prompt, call("shell"), result("shell"), prompt];
  const { visible, decide } = await setupShell({ tools: ["shell"], singleShell: true });
  assert.deepEqual(await visible("A", history), []);
  assert.equal(await decide("A", "allow"), "deny");
  assert.deepEqual(await visible("B", [prompt]), ["shell"]);
});

test("a denied or unavailable shell call in the history does not use the slot", async () => {
  const { visible, decide } = await setupShell({ tools: ["shell"], singleShell: true });
  assert.deepEqual(await visible("A", [prompt, call("shell"), result("shell", "error")]), ["shell"]);
  assert.equal(await decide("A", "allow"), "allow");
});

test("an idle session is forgotten and rebuilt from its history", async () => {
  const { visible, decide, forget } = await setupShell({ tools: ["shell"], singleShell: true });
  assert.equal(await decide("A", "allow"), "allow");
  await forget("A");
  assert.deepEqual(await visible("A", [prompt, call("shell"), result("shell")]), []);
  assert.equal(await decide("A", "allow"), "deny");
});

test("paired tools resume in order from the history after a restart", async () => {
  for (const [first, second] of [["read", "edit"], ["write", "read"]]) {
    const done = [prompt, call(first), result(first)];
    let pair = await setupPair(first, second);
    assert.deepEqual(await pair.visible("A", done), [second]);
    assert.equal(await pair.decide("A", first), "deny");
    assert.equal(await pair.decide("A", second), "allow");
    pair = await setupPair(first, second);
    assert.deepEqual(await pair.visible("A", [...done, call(second), result(second)]), []);
    pair = await setupPair(first, second);
    assert.deepEqual(await pair.visible("A", [prompt, call(second), result(second)]), [first]);
  }
});

test("the single-change limit is rebuilt from the history", async () => {
  const checks = [];
  let context;
  await plugin.setup({
    options: { tools: ["edit"] },
    tool: { transform: async () => {} },
    permission: { hook: async (name, fn) => checks.push(fn) },
    session: { hook: async (name, fn) => { if (name === "context") context = fn; } },
  });
  await context({ sessionID: "A", tools: { edit: {} }, system: [], messages: [prompt, call("edit"), result("edit")] });
  const event = { sessionID: "A", action: "edit", effect: "allow" };
  for (const check of checks) await check(event);
  assert.equal(event.effect, "deny");
  const failed = { sessionID: "B", action: "edit", effect: "allow" };
  await context({ sessionID: "B", tools: { edit: {} }, system: [], messages: [prompt, call("edit"), result("edit", "error")] });
  for (const check of checks) await check(failed);
  assert.equal(failed.effect, "allow");
});

test("reporting: exact changes only the reporting instruction", async () => {
  for (const [reporting, pattern] of [[undefined, /No output\./], ["exact", /exactly as the tool returned it/], ["other", /No output\./]]) {
    let context;
    const checks = [];
    await plugin.setup({
      options: { tools: ["shell"], singleShell: true, reporting },
      tool: { transform: async () => {} },
      permission: { hook: async (name, fn) => checks.push(fn) },
      session: { hook: async (name, fn) => { if (name === "context") context = fn; } },
    });
    const event = { sessionID: "A", tools: { shell: {} }, system: [], messages: [prompt, call("shell"), result("shell")] };
    await context(event);
    assert.deepEqual(event.tools, {});
    assert.match(event.system.at(-1).text, pattern);
    if (reporting === "exact") assert.doesNotMatch(event.system.at(-1).text, /No output/);
  }
});

test("scope: commands outside the patterns and protected paths are recognized", async () => {
  const { allowed, isProtected } = await import("./scope.ts");
  const patterns = ["node --test *", "git diff"];
  const commands = {
    "node --test": true, "node --test tests/a.test.mjs": true, "git diff": true,
    "node --test x > tests/r.txt": false, "node --test --test-reporter-destination tests/a": false,
    "node  --test x": false, "node --test x; touch y": false, "git diff x": false,
    "FOO=1 node --test": false, "node --testx": false, "node --test $(x)": false, "": false,
  };
  for (const [cmd, expected] of Object.entries(commands)) assert.equal(allowed(patterns, cmd), expected, cmd);
  const root = "/Users/Me/trial";
  const paths = {
    "tests/a.test.mjs": true, "TESTS/a.test.mjs": true, "./tests/a": true, "src/../tests/a": true, "tests": true,
    "/Users/Me/trial/tests/a": true, "/users/me/TRIAL/Tests/a": true, "te\u017fts/a": true, "src/../../trial/tests/a": true,
    "src/a.mjs": false, "testsx/a": false, "../tests/a": false, "/tmp/tests/a": false,
  };
  for (const [p, expected] of Object.entries(paths)) assert.equal(isProtected(root, ["tests/"], p), expected, p);
});

async function agent(options, sessions = {}) {
  const hooks = { before: [], after: [], evaluate: [], context: [] };
  await plugin.setup({
    options: { tools: ["read", "edit", "write", "shell"], ledger: ledgerDir(), ...options },
    location: { project: { directory: "/r" } },
    tool: { transform: async () => {}, hook: async (name, fn) => {
      if (name === "execute.before") hooks.before.push(fn);
      if (name === "execute.after") hooks.after.push(fn);
    } },
    permission: { hook: async (name, fn) => hooks.evaluate.push(fn) },
    session: { hook: async (name, fn) => { if (name === "context") hooks.context.push(fn); }, get: async ({ sessionID }) => sessions[sessionID] ?? { id: sessionID } },
  });
  const blocked = async (tool, input) => {
    try { for (const fn of hooks.before) await fn({ sessionID: "A", tool, input }); return false; } catch { return true; }
  };
  const evaluate = async (action) => {
    const event = { sessionID: "A", action, resources: [], effect: "allow" };
    for (const fn of hooks.evaluate) await fn(event);
    return event.effect;
  };
  return { hooks, blocked, evaluate };
}

test("agent mode: budgets, scope and protected paths", async () => {
  const a = await agent({ budget: { shell: 2, edits: 1 }, protect: ["tests/"], commands: ["node --test *"] });
  assert.equal(await a.blocked("shell", { command: "node --test" }), false);
  assert.equal(await a.blocked("shell", { command: "node --test > tests/x" }), true);
  assert.equal(await a.blocked("shell", { command: "node --test", workdir: "tests" }), true);
  assert.equal(await a.blocked("write", { path: "TESTS/a.test.mjs" }), true);
  assert.equal(await a.blocked("edit", { path: "src/a.mjs" }), false);
  assert.equal(await a.blocked("read", { path: "tests/a.test.mjs" }), false);
  assert.deepEqual([await a.evaluate("shell"), await a.evaluate("shell"), await a.evaluate("shell")], ["allow", "allow", "deny"]);
  assert.deepEqual([await a.evaluate("edit"), await a.evaluate("edit"), await a.evaluate("read")], ["allow", "deny", "allow"]);
  const event = { sessionID: "B", tools: { read: {}, edit: {}, write: {}, shell: {} }, system: [],
    messages: [prompt, call("edit"), result("edit"), call("shell"), result("shell"), call("shell"), result("shell", "error")] };
  for (const fn of a.hooks.context) await fn(event);
  assert.deepEqual(Object.keys(event.tools), ["read", "shell"]);
});

test("agent mode: a failed change gives its unit back at the next request", async () => {
  const a = await agent({ budget: { shell: 1, edits: 1 }, commands: ["x"] });
  assert.equal(await a.evaluate("edit"), "allow");
  assert.equal(await a.evaluate("edit"), "deny");
  const event = { sessionID: "A", tools: { read: {}, edit: {}, write: {}, shell: {} }, system: [],
    messages: [prompt, call("edit"), result("edit", "error")] };
  for (const fn of a.hooks.context) await fn(event);
  assert.deepEqual(Object.keys(event.tools), ["read", "edit", "write", "shell"]);
  assert.equal(await a.evaluate("edit"), "allow");
  assert.equal(await a.evaluate("edit"), "deny");
});

test("agent mode: malformed options fail closed", async () => {
  const a = await agent({ budget: { shell: "eight", edits: -1 }, protect: "tests/" });
  assert.equal(await a.blocked("shell", { command: "node --test" }), true);
  assert.equal(await a.blocked("edit", { path: "src/a.mjs" }), true);
  assert.equal(await a.evaluate("shell"), "deny");
  assert.equal(await a.evaluate("edit"), "deny");
});

test("scope: a prefix pattern allows one word that extends it, and the scratch area", async () => {
  const { allowed, inScratch } = await import("./scope.ts");
  const patterns = ["node --test *", "node scratch/*"];
  const commands = {
    "node scratch/a.mjs": true, "node scratch/d/a.mjs": true, "node scratch/": false, "node scratch/../tests/a.mjs": false,
    "node scratch/a.mjs x": false, "node scratchy/a.mjs": false, "node src/a.mjs": false, "node --test": true,
  };
  for (const [cmd, expected] of Object.entries(commands)) assert.equal(allowed(patterns, cmd), expected, cmd);
  const paths = {
    "scratch/a.mjs": true, "./scratch/d/a": true, "/r/scratch/a": true, "src/../scratch/a": true,
    "scratch": false, "scratch/": false, "SCRATCH/a": false, "scratch/../src/a.mjs": false, "/tmp/scratch/a": false,
    "scratch/\u00e9": false, "../r/scratch/a": true, "../x/scratch/a": false,
  };
  for (const [p, expected] of Object.entries(paths)) assert.equal(inScratch("/r", ["scratch/"], p), expected, p);
});

test("agent mode: a scratch area does not use the change budget and keeps write offered", async () => {
  const a = await agent({ budget: { shell: 4, edits: 1 }, commands: ["node scratch/*"], scratch: ["scratch/"] });
  const evaluate = async (resources) => {
    const event = { sessionID: "A", action: "edit", resources, effect: "allow" };
    for (const fn of a.hooks.evaluate) await fn(event);
    return event.effect;
  };
  assert.deepEqual([await evaluate(["scratch/a.mjs"]), await evaluate(["src/a.mjs"]), await evaluate(["scratch/b.mjs"]),
    await evaluate(["src/b.mjs"]), await evaluate(["scratch/../src/a.mjs"])], ["allow", "allow", "allow", "deny", "deny"]);
  const w = (id, path, type = "text") => [
    { role: "assistant", content: [{ type: "tool-call", name: "write", id, input: { path, content: "x" } }] },
    { role: "tool", content: [{ type: "tool-result", name: "write", id, result: { type, value: "x" } }] },
  ];
  const event = { sessionID: "A", tools: { read: {}, edit: {}, write: {}, shell: {} }, system: [],
    messages: [prompt, ...w("1", "scratch/a.mjs"), ...w("2", "scratch/b.mjs"), ...w("3", "src/a.mjs", "error")] };
  for (const fn of a.hooks.context) await fn(event);
  assert.equal(await evaluate(["src/a.mjs"]), "allow");
  const used = { sessionID: "A", tools: { read: {}, edit: {}, write: {}, shell: {} }, system: [],
    messages: [prompt, ...w("1", "src/a.mjs"), ...w("2", "scratch/b.mjs")] };
  for (const fn of a.hooks.context) await fn(used);
  assert.deepEqual(Object.keys(used.tools), ["read", "edit", "write", "shell"]);
  assert.equal(await evaluate(["src/b.mjs"]), "deny");
  assert.equal(await evaluate(["scratch/c.mjs"]), "allow");
});

test("agent mode: the sandbox option runs an allowed command in a sandbox", async () => {
  const ledger = ledgerDir();
  const a = await agent({ budget: { shell: 4, edits: 1 }, commands: ["node scratch/*"], scratch: ["scratch/"], sandbox: true, ledger });
  const input = { command: "node scratch/a.mjs" };
  for (const fn of a.hooks.before) await fn({ sessionID: "A", tool: "shell", input });
  assert.equal(input.command, `sandbox-exec -p '(version 1)(allow default)(deny file-write* (subpath "/r"))(allow file-write* (subpath "/r/scratch"))(deny file-write-create (vnode-type SYMLINK))(deny file-link)(deny file-write* (subpath "${realpathSync(ledger)}"))' sh -c 'node scratch/a.mjs'`);
  const plain = await agent({ budget: { shell: 4, edits: 1 }, commands: ["node scratch/*"], scratch: ["scratch/"] });
  const unchanged = { command: "node scratch/a.mjs" };
  for (const fn of plain.hooks.before) await fn({ sessionID: "A", tool: "shell", input: unchanged });
  assert.equal(unchanged.command, "node scratch/a.mjs");
});

test("agent mode: runs use their own budget, only under the sandbox", async () => {
  const options = { budget: { shell: 1, edits: 1, runs: 2 }, commands: ["node --test", "node scratch/*"], runs: ["node scratch/*"], scratch: ["scratch/"] };
  const check = async (a, command) => {
    const input = { command };
    for (const fn of a.hooks.before) await fn({ sessionID: "A", tool: "shell", input });
    const event = { sessionID: "A", action: "shell", resources: [input.command], effect: "allow" };
    for (const fn of a.hooks.evaluate) await fn(event);
    return event.effect;
  };
  const a = await agent({ ...options, sandbox: true });
  assert.deepEqual([await check(a, "node scratch/a.mjs"), await check(a, "node --test"), await check(a, "node scratch/c.mjs"),
    await check(a, "node --test"), await check(a, "node scratch/b.mjs")], ["allow", "allow", "allow", "deny", "deny"]);
  // A resource that is not the plugin's wrapped form uses the shell budget.
  const b = await agent({ ...options, sandbox: true });
  const raw = async (resources) => {
    const event = { sessionID: "A", action: "shell", resources, effect: "allow" };
    for (const fn of b.hooks.evaluate) await fn(event);
    return event.effect;
  };
  assert.deepEqual([await raw(["node scratch/a.mjs"]), await raw(["node scratch/b.mjs"])], ["allow", "deny"]);
  const sh = (id, command, type = "text") => [
    { role: "assistant", content: [{ type: "tool-call", name: "shell", id, input: { command } }] },
    { role: "tool", content: [{ type: "tool-result", name: "shell", id, result: { type, value: "x" } }] },
  ];
  const context = async (a, messages) => {
    const event = { sessionID: "A", tools: { read: {}, edit: {}, write: {}, shell: {} }, system: [], messages: [prompt, ...messages] };
    for (const fn of a.hooks.context) await fn(event);
    return Object.keys(event.tools);
  };
  const c = await agent({ ...options, sandbox: true });
  assert.ok((await context(c, [...sh("1", "node --test"), ...sh("2", "node scratch/a.mjs")])).includes("shell"));
  assert.equal(await check(c, "node --test"), "deny");
  assert.equal(await check(c, "node scratch/b.mjs"), "allow");
  assert.ok(!(await context(c, [...sh("1", "node --test"), ...sh("2", "node scratch/a.mjs"), ...sh("3", "node scratch/b.mjs")])).includes("shell"));
  // Without the sandbox there are no runs: every command uses the shell budget.
  const d = await agent(options);
  assert.deepEqual([await check(d, "node scratch/a.mjs"), await check(d, "node scratch/b.mjs")], ["allow", "deny"]);
  assert.ok(!(await context(d, [...sh("1", "node scratch/a.mjs")])).includes("shell"));
});

test("every mode removes tools outside the configuration, such as execute", async () => {
  for (const options of [{ tools: ["shell"], singleShell: true }, { tools: ["read", "edit"] }, { tools: ["read", "write", "shell"] },
    { tools: ["read", "edit", "write", "shell"], budget: { shell: 1, edits: 1 }, commands: ["x"] }]) {
    const contexts = [];
    await plugin.setup({
      options: { ...options, ledger: ledgerDir() }, location: { project: { directory: "/r" } },
      tool: { transform: async () => {}, hook: async () => {} },
      permission: { hook: async () => {} },
      session: { hook: async (name, fn) => { if (name === "context") contexts.push(fn); } },
    });
    const event = { sessionID: "A", tools: { read: {}, edit: {}, write: {}, shell: {}, execute: {}, glob: {} }, system: [], messages: [prompt] };
    for (const fn of contexts) await fn(event);
    assert.ok(Object.keys(event.tools).every((t) => options.tools.includes(t)), JSON.stringify(options));
  }
});

test("agent mode: the ledger keeps the budget across a compaction, a restart and a fork", async () => {
  const ledger = ledgerDir();
  const options = { budget: { shell: 2, edits: 1, runs: 1 }, commands: ["node --test", "node scratch/*"], runs: ["node scratch/*"], scratch: ["scratch/"], sandbox: true, ledger };
  const all = { read: {}, edit: {}, write: {}, shell: {} };
  // Runs a call through execute.before, the permission check and execute.after; returns the effect.
  const call = async (a, sessionID, id, tool, input, status = "completed") => {
    for (const fn of a.hooks.before) await fn({ sessionID, tool, input });
    const event = { sessionID, action: tool === "write" ? "edit" : tool, resources: [tool === "shell" ? input.command : input.path], effect: "allow" };
    for (const fn of a.hooks.evaluate) await fn(event);
    if (event.effect !== "deny") for (const fn of a.hooks.after) await fn({ sessionID, tool, messageID: "m" + id, id: "call_0", input, status });
    return event.effect;
  };
  const request = async (a, sessionID, messages = []) => {
    const event = { sessionID, tools: { ...all }, system: [], messages: [prompt, ...messages] };
    for (const fn of a.hooks.context) await fn(event);
    return Object.keys(event.tools);
  };
  const a = await agent(options);
  await request(a, "S");
  assert.deepEqual([await call(a, "S", "1", "shell", { command: "node --test" }), await call(a, "S", "2", "shell", { command: "node --test" }),
    await call(a, "S", "3", "write", { path: "src/a.mjs" }), await call(a, "S", "4", "shell", { command: "node scratch/a.mjs" }),
    await call(a, "S", "5", "write", { path: "scratch/b.mjs" })], ["allow", "allow", "allow", "allow", "allow"]);
  // A compaction: the next request carries no results. Every budget stays used.
  assert.deepEqual(await request(a, "S"), ["read", "edit", "write"]);
  assert.deepEqual([await call(a, "S", "6", "shell", { command: "node --test" }), await call(a, "S", "7", "write", { path: "src/b.mjs" })], ["deny", "deny"]);
  // A restart: a new instance reads the ledger.
  const b = await agent(options);
  assert.deepEqual(await request(b, "S"), ["read", "edit", "write"]);
  assert.equal(await call(b, "S", "8", "edit", { path: "src/a.mjs" }), "deny");
  // A fork starts with its parent's ledger; another session starts empty.
  const c = await agent(options, { F: { id: "F", fork: { sessionID: "S" } } });
  assert.deepEqual(await request(c, "F"), ["read", "edit", "write"]);
  assert.deepEqual(await request(c, "T"), ["read", "edit", "write", "shell"]);
  // A call that failed is not recorded.
  const d = await agent({ ...options, ledger: ledgerDir() });
  await request(d, "S");
  assert.equal(await call(d, "S", "1", "write", { path: "src/a.mjs" }, "error"), "allow");
  await request(d, "S");
  assert.equal(await call(d, "S", "2", "write", { path: "src/a.mjs" }), "allow");
});

test("agent mode: the agent's tools cannot write to the ledger", async () => {
  const ledger = ledgerDir();
  const a = await agent({ budget: { shell: 2, edits: 1 }, commands: ["x"], ledger });
  assert.equal(await a.blocked("write", { path: join(ledger, "S.json") }), true);
  assert.equal(await a.blocked("edit", { path: join(realpathSync(ledger), "S.json") }), true);
  assert.equal(await a.blocked("write", { path: "src/a.mjs" }), false);
});

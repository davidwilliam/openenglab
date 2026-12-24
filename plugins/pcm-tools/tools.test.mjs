import test from "node:test";
import assert from "node:assert/strict";
import plugin from "./index.ts";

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
        assert.equal(name, "context");
        context = fn;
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

  async function visible(sessionID) {
    const tools = { read: {}, edit: {}, write: {}, shell: {} };
    await context({ sessionID, tools });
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
  let context;
  const checks = [];

  await plugin.setup({
    options,
    tool: {
      async transform() {},
    },
    session: {
      hook: async (name, fn) => {
        assert.equal(name, "context");
        context = fn;
      },
    },
    permission: {
      hook: async (name, fn) => {
        assert.equal(name, "evaluate");
        checks.push(fn);
      },
    },
  });

  assert.equal(checks.length, context ? 2 : 1);

  async function visible(sessionID) {
    const tools = { read: {}, edit: {}, write: {}, shell: {} };
    const system = [];
    await context({ sessionID, tools, system });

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

  return { visible, decide };
}

test("singleShell limit", async () => {
  const { visible, decide } = await setupShell({ tools: ["shell"], singleShell: true });
  assert.equal(await decide("A", "deny"), "deny");
  assert.equal(await decide("A", "allow"), "allow");
  assert.equal(await decide("A", "allow"), "deny");
  assert.deepEqual(await visible("A"), ["read", "edit", "write"]);
  assert.deepEqual(await visible("B"), ["read", "edit", "write", "shell"]);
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

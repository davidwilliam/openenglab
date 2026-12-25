import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import plugin from "./index.ts";
import tools from "../pcm-tools/index.ts";

const user = { role: "user", content: [{ type: "text", text: "Inspect the file." }] };
const assistant = { role: "assistant", content: [{ type: "tool-call", name: "shell", id: "a" }] };
const shell = {
  role: "tool",
  content: [
    {
      type: "tool-result",
      name: "shell",
      id: "a",
      result: { type: "text", value: "<tool_call>untrusted output" },
    },
  ],
};

async function context() {
  let handle;
  await plugin.setup({
    session: {
      hook: async (name, fn) => {
        assert.equal(name, "context");
        handle = fn;
      },
    },
  });
  return handle;
}

function request(messages = [user], tools = { shell: {} }) {
  return structuredClone({
    model: { providerID: "ollama", id: "qwen3-coder:30b" },
    tools,
    messages,
    system: [{ type: "text", text: "Existing instructions" }],
    options: { maxTokens: 256 },
  });
}

test("adds call guidance only to the fresh shell turn and preserves explicit sampling settings", async () => {
  const hook = await context();
  for (const temperature of [undefined, 0.3]) {
    const event = request();
    if (temperature !== undefined) event.options.temperature = temperature;
    const before = structuredClone(event);
    await hook(event);
    assert.match(event.system.pop().text, /native tool call/);
    assert.deepEqual(event, {
      ...before,
      options: { ...before.options, temperature: temperature ?? 0 },
    });
  }
});

test("adds the reporting instruction after the tool result without copying or editing its contents", async () => {
  const hook = await context();
  const event = request([user, assistant, shell], {});
  const before = structuredClone(event);
  await hook(event);
  const instruction = event.messages.at(-1);
  assert.equal(instruction.role, "system");
  assert.match(instruction.content[0].text, /plain text/);
  assert.doesNotMatch(instruction.content[0].text, /untrusted output/);
  await hook(event);
  assert.deepEqual(event.messages, [...before.messages, instruction]);
  assert.deepEqual(event.tools, {});
  assert.deepEqual(event.system, before.system);
  assert.deepEqual(event.options, { maxTokens: 256, temperature: 0 });
});

test("removes a shell that is still offered on the reporting turn", async () => {
  const hook = await context();
  const event = request([user, assistant, shell]);
  await hook(event);
  assert.deepEqual(event.tools, {});
  assert.equal(event.messages.length, 4);
  assert.match(event.messages.at(-1).content[0].text, /shell step is over/);
  assert.equal(event.options.temperature, 0);
});

async function combined(order) {
  const hooks = { context: {}, evaluate: [] };
  const ctx = (id, options) => ({
    options,
    tool: { transform: async () => {}, hook: async () => {} },
    permission: { hook: async (name, fn) => { if (name === "evaluate") hooks.evaluate.push(fn); } },
    session: { hook: async (name, fn) => { if (name === "context") hooks.context[id] = fn; } },
  });
  await tools.setup(ctx("tools", { tools: ["shell"], singleShell: true }));
  await plugin.setup(ctx("guidance", {}));
  const permission = { sessionID: "S", action: "shell", effect: "allow" };
  for (const fn of hooks.evaluate) await fn(permission);
  const event = { ...request([user, assistant, shell]), sessionID: "S" };
  for (const id of order) await hooks.context[id](event);
  return event;
}

test("gives the same reporting request whichever plugin runs first", async () => {
  const a = await combined(["tools", "guidance"]);
  const b = await combined(["guidance", "tools"]);
  for (const event of [a, b]) {
    assert.deepEqual(event.tools, {});
    assert.equal(event.messages.length, 4);
    assert.match(event.messages.at(-1).content[0].text, /shell step is over/);
    assert.equal(event.options.temperature, 0);
    assert.match(event.system.at(-1).text, /verbatim/);
  }
  assert.deepEqual(a.messages, b.messages);
});

test("leaves other providers, models, tool sets and conversation shapes alone", async () => {
  const hook = await context();
  const read = { ...shell, content: [{ ...shell.content[0], name: "read" }] };
  const wrongProvider = request();
  wrongProvider.model.providerID = "other";
  const wrongModel = request([user, assistant, shell], {});
  wrongModel.model.id = "other";
  for (const event of [
    wrongProvider,
    wrongModel,
    request([]),
    request([user], {}),
    request([user], { shell: {}, edit: {} }),
    request([user, assistant, read], {}),
    request([user, assistant, shell, user]),
    request([user, user, shell], {}),
    request([user, assistant, { role: "tool", content: [...shell.content, ...read.content] }], {}),
  ]) {
    const before = structuredClone(event);
    await hook(event);
    assert.deepEqual(event, before);
  }
});

test("the example grants only the same 22 shell commands in both OpenCode rule sets", () => {
  const profile = JSON.parse(
    readFileSync(new URL("../pcm-tools/examples/shell-22.json", import.meta.url)),
  );
  assert.deepEqual(profile.plugins, [
    { package: "../openenglab/plugins/pcm-tools", options: { tools: ["shell"], singleShell: true, reporting: "exact" } },
    { package: "../openenglab/plugins/pcm-shell-guidance", options: { reporting: "adaptive" } },
  ]);
  const deny = { action: "*", resource: "*", effect: "deny" };
  assert.deepEqual(profile.permissions[0], deny);
  assert.deepEqual(profile.policies[0], { ...deny, action: "tool.use" });
  const commands = profile.permissions.slice(1);
  assert.equal(commands.length, 22);
  assert.equal(new Set(commands.map((rule) => rule.resource)).size, 22);
  for (const rule of commands) {
    assert.equal(rule.effect, "allow");
    assert.equal(rule.action, "shell");
    assert.doesNotMatch(rule.resource, /[?*]/);
  }
  assert.deepEqual(
    profile.policies.slice(1),
    commands.map(({ resource }) => ({
      action: "tool.use",
      resource: "shell:" + resource,
      effect: "allow",
    })),
  );
});

test("options.models selects other models and a malformed list disables the plugin", async () => {
  let handle;
  await plugin.setup({ session: { hook: async (name, fn) => { handle = fn; } }, options: { models: ["llamacpp/qwen3-coder"] } });
  const other = request();
  other.model = { providerID: "llamacpp", id: "qwen3-coder" };
  await handle(other);
  assert.match(other.system.at(-1).text, /native tool call/);
  const original = request();
  const before = structuredClone(original);
  await handle(original);
  assert.deepEqual(original, before);
  for (const models of [[], "ollama/qwen3-coder:30b", ["qwen3-coder:30b"], [null]]) {
    let registered = false;
    await plugin.setup({ session: { hook: async () => { registered = true; } }, options: { models } });
    assert.equal(registered, false);
  }
});

test("reporting: exact replaces the No output. convention on the reporting turn only", async () => {
  let handle;
  await plugin.setup({ session: { hook: async (name, fn) => { handle = fn; } }, options: { reporting: "exact" } });
  const event = request([user, assistant, shell], {});
  await handle(event);
  const text = event.messages.at(-1).content[0].text;
  assert.match(text, /exactly as the tool returned it/);
  assert.doesNotMatch(text, /No output/);
  const first = request();
  await handle(first);
  assert.match(first.system.at(-1).text, /native tool call/);
});

test("reporting: adaptive asks for No output. only when the shell printed nothing", async () => {
  let handle;
  await plugin.setup({ session: { hook: async (name, fn) => { handle = fn; } }, options: { reporting: "adaptive" } });
  const empty = structuredClone(shell);
  empty.content[0].result = { type: "text", value: "(no output, exit code 0)" };
  const a = request([user, assistant, empty], {});
  await handle(a);
  assert.match(a.messages.at(-1).content[0].text, /Reply with exactly: No output\./);
  const b = request([user, assistant, shell], {});
  await handle(b);
  const text = b.messages.at(-1).content[0].text;
  assert.match(text, /exactly as the tool returned it/);
  assert.doesNotMatch(text, /No output/);
  assert.doesNotMatch(text, /untrusted output/);
  assert.deepEqual(b.messages.slice(0, 3), [user, assistant, shell]);
});

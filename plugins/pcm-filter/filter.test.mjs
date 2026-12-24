import { test } from "node:test";
import assert from "node:assert/strict";
import plugin from "./index.ts";

async function hook() {
  const recordings = [];
  const mockSession = {
    hook: async (name, callback) => {
      recordings.push({ name, callback });
    },
  };

  await plugin.setup({ session: mockSession });

  assert.equal(recordings.length, 1);
  assert.equal(recordings[0].name, "context");
  return recordings[0].callback;
}

function sources() {
  return [
    { key: "core/codemode", text: "code" },
    { key: "core/skill-guidance", text: "guide" },
    { key: "keep", text: "one\u{1F680}" },
    { key: "keep", text: "two" },
  ];
}

function request(sessionID, options) {
  const sourceArray = sources();
  const systemText = sourceArray.map((s) => s.text).join("\n\n");

  return {
    model: { providerID: "ollama", id: "qwen3-coder:30b" },
    sessionID,
    options,
    messages: [{ type: "text", text: "test" }],
    tools: { functions: [] },
    system: [
      { type: "text", text: "first" },
      {
        type: "text",
        text: systemText,
        metadata: { experimental: { instructions: sourceArray }, extra: "stay" },
      },
      { type: "text", text: "last" },
    ],
  };
}

test("plugin setup registers context hook and preserves unrelated content", async () => {
  const callback = await hook();

  const event = request("session123", { temperature: 0.5 });
  const expected = structuredClone(event);
  expected.system[1].text = "\n\none\u{1F680}\n\ntwo";

  assert.equal(await callback(event), undefined);
  assert.deepStrictEqual(event, expected);

  // Verify again
  await callback(event);
  assert.deepStrictEqual(event, expected);
});

test("plugin setup preserves event unchanged in various invalid cases", async () => {
  const cases = [
    [
      "wrong providerID only",
      (event) => {
        event.model.providerID = "openai";
      },
    ],
    [
      "wrong model.id only",
      (event) => {
        event.model.id = "gpt-4";
      },
    ],
    [
      "no system parts",
      (event) => {
        event.system = [];
      },
    ],
    [
      "delete system[1].metadata",
      (event) => {
        delete event.system[1].metadata;
      },
    ],
    [
      "set metadata.experimental to null",
      (event) => {
        event.system[1].metadata.experimental = null;
      },
    ],
    [
      "instructions null",
      (event) => {
        event.system[1].metadata.experimental.instructions = null;
      },
    ],
    [
      "non-array instructions",
      (event) => {
        event.system[1].metadata.experimental.instructions = "not an array";
      },
    ],
    [
      'stale live part text by appending "suffix"',
      (event) => {
        event.system[1].text += "suffix";
      },
    ],
    [
      "push clone of system[1] as a duplicate candidate",
      (event) => {
        const clone = structuredClone(event.system[1]);
        event.system.push(clone);
      },
    ],
  ];

  for (const [name, mutate] of cases) {
    const callback = await hook();
    const event = request("abc", {});
    mutate(event);
    const snapshot = structuredClone(event);
    assert.equal(await callback(event), undefined);
    assert.deepStrictEqual(event, snapshot, `Failed on case: ${name}`);
  }
});

test("plugin setup handles various negative test cases for system instructions", async () => {
  const callback = await hook();
  const event = request("abc", {});

  // Test cases table
  const testCases = [
    {
      name: "missing first key",
      change: (instr) => {
        instr[0].key = "custom";
        return instr;
      },
    },
    {
      name: "reverse first two",
      change: (instr) => {
        [instr[0], instr[1]] = [instr[1], instr[0]];
        return instr;
      },
    },
    {
      name: "unrelated key between pair",
      change: (instr) => {
        instr.splice(1, 0, { key: "unrelated", text: "unrelated" });
        return instr;
      },
    },
    {
      name: "duplicate core/codemode later",
      change: (instr) => {
        instr.push({ key: "core/codemode", text: "code" });
        return instr;
      },
    },
    {
      name: "duplicate core/skill-guidance later",
      change: (instr) => {
        instr.push({ key: "core/skill-guidance", text: "guide" });
        return instr;
      },
    },
    {
      name: "empty target text",
      change: (instr) => {
        instr[0].text = "";
        return instr;
      },
    },
    {
      name: "missing remainder",
      change: (instr) => {
        instr.splice(2);
        return instr;
      },
    },
    {
      name: "invalid key type",
      change: (instr) => {
        instr[0].key = 123;
        return instr;
      },
    },
    {
      name: "null entry",
      change: (instr) => {
        instr[2] = null;
        return instr;
      },
    },
  ];

  for (const testCase of testCases) {
    const eventCopy = structuredClone(event);
    const originalInstructions = eventCopy.system[1].metadata.experimental.instructions;

    // Apply the change
    const modifiedInstructions = testCase.change(structuredClone(originalInstructions));
    eventCopy.system[1].metadata.experimental.instructions = modifiedInstructions;

    // Recompute system text
    const newText =
      modifiedInstructions
        ?.filter((item) => item && typeof item === "object" && item.text)
        .map((item) => item.text)
        .join("\n\n") || "";

    eventCopy.system[1].text = newText;

    // Snapshot the complete event
    const snapshot = structuredClone(eventCopy);

    // Run callback and verify
    await callback(eventCopy);
    assert.deepStrictEqual(eventCopy, snapshot);
  }
});

test("options.models selects other models and a malformed list disables the filter", async () => {
  const callbacks = [];
  const session = { hook: async (name, callback) => callbacks.push(callback) };
  await plugin.setup({ session, options: { models: ["ollama/qwen3-coder:30b-q8"] } });
  const other = request("s");
  other.model.id = "qwen3-coder:30b-q8";
  await callbacks[0](other);
  assert.equal(other.system[1].text, "\n\none\u{1F680}\n\ntwo");
  const original = request("s");
  const before = structuredClone(original);
  await callbacks[0](original);
  assert.deepEqual(original, before);
  for (const models of [[], "ollama/qwen3-coder:30b", ["qwen3-coder:30b"], [42]]) {
    const registered = [];
    await plugin.setup({ session: { hook: async (name, callback) => registered.push(callback) }, options: { models } });
    assert.equal(registered.length, 0);
  }
});

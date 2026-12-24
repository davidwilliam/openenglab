import plugin from "./index.ts";
import { test } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import os from "node:os";

async function asyncFixture(t) {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), "pcm-test-"));
  t.after(() => fs.rm(root, { recursive: true }));

  const logPath = path.join(root, "local", "observability", "pcm-events.jsonl");

  const registrations = [];
  await plugin.setup({
    location: {
      project: {
        directory: root
      }
    },
    session: {
      hook(name, callback) {
        registrations.push([name, callback]);
      }
    }
  });

  assert.equal(registrations.length, 1);
  assert.equal(registrations[0][0], "context");

  const invoke = async (event) => {
    const clonedEvent = structuredClone(event);
    const callback = registrations[0][1];
    const result = await callback(event);
    assert.equal(result, undefined);
    assert.deepStrictEqual(event, clonedEvent);
  };

  return { root, logPath, invoke };
}

function event(sessionID = "test-session") {
  return {
    sessionID,
    model: {
      providerID: "ollama",
      id: "qwen3-coder:30b"
    },
    system: [
      {
        type: "text",
        text: "system prompt",
      }
    ],
    messages: [],
    tools: {},
    options: {}
  };
}

test("Provider mismatch should not create a file", async (t) => {
  const { root, invoke } = await asyncFixture(t);

  assert.equal((await fs.readdir(root)).length, 0);

  const eventB = event("B");
  eventB.model.providerID = "different-provider";
  await invoke(eventB);

  assert.equal((await fs.readdir(root)).length, 0);

  const eventC = event("C");
  eventC.model.id = "different-model";
  await invoke(eventC);

  assert.equal((await fs.readdir(root)).length, 0);
});

test("Log parsing should correctly extract session information", async (t) => {
  const { logPath, invoke } = await asyncFixture(t);

  await invoke(event("A"));
  await invoke({...event("A"), model: {...event("A").model, id: "wrong-model"}});
  await invoke({...event("B"), system: [{...event("B").system[0], metadata: { experimental: { instructions: "bad" } }}]});
  await invoke(event("A"));

  const content = await fs.readFile(logPath, "utf8");
  const lines = content.trim().split("\n");

  const result = lines.map(line => {
    const parsed = JSON.parse(line);
    return [
      parsed.sessionId,
      parsed.invocationNumber,
      parsed.instructionSources
    ];
  });

  assert.deepStrictEqual(result, [
    ["A", 1, []],
    ["B", 1, []],
    ["A", 2, []]
  ]);
});

test("matching invocation logs only metrics", async (t) => {
  const { invoke, logPath } = await asyncFixture(t);
  const sessionID = "S";
  const sentinel = "PRIVATE";

  const evt = event(sessionID);
  evt.system = [
    {
      type: "text",
      text: `${sentinel}\u{1F680}`,
      metadata: {
        experimental: {
          instructions: [
            { key: "src", text: sentinel },
            null,
            { key: "bad", text: 42 },
            { key: "next", text: "\u{1F680}" }
          ]
        }
      }
    },
    {
      type: "text",
      text: "abc",
      metadata: {
        experimental: {
          instructions: [
            { key: "src", text: "xyz" }
          ]
        }
      }
    }
  ];

  evt.messages = [
    {
      role: "user",
      content: [
        {
          type: "text",
          text: sentinel
        }
      ]
    },
    {
      role: "assistant",
      content: [
        {
          type: "tool-call",
          id: "c1",
          name: "test_tool",
          input: {
            param: sentinel
          }
        }
      ]
    },
    {
      role: "tool",
      content: [
        {
          type: "tool-result",
          id: "c1",
          name: "test_tool",
          result: {
            type: "text",
            value: sentinel
          }
        }
      ]
    }
  ];
  evt.tools = {
    "test_tool": {
      "description": sentinel,
      "input": {
        "type": "object"
      }
    },
    "another_tool": {
      "description": sentinel,
      "input": {
        "type": "object"
      }
    }
  };

  evt.options = {
    credential: sentinel
  };

  await invoke(evt);

  const logContent = await fs.readFile(logPath, "utf8");
  assert.equal(logContent.includes(sentinel), false);
  assert.equal(logContent.split("\n").length, 2); // One line + empty last line

  const logLine = logContent.trim();
  const parsed = JSON.parse(logLine);

  const expectedObjectLiteral = {
    timestamp: new Date(parsed.timestamp).toISOString(),
    sessionId: "S",
    invocationNumber: 1,
    provider: "ollama",
    model: "qwen3-coder:30b",
    systemPartsCount: 2,
    systemPromptCharacterCount: 12,
    instructionSources: [
      { key: "src", length: 7 },
      { key: "next", length: 2 },
      { key: "src", length: 3 }
    ],
    messagesCount: 3,
    toolsCount: 2
  };

  assert.deepStrictEqual(parsed, expectedObjectLiteral);
});

test('observer logging fails when local directory is blocked by a file', async (t) => {
  const { root, logPath, invoke } = await asyncFixture(t);
  const localPath = path.join(root, 'local');

  // Create a regular file named 'local' which will block mkdir
  await fs.writeFile(localPath, 'blocked');

  // Attempt to invoke the observer which should fail due to the blocking file
  await invoke(event("A"));

  // Assert that the blocking file still contains 'blocked'
  const content = await fs.readFile(localPath, 'utf8');
  assert.equal(content, 'blocked');
});

test('observer logging fails when logPath is blocked by a directory', async (t) => {
  const { root, logPath, invoke } = await asyncFixture(t);

  // Create a directory at the exact logPath which will block appending
  await fs.mkdir(logPath, { recursive: true });

  // Attempt to invoke the observer which should fail due to the blocking directory
  await invoke(event("B"));

  // Assert that logPath remains an empty directory
  const stats = await fs.stat(logPath);
  assert.ok(stats.isDirectory());
  assert.deepEqual(await fs.readdir(logPath), []);
});

test("options.models selects other models and a malformed list disables the observer", async (t) => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), "pcm-test-"));
  t.after(() => fs.rm(root, { recursive: true }));
  const logPath = path.join(root, "local", "observability", "pcm-events.jsonl");
  const callbacks = [];
  await plugin.setup({
    location: { project: { directory: root } },
    session: { hook(name, callback) { callbacks.push(callback); } },
    options: { models: ["llamacpp/qwen3-coder"] },
  });
  await callbacks[0](event());
  await assert.rejects(fs.access(logPath));
  const other = event();
  other.model = { providerID: "llamacpp", id: "qwen3-coder" };
  await callbacks[0](other);
  const rows = (await fs.readFile(logPath, "utf8")).trim().split("\n").map((line) => JSON.parse(line));
  assert.deepEqual(rows.map((row) => row.provider + "/" + row.model), ["llamacpp/qwen3-coder"]);
  for (const models of [[], "ollama/qwen3-coder:30b", ["qwen3-coder:30b"]]) {
    const registered = [];
    await plugin.setup({ location: { project: { directory: root } }, session: { hook(name, callback) { registered.push(callback); } }, options: { models } });
    assert.equal(registered.length, 0);
  }
});

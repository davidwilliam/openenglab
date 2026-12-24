import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { URL } from "node:url";

const CLI = fileURLToPath(new URL("./check-opencode-run.mjs", import.meta.url));
const secret = "secret-value";

const read = {
  sessionID: "s",
  type: "tool_use",
  part: { tool: "read", state: { status: "completed", output: secret } },
};
const edit = {
  sessionID: "s",
  type: "tool_use",
  part: { tool: "edit", state: { status: "completed", output: secret } },
};
const stop = { sessionID: "s", type: "step_finish", part: { reason: "stop" } };
const toolsDone = { sessionID: "s", type: "step_finish", part: { reason: "tool-calls" } };
const failed = {
  sessionID: "s",
  type: "tool_use",
  part: { tool: "read", state: { status: "error", output: secret } },
};
const text = (t) => ({ sessionID: "s", type: "text", part: { text: t } });

test("check-opencode-run", async (t) => {
  const cases = [
    [
      "flag with separated read edit steps returns 0",
      ["--sequential", "read", "edit"],
      [read, toolsDone, edit, toolsDone, stop],
      0,
    ],
    [
      "flag with read and edit before same toolsDone returns 1",
      ["--sequential", "read", "edit"],
      [read, edit, toolsDone, stop],
      1,
    ],
    [
      "same events as previous without flag returns 0",
      ["read", "edit"],
      [read, edit, toolsDone, stop],
      0,
    ],
    ["flag only with [stop] usage error 2", ["--sequential"], [stop], 2],
    [
      "flag with read then read in separate steps returns 0",
      ["--sequential", "read", "read"],
      [read, toolsDone, read, toolsDone, stop],
      0,
    ],
    ["success", ["read", "edit"], [read, toolsDone, edit, toolsDone, text(secret), stop], 0],
    ["repeat", ["read", "read"], [read, read, stop], 0],
    ["empty", [], [stop], 2],
    ["failed status", ["read"], [failed, stop], 1],
    ["wrong order", ["read", "edit"], [edit, read, stop], 1],
    ["flag after the tool names returns 0", ["read", "edit", "--sequential"], [read, toolsDone, edit, toolsDone, stop], 0],
    ["flag after the tool names still enforces one tool per step", ["read", "edit", "--sequential"], [read, edit, toolsDone, stop], 1],
    ["unknown option is a usage error", ["--strict", "read"], [read, toolsDone, stop], 2],
    ["tag cut off at the end of the text returns 1", ["read"], [read, toolsDone, text("6.0.3.<tool_call"), stop], 1],
    ["closing tag cut off at the end of the text returns 1", ["read"], [read, toolsDone, text("done</tool_call"), stop], 1],
    ["self-closing function tag returns 1", ["read"], [read, toolsDone, text("<function/>"), stop], 1],
    ["tag name inside a longer word returns 0", ["read"], [read, toolsDone, text("see <functions> and <parameters>"), stop], 0],
    ["extra event", ["read"], [read, read, read, stop], 1],
    ["missing event", ["read"], [stop], 1],
    ["null event", ["read"], [read, null, stop], 1],
    [
      "mixed sessionID",
      ["read"],
      [
        {
          sessionID: "s2",
          type: "tool_use",
          part: { tool: "read", state: { status: "completed", output: secret } },
        },
        stop,
      ],
      1,
    ],
    ["missing final stop", ["read"], [read], 1],
    ["extra after stop", ["read"], [read, stop, read], 1],
    ["dangling closer", ["read"], [read, text("</function>"), stop], 1],
    ["parameter_arg", ["read"], [read, text("<parameter=arg>"), stop], 1],
    ["tool_call_uppercase", ["read"], [read, text("<TOOL_CALL>"), stop], 1],
    ["lookalike_passing", ["read"], [read, text("<functionality> <tool_callback>"), stop], 0],
    ["dangling opener", ["read"], [read, text("done<tool_call>"), stop], 1],
    ["tool call split", ["read"], [read, text("<TOOL_"), text("CALL>"), stop], 1],
    ["markup split", ["read"], [read, text("<func"), text("tion=read>"), stop], 1],
  ];

  for (const [name, args, events, exitCode] of cases) {
    await t.test(name, () => {
      const result = spawnSync(process.execPath, [CLI, ...args], {
        input: events.map((e) => JSON.stringify(e)).join("\n"),
        encoding: "utf8",
      });

      assert.strictEqual(result.status, exitCode);
      assert.ok(!result.stdout.includes(secret));
      assert.ok(!result.stderr.includes(secret));
    });
  }
});

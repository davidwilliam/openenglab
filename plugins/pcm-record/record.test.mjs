import assert from "node:assert/strict";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import plugin from "./index.ts";
import { hidden, ranges, render, span, telling } from "./record.ts";

const result = (id) => ({ role: "tool", content: [{ type: "tool-result", id, name: "read", result: { type: "text" } }] });
const user = (text) => ({ role: "user", content: [{ type: "text", text }] });
const E = (call, more = {}) => ({ key: "m/" + call, call, tool: "read", path: "/a", ...more });

async function load(options) {
  const hooks = {};
  const hook = (name, f) => { hooks[name] = f; };
  await plugin.setup({ options, tool: { hook }, session: { hook } });
  return {
    call: (id, tool, input, text = "", status = "completed", sessionID = "s", messageID = "m" + id) =>
      hooks["execute.after"]({ tool, status, sessionID, messageID, id, input, result: { content: text } }),
    async request(messages, sessionID = "s") {
      const event = { sessionID, messages, system: [], tools: {}, options: {} };
      await hooks.context(event);
      return event.messages;
    },
  };
}
const dir = (t) => { const d = mkdtempSync(join(tmpdir(), "pcm-record-")); t.after(() => rmSync(d, { recursive: true })); return d; };

test("every entry is visible or hidden, never both, for every subset of a short history", () => {
  const ids = ["a", "b", "a", "c", "b"];
  const entries = ids.map((c, i) => ({ ...E(c), key: String(i) }));
  for (let mask = 0; mask < 32; mask++) {
    const shown = ids.filter((_, i) => mask & (1 << i));
    const gone = hidden(entries, shown.map(result));
    assert.equal(gone.length + shown.length, entries.length);
    for (const id of new Set(ids)) {
      const all = entries.filter((e) => e.call === id), k = shown.filter((x) => x === id).length;
      assert.deepEqual(gone.filter((e) => e.call === id), all.slice(0, all.length - k));
    }
  }
});

test("line ranges merge", () => {
  assert.equal(ranges([[10, 20], [1, 5], [6, 8], [15, 30]]), "1-8, 10-30");
  assert.equal(ranges([[5, Infinity], [1, 2]]), "1-2, 5 to end");
});

test("the record names what it leaves out", () => {
  const many = Array.from({ length: 200 }, (_, i) => E("c" + i, { path: "/testbed/file" + i + ".py", from: 1, to: 9 }));
  const text = render(many, 2000);
  const shown = text.split("\n").filter((l) => l.startsWith("- ")).length;
  assert.match(text, new RegExp(`\\(${200 - shown} more files not shown\\)`));
  assert.ok(text.length < 2600);
});

test("a call without a path or a command is still listed", () => {
  const text = render([{ key: "1", call: "1", tool: "shell", command: "" }, { key: "2", call: "2", tool: "write" }], 6000);
  assert.match(text, /- \(empty command\)/);
  assert.match(text, /- \(no path\): 1 change/);
});

test("requests stay unchanged until the history loses a call", async (t) => {
  const p = await load({ ledger: dir(t) });
  const first = [user("task")];
  assert.equal(await p.request(first), first);
  assert.equal(first[0].content.length, 1);
  await p.call("1", "read", { path: "/a", offset: 3, limit: 10 }, "3: a");
  assert.equal((await p.request([user("task"), result("1")]))[0].content.length, 1);
});

test("after a summary the record lists changes, commands and reads, and stays the same until the next one", async (t) => {
  const p = await load({ ledger: dir(t), minutes: 50 });
  await p.request([user("task")]);
  await p.call("1", "read", { path: "/a.py", offset: 3, limit: 100 }, "3: a\n4: b\n12: c\n(end of file)");
  await p.call("2", "edit", { path: "/a.py", oldString: "x", newString: "y = 1" });
  await p.call("3", "shell", { command: "pytest -q" }, "F\n1 failed\n\n(Exit code 1)");
  await p.call("4", "shell", { command: "false" }, "", "error");
  const text = (await p.request([user("summary")]))[0].content[1].text;
  assert.match(text, /\/a\.py: 1 change\n/);
  assert.match(text, /y = 1/);
  assert.match(text, /pytest -q => exit 1 => 1 failed/);
  assert.match(text, /\/a\.py: lines 3-12 \(changed after this read\)/);
  assert.match(text, /Time used at the last summary: 0 of 50 minutes/);
  assert.doesNotMatch(text, /- false/);
  await p.call("5", "shell", { command: "ls" }, "b");
  assert.equal((await p.request([user("summary"), result("5")]))[0].content[1].text, text);
});

test("a new process keeps the record, and sessions are separate", async (t) => {
  const ledger = dir(t);
  await (await load({ ledger })).call("1", "write", { path: "/n.py", content: "z" });
  const p = await load({ ledger });
  assert.match((await p.request([user("summary")]))[0].content[1].text, /\/n\.py: 1 change/);
  assert.equal((await p.request([user("task")], "other"))[0].content.length, 1);
});

test("a read is recorded with the lines it returned, and a test run with its result", () => {
  assert.deepEqual(span("150: x\n151: \n152: y\n\n(more lines)"), [150, 152]);
  assert.equal(span("a/\nb.py"), undefined);
  assert.equal(telling(["Ran 3 tests", "FAILED (failures=1)", "Destroying test database"]), "FAILED (failures=1)");
  assert.equal(telling(["== 1 failed, 2 passed in 3s ==", "x"]), "== 1 failed, 2 passed in 3s ==");
  assert.equal(telling(["a", "b"]), "b");
  assert.equal(telling([]), undefined);
});

test("exit codes and stopped commands are recorded in both forms", async (t) => {
  const p = await load({ ledger: dir(t) });
  await p.call("1", "shell", { command: "a" }, [{ type: "text", text: "out\n" }, { type: "text", text: "Exit code: 4" }]);
  await p.call("2", "shell", { command: "b" }, "part\n\n(Command stopped after 120 seconds)");
  await p.call("3", "shell", { command: "c" }, "fine");
  const text = (await p.request([user("summary")]))[0].content[1].text;
  assert.match(text, /- a => exit 4 => out\n/);
  assert.match(text, /- b => stopped after 120 seconds => part\n/);
  assert.match(text, /- c => fine\n/);
});

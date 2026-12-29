// pcm-record in the real OpenCode with a scripted model: two summaries, then the same session in a new process. No Ollama.
import http from "node:http"; import fs from "node:fs"; import os from "node:os"; import path from "node:path"; import assert from "node:assert/strict"; import { spawn, spawnSync } from "node:child_process";
const root = path.resolve(import.meta.dirname, "../../.."), work = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), "record-live-"))), proj = path.join(work, "proj");
fs.mkdirSync(path.join(work, "home/tmp"), { recursive: true }); fs.mkdirSync(proj); fs.cpSync(path.join(root, "plugins/pcm-record"), path.join(work, "pcm-record"), { recursive: true });
spawnSync("git", ["init", "-q", proj]); fs.writeFileSync(path.join(proj, "a.py"), "one\ntwo\nthree\n");
const S = [["read", { path: "a.py" }], ["edit", { path: "a.py", oldString: "two", newString: "TWO" }], ["shell", { command: "echo '3 failed, 1 passed'; exit 4", description: "x" }, "over"],
  ["shell", { command: "echo later", description: "x" }], ["write", { path: "b.py", content: "new file" }, "over"], ["shell", { command: "echo visible", description: "x" }], null, null];
let step = 0; const seen = [];
const text = (m) => (typeof m.content === "string" ? m.content : (m.content ?? []).map((p) => p.text ?? "").join("\n"));
const server = http.createServer(async (req, res) => {
  let b = ""; for await (const c of req) b += c; const q = JSON.parse(b), last = q.messages.at(-1);
  const out = (delta, finish, usage) => { res.writeHead(200, { "content-type": "text/event-stream" }); for (const c of [{ delta, finish_reason: null }, { delta: {}, finish_reason: finish }]) res.write("data: " + JSON.stringify({ id: "s", object: "chat.completion.chunk", created: 0, model: "m", choices: [{ index: 0, ...c }], ...(c.finish_reason && usage ? { usage } : {}) }) + "\n\n"); res.end("data: [DONE]\n\n"); };
  if (last.role === "user" && /You MUST summarize|did not fill in the required summary/.test(text(last))) { seen.push({ kind: "compaction", all: q.messages.map(text).join("\n") });
    return out({ role: "assistant", content: "## Objective\n- Work\n\n## Requirements\n- (none)\n\n## Decisions\n- (none)\n\n## Work State\n### Completed\n- (none)\n\n### Active\n- (none)\n\n### Blocked\n- (none)\n\n## Next Move\n1. (none)\n\n## Relevant Files\n- (none)\n\n## Important Context\n- (none)" }, "stop"); }
  seen.push({ kind: "primary", roles: q.messages.map((m) => m.role), all: q.messages.map(text).join("\n") });
  const s = S[step++]; if (!s) return out({ role: "assistant", content: "done" }, "stop");
  out({ role: "assistant", tool_calls: [{ index: 0, id: "call_" + step, type: "function", function: { name: s[0], arguments: JSON.stringify(s[1]) } }] }, "tool_calls", s[2] ? { prompt_tokens: 400000, completion_tokens: 10, total_tokens: 400010 } : undefined);
});
await new Promise((r) => server.listen(0, "127.0.0.1", r));
fs.writeFileSync(path.join(proj, "opencode.json"), JSON.stringify({ $schema: "https://opencode.ai/config.json", model: "local/m", plugins: [{ package: "../pcm-record", options: { ledger: path.join(work, "ledger"), minutes: 50 } }],
  permissions: [{ action: "*", resource: "*", effect: "allow" }], policies: [{ action: "tool.use", resource: "*", effect: "allow" }], compaction: { auto: true, background: false, keep: { tokens: 8000 }, buffer: 16384 },
  providers: { local: { name: "Local", package: "@opencode/ai/providers/openai-compatible", settings: { baseURL: `http://127.0.0.1:${server.address().port}/v1` }, models: { m: { capabilities: { tools: true }, limit: { context: 65536, input: 65536, output: 16384 } } } } } }));
const run = (extra, prompt) => new Promise((r) => { const p = spawn(path.join(os.homedir(), ".opencode/bin/opencode"), ["run", "--standalone", "--auto", "--agent", "build", "--format", "json", "--title", "T", "--model", "local/m", ...extra, prompt], { cwd: proj, env: { HOME: path.join(work, "home"), PATH: "/usr/bin:/bin:/usr/sbin:/sbin", TMPDIR: path.join(work, "home/tmp"), OPENCODE_DISABLE_AUTOUPDATE: "1", OPENCODE_DISABLE_CLAUDE_CODE_PROMPT: "1" }, stdio: ["ignore", "pipe", "pipe"] }); let o = "", e = ""; p.stdout.on("data", (d) => (o += d)); p.stderr.on("data", (d) => (e += d)); const t = setTimeout(() => p.kill("SIGKILL"), 90000); p.on("close", (c) => { clearTimeout(t); r({ c, o, e }); }); });
const a = await run([], "Work."); if (process.env.SHOW) console.log(a.o.split("\n").filter((l) => l.includes("exit 4")).join("\n").slice(0, 1800)); const id = /"sessionID":"([^"]+)"/.exec(a.o)?.[1]; const n = seen.length; const b = await run(["--session", id], "Continue."); server.close();
const rec = (s) => /<session-record>[\s\S]*<\/session-record>/.exec(s.all)?.[0];
console.log("exit", a.c, b.c, "work", work, "\n" + seen.map((s, i) => `${i} ${s.kind} ${s.roles ?? ""} record ${rec(s)?.length ?? 0}`).join("\n")); if (a.e || b.e) console.log((a.e + b.e).slice(-600));
const P = seen.slice(0, n).filter((s) => s.kind === "primary"); console.log(rec(seen[n - 1]));
const c1 = seen.findIndex((s) => s.kind === "compaction"); assert.ok(c1 > 0 && seen.filter((s) => s.kind === "compaction").length === 2, "two summaries");
assert.ok(seen.slice(0, c1).every((s) => !rec(s)), "nothing added before the first summary");
const r1 = rec(seen[c1 + 1]); assert.match(r1, /a\.py: 1 change/); assert.match(r1, /exit 4 => exit 4 => 3 failed, 1 passed/); assert.match(r1, /a\.py: lines 1-/); assert.equal(rec(seen[c1 + 2]), r1, "stable between summaries");
const r2 = rec(seen[n - 1]); assert.match(r2, /b\.py: 1 change/); assert.match(r2, /echo later/); assert.doesNotMatch(r2, /echo visible/); assert.equal(rec(seen.at(-1)), r2, "same after a restart"); console.log("PASS");

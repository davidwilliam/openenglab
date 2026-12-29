import { Plugin } from "@opencode/plugin";
import fs from "node:fs";
// Replaces every OpenCode tool by six that run in the task container. Nothing runs on the laptop:
// all built-in tools are removed, and a model request that offers any other tool is refused.
const NAMES = ["read", "edit", "write", "shell", "grep", "glob"];
const { P3_URL, P3_TOKEN, P3_WIRE, P3_SEED, P3_SAMPLING } = process.env;
const SHELL = {
  description: "Execute a shell command and return its output. Commands run on Linux using bash, in the project's Python environment, without network access. Quote file paths containing spaces or special characters. Prefer dedicated tools over shell commands when possible. When output is large, the full result is saved to a file and a truncated preview is returned. A command still running after its timeout is stopped.",
  input: { type: "object", properties: {
    command: { type: "string", description: "Shell command string to execute" },
    workdir: { type: "string", description: "Working directory to execute the command in. Defaults to the current working directory. When possible, avoid changing directories in the command and set the working directory here instead." },
    timeout: { type: "integer", minimum: 0, description: "Optional timeout in milliseconds. Defaults to 120000 and is capped at 600000 (10 minutes)." },
  }, required: ["command"], additionalProperties: false },
};
async function remote(tool, input, context) {
  const r = await fetch(P3_URL, { method: "POST", signal: context.signal, headers: { "content-type": "application/json", "x-token": P3_TOKEN },
    body: JSON.stringify({ tool, input, call: String(context.id), message: String(context.messageID) }) });
  const d = await r.json();
  if (d.error !== undefined) throw new Error(d.error);
  return { content: d.content };
}
export default Plugin.define({
  id: "bridge",
  async setup(ctx) {
    if (!P3_URL || !P3_TOKEN || !P3_WIRE) throw new Error("bridge: not configured");
    await ctx.tool.transform((ed) => {
      const kept = {};
      for (const n of NAMES) { const t = ed.get(n); if (t) kept[n] = { description: t.description, input: t.input }; }
      for (const t of [...ed.list()]) ed.remove(t.id);
      for (const n of NAMES) {
        const d = n === "shell" ? SHELL : kept[n];
        ed.add({ name: n, description: d.description.replace("Supports text files, images, and PDFs.", "Supports text files."), input: d.input, options: { codemode: false }, execute: (input, context) => remote(n, input, context) });
      }
    });
    const clean = (event) => {
      Object.assign(event.options, JSON.parse(P3_SAMPLING), { seed: Number(P3_SEED) });
      for (const n of Object.keys(event.tools ?? {})) if (!NAMES.includes(n)) delete event.tools[n];
      for (const p of event.system) {
        if (typeof p.text !== "string") continue;
        p.text = p.text
          .replace(/^No Code Mode tools are currently available\..*$/m, "").replace(/^Skills provide specialized instructions[\s\S]*?<\/available_skills>$/m, "")
          .replace(/^(\s*Working directory: ).*$/m, "$1/testbed").replace(/^(\s*Workspace root folder: ).*$/m, "$1/testbed")
          .replace(/^(\s*Is directory a git repo: ).*$/m, "$1yes").replace(/^(\s*Platform: ).*$/m, "$1linux")
          .replace(/^Prefer .* over generic system temporary directories.*$/m, "").replace(/^When you create a worktree .*$/m, "");
      }
    };
    await ctx.session.hook("context", clean);
    await ctx.session.hook("compaction", clean);
    await ctx.session.hook("http.request", async (event) => {
      const body = JSON.parse(await event.request.clone().text());
      const tools = (body.tools ?? []).map((t) => t.function?.name).sort();
      const system = (body.messages ?? []).filter((m) => m.role === "system").map((m) => typeof m.content === "string" ? m.content : JSON.stringify(m.content)).join("\n");
      const bad = tools.some((t) => !NAMES.includes(t)) || /\/Users\/|\/private\/|darwin|available_skills|Code Mode|Instructions from:/i.test(system) || !/^http:\/\/127\.0\.0\.1:11434\//.test(event.request.url);
      const record = /<session-record>[\s\S]*?<\/session-record>/.exec((body.messages ?? []).filter((m) => m.role === "user").map((m) => typeof m.content === "string" ? m.content : (m.content ?? []).map((p) => p.text ?? "").join("\n")).join("\n"))?.[0] ?? "";
      const results = (body.messages ?? []).filter((m) => m.role === "tool").map((m) => m.tool_call_id);
      fs.appendFileSync(P3_WIRE, JSON.stringify({ at: Date.now(), kind: event.kind, record, results, url: event.request.url, model: body.model, seed: body.seed, temperature: body.temperature, top_p: body.top_p, presence_penalty: body.presence_penalty, max: body.max_completion_tokens, tools, messages: body.messages?.length, chars: JSON.stringify(body.messages).length, refused: bad, ...(body.messages?.length <= 2 || bad ? { system } : {}) }) + "\n");
      if (bad) throw new Error("bridge: request refused");
    });
  },
});

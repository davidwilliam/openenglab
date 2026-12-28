import { Plugin } from "@opencode/plugin";
import { mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join, resolve } from "node:path";
import { hidden, render, short, span, telling, type Entry } from "./record.ts";

type State = { start: number; seen: number; at: number; entries: Entry[] };
const TOOLS = ["read", "edit", "write", "shell"];
const str = (x: unknown) => (typeof x === "string" ? x : undefined);
const int = (x: unknown) => (Number.isInteger(x) && (x as number) > 0 ? (x as number) : undefined);

function output(result: unknown): string {
  const content = (result as { content?: unknown } | undefined)?.content;
  if (typeof content === "string") return content;
  if (!Array.isArray(content)) return "";
  return content.map((p) => (typeof p === "string" ? p : str(p?.text) ?? "")).join("\n");
}

export default Plugin.define({
  id: "pcm-record",
  async setup(ctx) {
    if (!ctx.session) return;
    const max = int(ctx.options.maxChars) ?? 6000;
    const minutes = int(ctx.options.minutes); // the session's time limit, if it has one
    const given = str(ctx.options.ledger);
    const dir = given ? resolve(given) : join(process.env.XDG_STATE_HOME || join(homedir(), ".local", "state"), "pcm-record");
    try { mkdirSync(dir, { recursive: true }); } catch {}

    const states = new Map<string, State>();
    const file = (id: string) => join(dir, encodeURIComponent(id) + ".json");
    const stateOf = (id: string): State => {
      let s = states.get(id);
      if (s) return s;
      s = { start: Date.now(), seen: 0, at: 0, entries: [] };
      try {
        const d = JSON.parse(readFileSync(file(id), "utf8"));
        if (Number.isFinite(d.start) && Array.isArray(d.entries)) s = { start: d.start, seen: d.seen ?? 0, at: d.at ?? 0, entries: d.entries };
      } catch {}
      states.set(id, s);
      return s;
    };
    const save = (id: string, s: State) => {
      try { writeFileSync(file(id) + ".tmp", JSON.stringify(s)); renameSync(file(id) + ".tmp", file(id)); } catch {}
    };

    await ctx.tool.hook("execute.after", (event) => {
      if (event.status !== "completed" || !TOOLS.includes(event.tool)) return;
      const input = (event.input ?? {}) as Record<string, unknown>;
      const e: Entry = { key: `${String(event.messageID)}/${String(event.id)}`, call: String(event.id), tool: event.tool };
      if (event.tool === "shell") {
        const text = output(event.result).trimEnd();
        // "Exit code: 4" from OpenCode's shell; "(Exit code 4)" and "(Command stopped after 120 seconds)" from shells that report them so.
        const exit = /\(?(?:Exit code:? (-?\d+)|Command (stopped after [\d.]+ seconds))\)?$/i.exec(text);
        const lines = (exit ? text.slice(0, exit.index) : text).split("\n").filter((l) => l.trim() !== "");
        e.command = short(str(input.command) ?? "", 200);
        if (exit) e.exit = exit[1] !== undefined ? `exit ${exit[1]}` : exit[2];
        const last = telling(lines);
        if (last) e.last = short(last.trim(), 160);
      } else {
        e.path = str(input.path);
        if (event.tool === "read") {
          const lines = span(output(event.result));
          if (!lines) return; // a directory listing or an empty file
          [e.from, e.to] = lines;
        } else e.text = short(str(input.newString) ?? str(input.content) ?? "", 600);
      }
      const s = stateOf(event.sessionID);
      if (s.entries.some((x) => x.key === e.key)) return;
      s.entries.push(e);
      save(event.sessionID, s);
    });

    await ctx.session.hook("context", (event) => {
      const known = states.has(event.sessionID);
      const s = stateOf(event.sessionID);
      const gone = hidden(s.entries, event.messages as any);
      // The record changes only when the history loses calls, so the text stays the same between
      // summaries and the model server can reuse its prompt cache.
      if (gone.length !== s.seen) { s.seen = gone.length; s.at = Date.now(); save(event.sessionID, s); }
      else if (!known) save(event.sessionID, s);
      if (gone.length === 0) return;
      const used = Math.round((s.at - s.start) / 60000);
      const text = render(gone, max, minutes ? `Time used at the last summary: ${used} of ${minutes} minutes.` : undefined);
      const i = event.messages.findIndex((m) => m.role === "user");
      if (i < 0) return;
      const m = event.messages[i] as any;
      const content = typeof m.content === "string" ? [{ type: "text", text: m.content }] : [...m.content];
      event.messages[i] = Object.assign(Object.create(Object.getPrototypeOf(m)), m, { content: [...content, { type: "text", text }] });
    });
  },
});

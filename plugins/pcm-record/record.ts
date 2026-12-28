// Pure functions behind pcm-record: which tool calls a request no longer shows, and the text that lists them.

export type Entry = {
  key: string; // messageID/callID
  call: string; // the call ID the history uses
  tool: string;
  path?: string;
  from?: number; // first and last line of a read
  to?: number;
  text?: string; // new text of a change, shortened
  command?: string;
  exit?: string; // "exit 4" or "stopped after 120 seconds"
  last?: string; // last line of a command's output
};
type Part = { type?: string; id?: string };
type HistoryMessage = { role?: string; content?: string | ReadonlyArray<Part> };

export const short = (s: string, n: number) => (s.length <= n ? s : s.slice(0, n) + " [cut]");
const oneLine = (s: string) => s.replace(/\s*\n\s*/g, " ; ").trim();

// The entries whose results the history no longer carries. A call ID comes from the model and may
// repeat: with k results of an ID in the history, the last k entries with that ID are the visible ones.
export function hidden(entries: ReadonlyArray<Entry>, messages: ReadonlyArray<HistoryMessage>): Entry[] {
  const visible = new Map<string, number>();
  for (const m of messages) {
    if (m.role !== "tool" || !Array.isArray(m.content)) continue;
    for (const p of m.content as ReadonlyArray<Part>) {
      if (p.type === "tool-result" && typeof p.id === "string") visible.set(p.id, (visible.get(p.id) ?? 0) + 1);
    }
  }
  const out: Entry[] = [];
  for (let i = entries.length - 1; i >= 0; i--) {
    const left = visible.get(entries[i].call) ?? 0;
    if (left > 0) visible.set(entries[i].call, left - 1);
    else out.push(entries[i]);
  }
  return out.reverse();
}

// The output line that says most about a command: the last one that reports a test result or an
// exception, or else the last line.
export function telling(lines: ReadonlyArray<string>): string | undefined {
  const result = /^(OK|FAILED)\b|\b\d+ (passed|failed|errors?|tests? passed)\b|^(\w+\.)*\w*(Error|Exception)\b/;
  return [...lines].reverse().find((l) => result.test(l.trim())) ?? lines[lines.length - 1];
}

// First and last line of a read, from the line numbers in its output ("12: text").
export function span(output: string): [number, number] | undefined {
  const n = output.split("\n").flatMap((l) => { const m = /^\s*(\d+): ?/.exec(l); return m ? [Number(m[1])] : []; });
  return n.length ? [n[0], n[n.length - 1]] : undefined;
}

export function ranges(list: ReadonlyArray<readonly [number, number]>): string {
  const merged: Array<[number, number]> = [];
  for (const [a, b] of [...list].sort((x, y) => x[0] - y[0] || x[1] - y[1])) {
    const top = merged[merged.length - 1];
    if (top && a <= top[1] + 1) top[1] = Math.max(top[1], b);
    else merged.push([a, b]);
  }
  return merged.map(([a, b]) => (b === Infinity ? `${a} to end` : `${a}-${b}`)).join(", ");
}

const isChange = (e: Entry) => e.tool === "edit" || e.tool === "write";

// Adds lines while they fit in `room` characters and says how many entries were left out.
function fit(title: string, lines: ReadonlyArray<string>, room: number, what: string): string {
  if (lines.length === 0) return "";
  let used = title.length, n = 0;
  while (n < lines.length && used + lines[n].length + 1 <= room) used += lines[n++].length + 1;
  const rest = lines.length - n;
  return [title, ...lines.slice(0, n), ...(rest > 0 ? [`(${rest} more ${what} not shown)`] : [])].join("\n");
}

// The text for the model. `max` bounds the listed entries; headings and the omission notes come on top.
export function render(list: ReadonlyArray<Entry>, max: number, time?: string): string {
  if (list.length === 0) return "";
  const changes = new Map<string, Entry[]>();
  const reads = new Map<string, { spans: Array<[number, number]>; at: number }>();
  const lastChange = new Map<string, number>();
  list.forEach((e, i) => {
    const path = e.path ?? "(no path)";
    if (isChange(e)) { changes.set(path, [...(changes.get(path) ?? []), e]); lastChange.set(path, i); }
    if (e.tool === "read") {
      const r = reads.get(path) ?? { spans: [], at: i };
      r.spans.push([e.from ?? 1, e.to ?? Infinity]); r.at = i; reads.set(path, r);
    }
  });
  const changed = [...changes].map(([p, es]) => `- ${p}: ${es.length} change${es.length > 1 ? "s" : ""}`);
  const texts = [...changes].reverse().flatMap(([p, es]) => {
    const e = es[es.length - 1];
    return e.text ? [`- ${p}, new text of the last change:\n${e.text}`] : [];
  });
  const read = [...reads].sort((a, b) => b[1].at - a[1].at).map(([p, r]) =>
    `- ${p}: lines ${ranges(r.spans)}${(lastChange.get(p) ?? -1) > r.at ? " (changed after this read)" : ""}`);
  const commands = list.filter((e) => e.tool === "shell").reverse().map((e) =>
    `- ${oneLine(e.command ?? "") || "(empty command)"}${e.exit ? ` => ${e.exit}` : ""}${e.last ? ` => ${oneLine(e.last)}` : ""}`);
  const share = (tenths: number) => Math.floor((max * tenths) / 10);
  return [
    "<session-record>",
    "The history above was summarized. This record lists the tool calls that are no longer visible. It was taken from the calls themselves, so trust it where the summary disagrees. It does not track file changes made by shell commands.",
    ...(time ? [time] : []),
    fit("Files changed with edit or write:", changed, share(2), "files"),
    fit("Latest changes:", texts, share(3), "changes"),
    fit("Commands run, newest first:", commands, share(3), "commands"),
    fit("Files read, newest first:", read, share(2), "files"),
    "</session-record>",
  ].filter((s) => s !== "").join("\n");
}

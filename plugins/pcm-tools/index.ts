import { Plugin } from "@opencode/plugin";
import { mkdirSync, readFileSync, realpathSync, renameSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join, resolve, sep } from "node:path";
import { allowed, inScratch, isProtected } from "./scope.ts";

type Part = { type?: string; id?: string; name?: string; input?: { path?: unknown; command?: unknown }; result?: { type?: string } };
type HistoryMessage = { role?: string; content?: ReadonlyArray<Part> };

// Results that did not fail of the given tools whose input, in the matching call, satisfies the test.
function successesWith(messages: ReadonlyArray<HistoryMessage>, tools: ReadonlyArray<string>, test: (input: Part["input"]) => boolean) {
  const inputs = new Map<string, Part["input"]>();
  for (const message of messages) {
    if (message.role !== "assistant") continue;
    for (const part of message.content ?? []) {
      if (part.type === "tool-call" && typeof part.id === "string") inputs.set(part.id, part.input);
    }
  }
  let n = 0;
  for (const message of messages) {
    if (message.role !== "tool") continue;
    for (const part of message.content ?? []) {
      if (part.type !== "tool-result" || typeof part.name !== "string" || !tools.includes(part.name) || part.result?.type === "error") continue;
      if (test(typeof part.id === "string" ? inputs.get(part.id) : undefined)) n++;
    }
  }
  return n;
}

const realOr = (p: string) => { try { return realpathSync(p); } catch { return p; } };

// The macOS sandbox profile for a shell command: no writes in the project outside the scratch
// area, no links, which could make a scratch path name a file outside it, and no writes to the
// plugin's ledger.
function profile(root: string, scratch: ReadonlyArray<string>, ledger: string) {
  const quote = (p: string) => JSON.stringify(p);
  const real = realOr(root);
  const dirs = scratch.map((q) => real + "/" + q.split("/").filter((x) => x !== "" && x !== ".").join("/"));
  return (
    `(version 1)(allow default)(deny file-write* (subpath ${quote(real)}))` +
    dirs.map((d) => `(allow file-write* (subpath ${quote(d)}))`).join("") +
    `(deny file-write-create (vnode-type SYMLINK))(deny file-link)` +
    `(deny file-write* (subpath ${quote(ledger)}))`
  );
}

const shellQuote = (s: string) => "'" + s.replace(/'/g, "'\\''") + "'";

// The command a sandboxed shell call runs, recovered from the command the plugin gave OpenCode, or
// null when it is not of that form.
function unwrap(wrapped: string, prefix: string) {
  if (!wrapped.startsWith(prefix)) return null;
  const rest = wrapped.slice(prefix.length);
  if (rest.length < 2 || !rest.startsWith("'") || !rest.endsWith("'")) return null;
  const command = rest.slice(1, -1).split("'\\''").join("'");
  return shellQuote(command) === rest ? command : null;
}

// A non-negative integer option, or 0 when the option is malformed (fail closed).
const count = (x: unknown) => (Number.isInteger(x) && (x as number) >= 0 ? (x as number) : 0);
const strings = (x: unknown): string[] | null =>
  Array.isArray(x) && x.every((y) => typeof y === "string") ? (x as string[]) : null;

// True when the request history contains a result of one of the tools that did not fail.
// Denied or unavailable calls come back as error results and do not count.
function ran(messages: ReadonlyArray<HistoryMessage>, tools: ReadonlyArray<string>) {
  return messages.some(
    (message) =>
      message.role === "tool" &&
      (message.content ?? []).some(
        (part) =>
          part.type === "tool-result" &&
          typeof part.name === "string" &&
          tools.includes(part.name) &&
          part.result?.type !== "error",
      ),
  );
}

export default Plugin.define({
  id: "pcm-tools",
  async setup(ctx) {
    const configured: unknown = ctx.options.tools;
    const permitted = new Set<string>();

    // Validate entire configuration before adding any tools
    if (
      Array.isArray(configured) &&
      configured.every(
        (tool) => typeof tool === "string" && ["read", "write", "edit", "shell"].includes(tool),
      )
    ) {
      for (const tool of configured) {
        permitted.add(tool);
      }
    }

    // Registration is project-wide and permissions are still required
    await ctx.tool.transform((editor) => {
      const tools = [...editor.list()]; // Shallow copy to avoid live list issues
      for (const tool of tools) {
        if (!permitted.has(tool.id)) {
          editor.remove(tool.id);
        }
      }
    });

    // Per-session state lives in memory only between requests. Each request rebuilds it
    // from the history it carries (in agent mode, also from the ledger), so a restart, a
    // continued session or a fork keeps the limits, and an idle session can be forgotten.
    const contextSteps: Array<(event: any) => void | Promise<void>> = [];
    const forget: Array<(sessionID: string) => void> = [];

    // Agent mode: a budget of shell calls and changes per session, a command scope and protected
    // paths (formal/PCM/Agent.lean). It replaces the other modes and the single-change limit.
    const agent = ctx.options.budget !== undefined;
    if (agent) {
      const budget = (ctx.options.budget ?? {}) as { shell?: unknown; edits?: unknown; runs?: unknown };
      const commands = strings(ctx.options.commands) ?? [];
      const protect = strings(ctx.options.protect ?? []);
      const root: string = ctx.location?.project?.directory ?? "";
      // A malformed scratch option configures no scratch area, so every change counts.
      const scratch = (strings(ctx.options.scratch ?? []) ?? []).filter((q) => {
        const segs = q.split("/").filter((x) => x !== "" && x !== ".");
        return segs.length > 0 && segs.every((x) => x !== ".." && /^[A-Za-z0-9_.-]+$/.test(x));
      });
      const sandbox = ctx.options.sandbox === true;
      // Runs (commands the run patterns allow) use their own budget, and only under the sandbox.
      const runs = sandbox ? strings(ctx.options.runs ?? []) ?? [] : [];
      const limit = { shell: count(budget.shell), runs: runs.length ? count(budget.runs) : 0, edits: count(budget.edits) };
      const isRun = (command: unknown) => typeof command === "string" && allowed(runs, command);
      // The ledger: for each session, the calls that ran, by budget, written to a file when a call
      // completes (tool.execute.after). A compaction replaces earlier messages with a summary, so
      // the history a request carries can omit calls that ran; the ledger keeps them, also across a
      // restart. A fork starts with its parent's ledger.
      const configured = ctx.options.ledger;
      const ledgerGiven = typeof configured === "string" && configured !== "" ? resolve(configured)
        : join(process.env.XDG_STATE_HOME || join(homedir(), ".local", "state"), "pcm-tools");
      try { mkdirSync(ledgerGiven, { recursive: true }); } catch {}
      const ledgerDir = realOr(ledgerGiven);
      type Ledger = { shell: Set<string>; runs: Set<string>; edits: Set<string> };
      const ledgers = new Map<string, Ledger>();
      const ledgerFile = (sessionID: string) => join(ledgerDir, encodeURIComponent(sessionID) + ".json");
      const readLedger = (sessionID: string): Ledger | null => {
        try {
          const data = JSON.parse(readFileSync(ledgerFile(sessionID), "utf8"));
          const ids = (x: unknown) => new Set(strings(x) ?? []);
          return { shell: ids(data.shell), runs: ids(data.runs), edits: ids(data.edits) };
        } catch { return null; }
      };
      const saveLedger = (sessionID: string, l: Ledger) => {
        const file = ledgerFile(sessionID);
        try {
          writeFileSync(file + ".tmp", JSON.stringify({ shell: [...l.shell], runs: [...l.runs], edits: [...l.edits] }));
          renameSync(file + ".tmp", file);
        } catch {}
      };
      // One load per session, shared by concurrent callers.
      const loading = new Map<string, Promise<Ledger>>();
      const load = async (sessionID: string): Promise<Ledger> => {
        const stored = readLedger(sessionID);
        if (stored !== null) return stored;
        let l: Ledger = { shell: new Set(), runs: new Set(), edits: new Set() };
        try {
          const info: any = await (ctx.session as any)?.get?.({ sessionID });
          const parent = info?.fork?.sessionID;
          if (typeof parent === "string" && parent !== sessionID) {
            const p = ledgers.get(parent) ?? readLedger(parent);
            if (p) {
              l = { shell: new Set(p.shell), runs: new Set(p.runs), edits: new Set(p.edits) };
              saveLedger(sessionID, l);
            }
          }
        } catch {}
        return l;
      };
      const ledgerOf = async (sessionID: string): Promise<Ledger> => {
        const known = ledgers.get(sessionID);
        if (known) return known;
        if (!loading.has(sessionID)) loading.set(sessionID, load(sessionID).then((l) => { ledgers.set(sessionID, l); loading.delete(sessionID); return l; }));
        return loading.get(sessionID)!;
      };
      // A path in the ledger directory, as given or with symbolic links resolved.
      const inLedgerDir = (path: string) => {
        const p = resolve(root, path);
        return [ledgerGiven, ledgerDir].some((d) => p === d || p.startsWith(d + sep));
      };
      const wrapPrefix = () => "sandbox-exec -p " + shellQuote(profile(root, scratch, ledgerDir)) + " sh -c ";
      const outside = (path: unknown) => typeof path !== "string" || !inScratch(root, scratch, path);
      const counts = new Map<string, { shell: number; runs: number; edits: number }>();
      const of = (sessionID: string) => {
        if (!counts.has(sessionID)) counts.set(sessionID, { shell: 0, runs: 0, edits: 0 });
        return counts.get(sessionID)!;
      };

      // Rejects a command outside the patterns, a shell call in another directory and a change
      // to a protected path, before OpenCode evaluates the call. A malformed protect option
      // protects every path.
      await ctx.tool.hook("execute.before", (event) => {
        const input = (event.input ?? {}) as { command?: unknown; workdir?: unknown; path?: unknown };
        if (event.tool === "shell") {
          const here = input.workdir === undefined || input.workdir === "." || input.workdir === root;
          if (!here || typeof input.command !== "string" || !allowed(commands, input.command)) {
            throw new Error("PCM command outside the allowed commands");
          }
          // Runs the command in the sandbox. The transcript keeps the command the model sent.
          if (sandbox) {
            (event.input as { command: string }).command = wrapPrefix() + shellQuote(input.command);
          }
        }
        if (event.tool === "edit" || event.tool === "write") {
          if (typeof input.path !== "string" || protect === null || isProtected(root, protect, input.path) || inLedgerDir(input.path)) {
            throw new Error("PCM protected path");
          }
        }
      });

      await ctx.permission.hook("evaluate", (event) => {
        if (event.effect === "deny") return;
        const c = of(event.sessionID);
        if (event.action === "shell") {
          // The resource is the command as execute.before left it; a resource of another form
          // uses the shell budget.
          const resources: unknown[] = Array.isArray(event.resources) ? event.resources : [];
          const sent = resources.length === 1 && typeof resources[0] === "string"
            ? (sandbox ? unwrap(resources[0], wrapPrefix()) : resources[0]) : null;
          const k = isRun(sent) ? "runs" : "shell";
          if (c[k] >= limit[k]) {
            event.effect = "deny";
            event.message = k === "runs" ? "PCM run budget used" : "PCM shell budget used";
          } else c[k]++;
        } else if (event.action === "edit") {
          const resources: unknown[] = Array.isArray(event.resources) ? event.resources : [];
          if (resources.length > 0 && !resources.some(outside)) return;
          if (c.edits >= limit.edits) {
            event.effect = "deny";
            event.message = "PCM change budget used";
          } else c.edits++;
        }
      });

      // A completed call goes into the ledger under its budget. The command is the one the model
      // sent, recovered from the sandboxed form.
      await ctx.tool.hook("execute.after", async (event) => {
        if (event.status !== "completed") return;
        const input = (event.input ?? {}) as { command?: unknown; path?: unknown };
        let k: keyof Ledger | null = null;
        if (event.tool === "shell") {
          const command = typeof input.command === "string" && sandbox ? unwrap(input.command, wrapPrefix()) ?? input.command : input.command;
          k = isRun(command) ? "runs" : "shell";
        } else if ((event.tool === "edit" || event.tool === "write") && outside(input.path)) k = "edits";
        if (k === null) return;
        const l = await ledgerOf(event.sessionID);
        // The message ID is OpenCode's; the call ID comes from the model and may repeat.
        l[k].add(`${String(event.messageID)}/${String(event.id)}`);
        saveLedger(event.sessionID, l);
      });

      // A permission check reserves a unit, so the calls of one step cannot exceed the budget
      // together. No call is running while a request is assembled, so each request resets the
      // counts to the calls that ran: the larger of the ledger's count and the history's, so a call
      // that failed gives its unit back and a compaction gives none.
      contextSteps.push(async (event) => {
        const c = of(event.sessionID);
        const l = await ledgerOf(event.sessionID);
        c.shell = Math.max(l.shell.size, successesWith(event.messages ?? [], ["shell"], (input) => !isRun(input?.command)));
        c.runs = Math.max(l.runs.size, successesWith(event.messages ?? [], ["shell"], (input) => isRun(input?.command)));
        c.edits = Math.max(l.edits.size, successesWith(event.messages ?? [], ["edit", "write"], (input) => outside(input?.path)));
        // Shell stays offered while the shell or the run budget lasts; a call of a used budget is
        // denied above.
        if (c.shell >= limit.shell && c.runs >= limit.runs) delete event.tools.shell;
        // With a scratch area, write and edit stay offered; a change outside it is denied above.
        if (c.edits >= limit.edits && scratch.length === 0) {
          delete event.tools.edit;
          delete event.tools.write;
        }
      });
      forget.push((sessionID) => counts.delete(sessionID));
    }

    const pair =
      !agent &&
      permitted.size === 2 &&
      permitted.has("read") &&
      (permitted.has("edit") || permitted.has("write"));
    if (pair) {
      const first = permitted.has("write") ? "write" : "read";
      const second = permitted.has("write") ? "read" : "edit";
      const state = new Map<string, "waiting" | "next" | "done">();

      function expected(sessionID: string) {
        const current = state.get(sessionID);
        if (current === undefined) return first;
        if (current === "next") return second;
        return undefined;
      }

      await ctx.tool.hook("execute.after", async (event) => {
        if (!state.has(event.sessionID)) {
          if (event.tool === first && event.status === "completed") {
            state.set(event.sessionID, "waiting");
          }
          return;
        }

        const sessionState = state.get(event.sessionID);
        if (sessionState === "next" && event.tool === second && event.status === "completed") {
          state.set(event.sessionID, "done");
        }
      });

      contextSteps.push((event) => {
        if (ran(event.messages ?? [], [first]) && !state.has(event.sessionID)) {
          state.set(event.sessionID, "waiting");
        }
        if (state.get(event.sessionID) === "waiting") {
          state.set(event.sessionID, "next");
        }
        if (state.get(event.sessionID) === "next" && ran(event.messages ?? [], [second]) && wasAfter(event.messages ?? [], first, second)) {
          state.set(event.sessionID, "done");
        }

        const name = expected(event.sessionID);

        for (const key of Object.keys(event.tools)) {
          if (key !== name) {
            delete event.tools[key];
          }
        }
      });
      forget.push((sessionID) => state.delete(sessionID));

      await ctx.permission.hook("evaluate", (event) => {
        if (event.effect === "deny") return;

        if (event.action !== "read" && event.action !== "edit") return;

        const name = expected(event.sessionID);
        const expectedAction = name === "write" ? "edit" : name;

        if (event.action !== expectedAction) {
          event.effect = "deny";
          event.message = "PCM tool out of order";
        }
      });
    }

    if (!agent && ctx.options.singleShell === true && permitted.size === 1 && permitted.has("shell")) {
      const usedSessionIDs = new Set<string>();

      await ctx.permission.hook("evaluate", (event) => {
        // First permission check consumes the slot even on failure
        if (event.action !== "shell" || event.effect === "deny") return;

        if (usedSessionIDs.has(event.sessionID)) {
          event.effect = "deny";
          event.message = "PCM single-command limit reached";
        } else {
          usedSessionIDs.add(event.sessionID);
        }
      });

      // reporting: "exact" drops the No output. convention (experimental, Part 2).
      const report =
        ctx.options.reporting === "exact"
          ? "Report the command output exactly as the tool returned it, character for character, and report a real command failure faithfully."
          : "Report only the command output verbatim. Use the words No output. when the shell result is empty with exit code zero, and report a real command failure faithfully.";
      contextSteps.push((event) => {
        if (ran(event.messages ?? [], ["shell"])) usedSessionIDs.add(event.sessionID);
        if (usedSessionIDs.has(event.sessionID)) {
          delete event.tools.shell;
          event.system.push({ type: "text", text: report });
        }
      });
      forget.push((sessionID) => usedSessionIDs.delete(sessionID));
    }

    const used = new Set<string>();
    if (!agent) await ctx.permission.hook("evaluate", (event) => {
      // First evaluation per session consumes the slot, even if the tool fails later
      if (event.action !== "edit" || event.effect === "deny") return;
      if (used.has(event.sessionID)) {
        event.effect = "deny";
        event.message = "PCM single-change limit reached";
      } else {
        used.add(event.sessionID);
      }
    });
    if (!agent) {
      contextSteps.unshift((event) => {
        if (ran(event.messages ?? [], ["edit", "write"])) used.add(event.sessionID);
      });
      forget.push((sessionID) => used.delete(sessionID));
    }

    // Every request offers only configured tools. OpenCode adds some tools after the transform
    // above, such as the code-mode tool `execute`, so the transform alone does not remove them.
    contextSteps.unshift((event) => {
      for (const key of Object.keys(event.tools)) if (!permitted.has(key)) delete event.tools[key];
    });

    if (ctx.session) {
      await ctx.session.hook("context", async (event) => {
        for (const step of contextSteps) await step(event);
      });
      await ctx.session.hook("experimental.idle", (event) => {
        for (const drop of forget) drop(event.sessionID);
      });
    }
  },
});

// True when a successful result of `second` follows a successful result of `first`.
function wasAfter(messages: ReadonlyArray<HistoryMessage>, first: string, second: string) {
  let seenFirst = false;
  for (const message of messages) {
    if (message.role !== "tool") continue;
    for (const part of message.content ?? []) {
      if (part.type !== "tool-result" || part.result?.type === "error") continue;
      if (part.name === first) seenFirst = true;
      else if (part.name === second && seenFirst) return true;
    }
  }
  return false;
}

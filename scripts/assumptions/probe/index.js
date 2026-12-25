import { Plugin } from "@opencode/plugin";
import fs from "node:fs/promises";
import path from "node:path";

// Test-only: records, for each model request, the history as plugins see it, and the process
// that loaded the plugin. Changes nothing.
export default Plugin.define({
  id: "openenglab-assumption-probe",
  async setup(ctx) {
    const out = path.join(ctx.location.project.directory, "probe.jsonl");
    await ctx.session.hook("context", async (event) => {
      const results = event.messages.flatMap((m) => (m.role === "tool" ? (m.content ?? []) : []))
        .filter((p) => p.type === "tool-result").map((p) => ({ name: p.name, type: p.result?.type }));
      await fs.appendFile(out, JSON.stringify({ pid: process.pid, sessionID: event.sessionID, tools: Object.keys(event.tools), results }) + "\n");
    });
  },
});

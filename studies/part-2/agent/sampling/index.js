import { Plugin } from "@opencode/plugin";
import fs from "node:fs/promises";
import path from "node:path";

// Trial-only: fixes temperature and seed for a session and records what reached the wire.
export default Plugin.define({
  id: "oel-sampling",
  async setup(ctx) {
    const file = path.join(ctx.location.project.directory, "sampling.json");
    await ctx.session.hook("context", async (event) => {
      const s = JSON.parse(await fs.readFile(file, "utf8"));
      event.options.temperature = s.temperature;
      event.options.seed = s.seed;
    });
    await ctx.session.hook("http.request", async (event) => {
      try {
        if (event.kind !== "primary") return;
        const body = JSON.parse(await event.request.clone().text());
        if (!Array.isArray(body.messages)) return;
        const rec = { sessionID: event.sessionID, url: event.request.url, temperature: body.temperature, seed: body.seed,
          messages: body.messages.length, tools: (body.tools ?? []).map((t) => t.function?.name) };
        await fs.appendFile(path.join(ctx.location.project.directory, "wire.jsonl"), JSON.stringify(rec) + "\n");
      } catch {}
    });
  },
});

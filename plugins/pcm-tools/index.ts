import { Plugin } from "@opencode/plugin";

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

    if (
      permitted.size === 2 &&
      permitted.has("read") &&
      (permitted.has("edit") || permitted.has("write"))
    ) {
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

      await ctx.session.hook("context", (event) => {
        if (state.get(event.sessionID) === "waiting") {
          state.set(event.sessionID, "next");
        }

        const name = expected(event.sessionID);

        for (const key of Object.keys(event.tools)) {
          if (key !== name) {
            delete event.tools[key];
          }
        }
      });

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

    if (ctx.options.singleShell === true && permitted.size === 1 && permitted.has("shell")) {
      const usedSessionIDs = new Set<string>();

      await ctx.permission.hook("evaluate", (event) => {
        // First permission check consumes the slot even on failure and state resets at plugin reload
        if (event.action !== "shell" || event.effect === "deny") return;

        if (usedSessionIDs.has(event.sessionID)) {
          event.effect = "deny";
          event.message = "PCM single-command limit reached";
        } else {
          usedSessionIDs.add(event.sessionID);
        }
      });

      await ctx.session.hook("context", (event) => {
        if (usedSessionIDs.has(event.sessionID)) {
          delete event.tools.shell;
          event.system.push({
            type: "text",
            text: "Report only the command output verbatim. Use the words No output. when the shell result is empty with exit code zero, and report a real command failure faithfully.",
          });
        }
      });
    }

    const used = new Set<string>();
    await ctx.permission.hook("evaluate", (event) => {
      // Plugin-lifetime set to track first evaluation per session, even if tool fails later
      if (event.action !== "edit" || event.effect === "deny") return;
      if (used.has(event.sessionID)) {
        event.effect = "deny";
        event.message = "PCM single-change limit reached";
      } else {
        used.add(event.sessionID);
      }
    });
  },
});

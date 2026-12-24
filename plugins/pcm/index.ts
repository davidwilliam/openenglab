import { Plugin } from "@opencode/plugin";
import fs from "node:fs/promises";
import path from "node:path";

// options.models lists provider/model IDs. Omitted: the original Qwen target.
// Malformed: the plugin registers nothing, so a typo cannot widen its scope.
function targetModels(option: unknown): string[] | undefined {
  if (option === undefined) return ["ollama/qwen3-coder:30b"];
  if (!Array.isArray(option) || option.length === 0) return undefined;
  return option.every((m) => typeof m === "string" && /^[^/\s]+\/\S+$/.test(m)) ? option : undefined;
}

export default Plugin.define({
  id: "pcm",
  async setup(ctx) {
    // No filesystem operations at setup, only inside context callback
    const models = targetModels(ctx.options?.models);
    if (!models) return;
    const sessionCounters = new Map<string, number>();

    await ctx.session.hook("context", async (event) => {
      try {
        // Only observe requests to the configured models
        if (!models.includes(event.model.providerID + "/" + event.model.id)) {
          return;
        }

        // Get or initialize session counter and increment synchronously
        const sessionId = event.sessionID;
        const currentCount = (sessionCounters.get(sessionId) ?? 0) + 1;
        sessionCounters.set(sessionId, currentCount);

        // Process system parts - always an array of {type:"text",text:string, metadata?: Record<string,unknown>}
        let systemPromptLength = 0;
        const instructionSources: Array<{key: string, length: number}> = [];

        if (event.system) {
          for (const part of event.system) {
            if (part.type !== "text" || typeof part.text !== "string") {
              continue;
            }

            systemPromptLength += part.text.length;

            // Narrow metadata.experimental as a non-null object with an instructions property that is an array
            if (!part.metadata?.experimental || typeof part.metadata.experimental !== "object") {
              continue;
            }

            const experimental = part.metadata.experimental;
            if (!("instructions" in experimental) || !Array.isArray(experimental.instructions)) {
              continue;
            }

            for (const instruction of experimental.instructions) {
              if (typeof instruction === "object" && instruction !== null &&
                  typeof instruction.key === "string" && typeof instruction.text === "string") {
                instructionSources.push({
                  key: instruction.key,
                  length: instruction.text.length
                });
              }
            }
          }
        }

        // Record metrics
        const metrics = {
          timestamp: new Date().toISOString(),
          sessionId,
          invocationNumber: currentCount,
          provider: event.model.providerID,
          model: event.model.id,
          systemPartsCount: event.system.length,
          systemPromptCharacterCount: systemPromptLength,
          instructionSources,
          messagesCount: event.messages.length,
          toolsCount: Object.keys(event.tools).length
        };

        // Create observability directory and write to JSON Lines file
        const observabilityDir = path.join(ctx.location.project.directory, "local", "observability");
        await fs.mkdir(observabilityDir, { recursive: true, mode: 0o700 });
        const filePath = path.join(observabilityDir, "pcm-events.jsonl");
        await fs.appendFile(filePath, JSON.stringify(metrics) + "\n", { mode: 0o600 });
      } catch {
        // Logging failures must not interrupt inference
        // We silently ignore errors to ensure no interruption of inference
      }

      // No return needed - void hook with no mutation
    });
  }
});

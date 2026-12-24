import { Plugin } from "@opencode/plugin";

// options.models lists provider/model IDs. Omitted: the original Qwen target.
// Malformed: the plugin registers nothing, so a typo cannot widen its scope.
function targetModels(option: unknown): string[] | undefined {
  if (option === undefined) return ["ollama/qwen3-coder:30b"];
  if (!Array.isArray(option) || option.length === 0) return undefined;
  return option.every((m) => typeof m === "string" && /^[^/\s]+\/\S+$/.test(m)) ? option : undefined;
}

function filteredText(text: string, instructions: unknown): string | undefined {
  if (!Array.isArray(instructions) || instructions.length < 3) return undefined;

  const keys: string[] = [];
  const texts: string[] = [];

  for (let i = 0; i < instructions.length; i++) {
    const item = instructions[i];
    if (typeof item !== "object" || item === null) return undefined;
    if (!("key" in item) || !("text" in item)) return undefined;
    const { key, text: itemText } = item;
    if (typeof key !== "string" || typeof itemText !== "string") return undefined;
    if (key.length === 0 || itemText.length === 0) return undefined;

    keys.push(key);
    texts.push(itemText);
  }

  if (keys[0] !== "core/codemode" || keys[1] !== "core/skill-guidance") return undefined;

  for (let i = 2; i < keys.length; i++) {
    if (keys[i] === "core/codemode" || keys[i] === "core/skill-guidance") return undefined;
  }

  const combinedText = texts.join("\n\n");
  if (text !== combinedText) return undefined;

  // slice keeps the following newlines, matching the earlier proxy output
  return text.slice(texts[0].length + 2 + texts[1].length);
}

export default Plugin.define({
  id: "pcm-filter",
  async setup(ctx) {
    const models = targetModels(ctx.options?.models);
    if (!models) return;
    await ctx.session.hook("context", async (event) => {
      if (!models.includes(event.model.providerID + "/" + event.model.id)) {
        return;
      }

      let candidateIndex: number | null = null;
      let instructions: unknown = null;

      for (let i = 0; i < event.system.length; i++) {
        const part = event.system[i];
        const experimental = part.metadata?.experimental;

        if (
          typeof experimental === "object" &&
          experimental !== null &&
          "instructions" in experimental
        ) {
          if (candidateIndex !== null) {
            return;
          }
          candidateIndex = i;
          instructions = experimental.instructions;
        }
      }

      if (candidateIndex === null || instructions === null) {
        return;
      }

      const result = filteredText(event.system[candidateIndex].text, instructions);

      if (result !== undefined) {
        event.system[candidateIndex] = {
          ...event.system[candidateIndex],
          text: result,
        };
      }
    });
  },
});

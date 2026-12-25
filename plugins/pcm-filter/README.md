# PCM native filter

Experimental opt-in OpenCode 2.6.7 plugin that runs on the model context for the agent loop and tool continuations. By default it acts only on `ollama/qwen3-coder:30b`. To use another model, list provider and model IDs in `options.models`, for example `{"package": "../openenglab/plugins/pcm-filter", "options": {"models": ["ollama/qwen3-coder:30b"]}}`. A malformed list disables the plugin instead of widening its scope. Leaves titles, compaction, messages, tool definitions and source metadata untouched. No logging.

Only one system part may carry `metadata.experimental.instructions`. All entries require nonempty key and text strings. At least three sources. Exact keys `core/codemode` and `core/skill-guidance` must be first and second, unique, in order. Live part text must equal all source texts joined by two newlines. Otherwise skip the edit. Remove only both source texts and separator between them, retaining the following newlines. This matches the output of the proxy used in the [earlier research](../../docs/research/002-native-filtering-and-tool-calls.md), which is not part of this repository. The remaining instructions stay intact.

## Try the filter in a disposable project

When working with a disposable project that sits alongside your `openenglab` checkout, begin by backing up your existing `opencode.json` file to preserve all current settings. Merge the native configuration entries provided below into this file while keeping any unrelated configurations intact.

```json
{
  "plugins": ["../openenglab/plugins/pcm-filter"],
  "providers": {
    "ollama": {
      "settings": {
        "baseURL": "http://127.0.0.1:11434/v1"
      }
    }
  }
}
```

The test must begin with a fresh `opencode --standalone` session to ensure isolation. After testing, restore the original configuration and verify the settings are correctly applied. Removing Code Mode and Skills guidance may affect these features.

## Check a tool sequence

The Node 20 CLI script at [`scripts/check-opencode-run.mjs`](../../scripts/check-opencode-run.mjs) reads a single JSONL stream from the `opencode run --format json` command. It takes positional arguments that specify the expected tools in their exact order, including repeated tool names. The script exits with code 0 when all expected tool calls complete successfully and the final stop occurs, returns code 1 for any rejection due to mismatches, and uses code 2 to indicate incorrect usage of the command.

```bash
set -o pipefail
opencode run --standalone --archived --format json --model ollama/qwen3-coder:30b --title "Read check" "Use read exactly once to open README.md. Reply with its first line. Do not use other tools." | node ../openenglab/scripts/check-opencode-run.mjs read
```

This check only validates the event sequence. The checker validates assistant text by rejecting any opening or closing `function`, `parameter`, and `tool_call` tags even when they appear inside examples. It runs after execution. Restrict permissions beforehand and check actual file contents.

## Tests

From the repository root, run `npm ci` once with Node.js 24, then `npm test` and `npm run typecheck`. The filter tests are in [filter.test.mjs](filter.test.mjs).

Run `npm run test:scripts` from the root to test the checker on Node 20 or later versions. The script reads only a finite OpenCode 2.6.7 JSONL stream during validation. The checker never executes any text content during the verification process.

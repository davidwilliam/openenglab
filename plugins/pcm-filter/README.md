# PCM native filter

Experimental opt-in OpenCode 2.6.7 plugin that runs only on `ollama/qwen3-coder:30b` context for the agent loop and tool continuations. Leaves titles, compaction, messages, tool definitions and source metadata untouched. No logging.

Only one system part may carry `metadata.experimental.instructions`. All entries require nonempty key and text strings. At least three sources. Exact keys `core/codemode` and `core/skill-guidance` must be first and second, unique, in order. Live part text must equal all source texts joined by two newlines. Otherwise skip the edit. Remove only both source texts and separator between them, retaining following newlines for proxy compatibility. The remaining instructions stay intact.

## Try the filter in a disposable project

When working with a disposable project that sits alongside your `oel` directory, begin by backing up your existing `opencode.json` file to preserve all current settings. Merge the native configuration entries provided below into this file while keeping any unrelated configurations intact.

```json
{
  "plugins": ["../oel/plugins/pcm-filter"],
  "providers": {
    "ollama": {
      "settings": {
        "baseURL": "http://127.0.0.1:11434/v1"
      }
    }
  }
}
```

For proxy comparison testing, remove the filter entry from your configuration and select the active proxy endpoint at `http://127.0.0.1:11435/v1`. Never stack both filters.

The test must begin with a fresh `opencode --standalone` session to ensure isolation. After testing, restore the original configuration and verify the settings are correctly applied. Removing Code Mode and Skills guidance may affect these features.

## Check a tool sequence

The Node 20 CLI script at [`scripts/check-opencode-run.mjs`](../../scripts/check-opencode-run.mjs) reads a single JSONL stream from the `opencode run --format json` command. It takes positional arguments that specify the expected tools in their exact order, including repeated tool names. The script exits with code 0 when all expected tool calls complete successfully and the final stop occurs, returns code 1 for any rejection due to mismatches, and uses code 2 to indicate incorrect usage of the command.

```bash
set -o pipefail
opencode run --standalone --archived --format json --model ollama/qwen3-coder:30b --title "Read check" "Use read exactly once to open README.md. Reply with its first line. Do not use other tools." | node scripts/check-opencode-run.mjs read
```

This check only validates the event sequence. The checker validates assistant text by rejecting any opening or closing `function`, `parameter`, and `tool_call` tags even when they appear inside examples. It runs after execution. Restrict permissions beforehand and check actual file contents.

## Isolated checks

Use Node 24 with npm from the repository root.

```sh
(
set -e
dir=$(mktemp -d)
cp plugins/pcm-filter/index.ts plugins/pcm-filter/filter.test.mjs "$dir"
cd "$dir"
npm install --ignore-scripts --no-audit --no-fund --save-exact @opencode/plugin@2.6.7 @types/node@24.10.1 @types/json-schema@7.0.15 typescript@6.0.3
npm pkg set type=module
./node_modules/.bin/tsc --strict --noEmit --target esnext --module preserve --moduleResolution bundler --types node index.ts
node --test filter.test.mjs
)
```

Run `node --test scripts/check-opencode-run.test.mjs` from the root to test the checker on Node 20 or later versions. The script reads only a finite OpenCode 2.6.7 JSONL stream during validation. The checker never executes any text content during the verification process.

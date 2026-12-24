# PCM observer

This OpenCode context hook monitors the agent loop and tool continuations for the `ollama/qwen3-coder:30b` model. It observes invocations without altering requests or changing the original prompt. The system records one JSON line per matching invocation in `local/observability/pcm-events.jsonl` under the active project root.

The hook tracks invocation counts before proxy filtering occurs. All text lengths use UTF-16 code units. This observer operates separately from title generation and compaction hooks.

## Log format

| Field Name | Meaning |
|------------|---------|
| `timestamp` | ISO 8601 formatted timestamp |
| `sessionId` | Session identifier |
| `invocationNumber` | Starts at 1 and increments for each matching invocation per session in memory, resets on plugin reload |
| `provider` | Provider ID |
| `model` | Model ID |
| `systemPartsCount` | Number of system parts |
| `systemPromptCharacterCount` | Sum of lengths of system text |
| `instructionSources` | Ordered list of `{key, length}` from each part's `metadata.experimental.instructions`. Preserve duplicates across parts, skip malformed entries, empty when absent |
| `messagesCount` | Message count |
| `toolsCount` | Number of tool keys |

The PCM observer log contains sensitive information including session IDs and source keys, so readers must keep this log private. This log excludes prompt and message text, tool arguments, tool results, and credentials.

## Disposable project validation

1. OpenCode 2.6.7 V2 automatically discovers project plugins in `.opencode/plugins/` while the project-root directory `plugins/pcm` requires explicit registration.

2. If `plugins/pcm` exists in a disposable project add `"./plugins/pcm"` to the `plugins` array in that project's `opencode.json` and restart OpenCode. Use a relative path to the actual plugin directory if it lives elsewhere.

3. Run `ollama/qwen3-coder:30b` with a real tool call. Check for fresh JSONL records with the correct session ID and increasing invocation numbers for the initial request and continuation. A response with no fresh rows fails validation. Directory and append errors are silently ignored so inference can continue, leaving gaps.

4. Remove that `plugins` entry and restart to unload the observer.

## Isolated checks

Use Node 24 with npm from the repository root.

```sh
(
set -e
dir=$(mktemp -d)
cp plugins/pcm/index.ts plugins/pcm/observer.test.mjs "$dir"
cd "$dir"
npm install --ignore-scripts --no-audit --no-fund --save-exact @opencode/plugin@2.6.7 @types/node@24.10.1 @types/json-schema@7.0.15 typescript@6.0.3
npm pkg set type=module
./node_modules/.bin/tsc --strict --noEmit --target esnext --module preserve --moduleResolution bundler --types node index.ts
node --test observer.test.mjs
)
```

# PCM observer

This OpenCode context hook monitors the agent loop and tool continuations. By default it acts only on `ollama/qwen3-coder:30b`. To use another model, list provider and model IDs in `options.models`, for example `{"package": "../openenglab/plugins/pcm", "options": {"models": ["ollama/qwen3-coder:30b"]}}`. A malformed list disables the plugin instead of widening its scope. It observes invocations without altering requests or changing the original prompt. The system records one JSON line per matching invocation in `local/observability/pcm-events.jsonl` under the active project root.

The hook records each request as OpenCode assembles it, before any external filtering. All text lengths use UTF-16 code units. This observer operates separately from title generation and compaction hooks.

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

## Tests

From the repository root, run `npm ci` once with Node.js 24, then `npm test` and `npm run typecheck`. The observer tests are in [observer.test.mjs](observer.test.mjs).

# PCM session record

Opt-in OpenCode 2.6.7 plugin. When a session outgrows its context, OpenCode replaces the earlier messages with a summary and the results of the earlier tool calls disappear. This plugin records the completed `read`, `edit`, `write` and `shell` calls outside the history. After a summary it adds a text to the first user message that lists the calls the request no longer carries:

- files changed, with the number of changes and the new text of the last one
- commands run, with the exit status and the output line that says most about the result
- files read, with the line ranges returned and whether the file changed afterwards
- the time used at the last summary, if a limit is configured

Requests are unchanged until the history loses a call. Between two summaries the text stays the same, so the model server can reuse its prompt cache.

## Configuration

```json
{
  "plugins": [
    { "package": "../openenglab/plugins/pcm-record", "options": { "maxChars": 6000, "minutes": 50 } }
  ]
}
```

| Option | Meaning | Default |
| --- | --- | --- |
| `maxChars` | Size of the listed entries, in characters. Headings and the notes on omitted entries come on top. | 6000 |
| `minutes` | Time limit of the session, only used to state the time used. | none |
| `ledger` | Folder for the recorded calls, one JSON file per session. | `$XDG_STATE_HOME/pcm-record` or `~/.local/state/pcm-record` |

The ledger holds shortened commands, one output line per command and the beginning of changed text. Treat it as private if the session is.

## Limits

- Changes made by shell commands are not tracked, and the record says so.
- Failed calls, searches and directory listings are not recorded.
- An entry that does not fit is counted, not shown.
- The record gives the model information. It does not make the model use it.

## What is proved

[`formal/PCM/Record.lean`](../../formal/PCM/Record.lean) proves, for a Lean model of `record.ts`, that every recorded call still has a result with its ID in the history, is stated in the record, or is counted among the lines left out, and that every listed change, read and command is a recorded call. `scripts/differential.mjs --design record` compares the model with the code. The hooks in `index.ts` and OpenCode itself are outside the proof. See [guarantee G14](../../formal/README.md).

## Tests

From the repository root, run `npm ci` once with Node.js 24, then `npm test` and `npm run typecheck`.

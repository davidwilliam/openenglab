# PCM tools

The experimental OpenCode 2.6.7 plugin applies to all agents and models in a project when enabled. It is designed to execute a single, targeted modification to one file during a fresh standalone session.

`options.tools` is an array with exact allowed IDs `read`, `write`, `edit`, `shell`. Any invalid entry, missing array or empty list removes all entries from the registry at transform time. Duplicates collapse. Keep restrictive permissions and policies.

For the exact pair `read` with `edit`, expose `read` first then `edit`, while for `write` with `read`, expose `write` then `read`, and the pair order in configuration is irrelevant. Only successful execution of the first tool followed by a later context hook can unlock the second tool, and after both successes occur, no tools remain visible. Other combinations have no specific ordering requirements.

Write and edit share the `edit` permission. First non-denied `edit` permission evaluation consumes the session slot even if it asks for approval or the operation fails. Later `edit` checks are denied. The plugin also reads each request's history, so a change or tool step that already ran still counts after a restart, a continued session or a fork. A call that failed before the restart does not, because only results without an error count. The plugin forgets a session when it goes idle and rebuilds its state from the history of the next request. Outside agent mode, the hook does not restrict shell commands or validate target paths. Restrict `read` and `edit` to the same single file through configuration. Plugin is not a sandbox.

Every request offers only configured tools. OpenCode adds some tools after the registry transform, such as the code-mode tool `execute`; the plugin removes those from each request as well.

## Disposable project

- Use [verify](examples/verify.json) to create and read a new `pcm-trial.txt` file
- Use [write](examples/write.json) to create `pcm-trial.txt` without verification
- Use [edit](examples/edit.json) to read and modify an existing `pcm-trial.txt` file

Install the chosen example as `opencode.json` in a fresh disposable Git project beside your openenglab checkout. Execute with direct Ollama at 127.0.0.1 port 11434. Check actual files before retries. The [checker](../../scripts/check-opencode-run.mjs) with `--sequential` rejects same-step tool calls after execution.

The following command uses the `verify` example to create and check a new file.

```zsh
(
  set -e
  events=$(mktemp)
  opencode run --standalone --archived --format json --model ollama/qwen3-coder:30b --title "OpenEngLab PCM trial" 'Call write once on pcm-trial.txt with content ORCHID-42 now. Wait for its result before doing anything else. After success, verify the file using the newly available tool. Use only one tool call per step and no introductory text. Respond DONE after verification.' > "$events"
  node ../openenglab/scripts/check-opencode-run.mjs --sequential write read < "$events"
  cat pcm-trial.txt
)
```

## Single-command trial

The `singleShell` experimental option in OpenCode pcm-tools controls shell permission evaluation limits. When enabled (set to `true`) and the tools list contains only `shell`, at most one non-denied shell permission evaluation is allowed per session. On the next request, the plugin removes the shell tool and asks the model to report the result. The plugin leaves the command output unchanged. With `"reporting": "exact"`, the reporting instruction asks for the output exactly as the tool returned it instead of using the `No output.` convention. This option is experimental and is being measured in Part 2. The limit holds when the session is continued later or forked, because a shell result in the history counts as the one call. A denied or unavailable call returns an error result and does not count. Explicit command allowlists must still be maintained.

Once you've created a new Git repository next to your `openenglab` checkout, copy the [shell example](examples/shell.json) profile into it as `opencode.json`, add an untracked `README.md` file, and write the test instruction into `AGENTS.md`.

```text
For a request to run one command, call shell exactly once with that command and no introductory text. Wait for the result. A successful command with empty stdout is a complete result. If it prints nothing, reply "No output." Otherwise return only its output. If it fails, report the failure. Stop after that single call. Never run follow-up checks or print tool-call markup.
```

```zsh
(
  set -o pipefail
  events=$(mktemp)
  echo "Events will be logged to: $events"
  opencode run --standalone --archived --agent build --title 'OpenEngLab shell trial' --format json --model ollama/qwen3-coder:30b 'Use the shell tool to execute git ls-files.' | tee "$events" | node ../openenglab/scripts/check-opencode-run.mjs --sequential shell
)
```

Verify stdout and exit status independently.

## Agent mode

Setting `options.budget` turns on agent mode, which replaces the pair, single-command and single-change rules. It is experimental and is being measured in Part 2.

```json
{
  "package": "../openenglab/plugins/pcm-tools",
  "options": {
    "tools": ["read", "edit", "write", "shell"],
    "budget": { "shell": 8, "edits": 3, "runs": 16 },
    "commands": ["node --test *", "git diff", "node scratch/*"],
    "runs": ["node scratch/*"],
    "protect": ["tests/"],
    "scratch": ["scratch/"],
    "sandbox": true
  }
}
```

- `budget.shell` and `budget.edits` limit the shell calls and the changes (write or edit) that run per session. A permission check that is not denied reserves a unit, so the calls of one step cannot exceed the budget together. Each request resets the counts to the calls that ran, the larger of what its history and the ledger show, so a call that failed gives its unit back and the limits hold after a compaction, a restart, a continued session or a fork. A tool whose budget is used is no longer offered, except write and edit while a scratch area is configured, and shell while the run budget lasts.
- `commands` lists the allowed shell commands. A command may contain only letters, digits, `-_./:,+@%` and single spaces, so redirections, pipes, separators, substitutions, quotes and globs are rejected. Its words must equal a pattern's words, and a pattern ending in `*` also accepts further words that do not start with `-`. A pattern whose last word ends in `*` after other characters, such as `node scratch/*`, accepts exactly one further word that extends that word and has no `..` segment. A shell call with a `workdir` other than the project root is rejected. Without `commands`, no shell command is allowed.
- `protect` lists path prefixes that write and edit may not touch. Paths are resolved against the project root, normalized and compared without case, because macOS file systems are usually case-insensitive. A path with a character outside ASCII counts as protected.
- `scratch` lists path prefixes for files the agent writes to try code. A change to a path strictly below one of them does not use the change budget, and write and edit stay offered after the budget is used; a change elsewhere is then denied. Paths are resolved and normalized but compared with case, so a name that differs only in case counts as a change. A malformed `scratch` configures no scratch area.
- `sandbox: true` runs each allowed shell command under the macOS sandbox (`sandbox-exec`) with a profile that denies writes in the project outside the scratch area, the creation of links and writes to the ledger. The transcript and the history keep the command the model sent.
- `runs` lists command patterns, in the form of `commands`, for runs: commands such as `node scratch/check.mjs` that use `budget.runs` instead of `budget.shell`. A run must also be allowed by `commands`. Runs apply only with `sandbox: true`; without it, or without `runs`, every shell command uses the shell budget. Shell stays offered while either budget lasts, and a command whose budget is used is denied at the permission check. There the plugin recovers the command the model sent from the sandboxed command OpenCode evaluates; a resource of another form uses the shell budget.
- `ledger` names the directory of the ledger, default `$XDG_STATE_HOME/pcm-tools` or `~/.local/state/pcm-tools`. The ledger holds one file per session with the calls that ran, by budget, written in `tool.execute.after` when a call completes. When the context overflows, OpenCode compacts the session: it replaces the earlier messages with a summary, and the next request's history no longer shows the calls before it. The ledger keeps them, also across a restart, and a fork starts with its parent's ledger, so a fork's budget can be smaller than its history alone would give. Write and edit may not touch the ledger directory.

The command and path checks run in `tool.execute.before`, on the call's raw input, so they do not depend on how OpenCode's permission rules match. Malformed options fail closed: a malformed budget is zero, and a malformed `protect` protects every path. Without `sandbox`, the checks cover the tools, not the programs a command runs: `node --test` runs code the agent may have changed, so verify protected files independently after a run. With it, that code cannot write in the project outside the scratch area; verifying protected files afterwards remains a useful second check. The guarantees and their proofs are in [formal/](../../formal/README.md).

## Tests

From the repository root, run `npm ci` once with Node.js 24, then `npm test` and `npm run typecheck`. The plugin tests are in [tools.test.mjs](tools.test.mjs). They use simulated hooks and do not start a model.

# Open Engineering Lab

I am testing whether OpenCode and open-weight models running on a laptop can replace Claude Code in daily engineering work without reducing software quality or increasing the need for human intervention. This repository contains the OpenCode plugins and verification tools for the experiment.

**Maintainer** [David William Silva](https://www.davidwsilva.com/)

## What can you do today?

Install OpenCode and Ollama, download Qwen3-Coder and configure OpenCode to run the model locally. With progressive context management (PCM), you can limit the tools available to the model and run individual shell commands in fresh sessions. I tested source searches, file comparisons, syntax checks, Git diffs and two Node.js test suites.

The [sample configuration](plugins/pcm-tools/examples/shell-22.json) permits 22 specific commands. The optional `singleShell` setting limits each session to one permitted shell call. The [repository comparison](#repository-checks) used a different list of eight commands. You can change the list for your project. Keep the default denials and specify each allowed command in both `permissions` and `policies`.

### Set up the local environment

1. Install [OpenCode](https://opencode.ai/) and [Ollama](https://ollama.com/). Start Ollama on `127.0.0.1:11434`. I used OpenCode 2.6.7 and Ollama 0.40.14 on macOS.
2. Download the model with `ollama pull qwen3-coder:30b`. Check that it appears in `ollama list`.
3. Configure OpenCode to use `ollama/qwen3-coder:30b` with tool support. See the [model settings](#test-environment) below.
4. Install Git and Node.js. I used Node.js 24.24.0 for the project comparison. I also verified the test example on Node.js 20.19.2. The sample commands require their respective utilities, including `rg` and `jq`. The `stat` flags are specific to BSD-style implementations.

### Run the event checker's tests through OpenCode

From the root of this checkout, run the following command.

```sh
node scripts/run-pcm-tests.mjs
```

The script copies the event checker and its tests into a temporary Git repository. It enables `pcm-tools` and `pcm-shell-guidance` and permits only the test command below. Qwen must issue the tool call. The script saves the OpenCode events in the private directory it prints, checks the call and reads the output from the shell event.

```sh
node --test --test-reporter=dot scripts/check-opencode-run.test.mjs
```

You can run that same command directly to compare the results. With Node.js 24.24.0, the test runner printed 24 dots on two lines. A zero exit status means the suite passed. The field `replyMatches` indicates whether Qwen reproduced the output, ignoring trailing newlines. A false value warrants inspection even if the shell command succeeded.

### Calculate a file checksum

Run this block in Bash or Zsh from the root of the checkout. It creates a temporary project with smaller sample files and permits the original 22 commands. Replace `request` with another exact command from the [table](#commands-tested) and run the block again for a fresh session. The example uses the revised profile from Part 1.

```sh
(
  set -eu
  request='shasum -a 256 src/descriptive_stats.py'
  work=$(mktemp -d)
  printf 'Trial directory: %s\n' "$work"
  mkdir -p "$work/oel/plugins"
  cp -R plugins/pcm-tools plugins/pcm-shell-guidance "$work/oel/plugins/"
  cp scripts/check-opencode-run.mjs scripts/read-shell-result.mjs "$work/"
  git init -q "$work/trial"
  cp plugins/pcm-shell-guidance/AGENTS.example.md "$work/trial/AGENTS.md"
  cd "$work/trial"
  cp ../oel/plugins/pcm-tools/examples/shell-22.json opencode.json
  mkdir src tests scripts reference
  cp ../check-opencode-run.mjs scripts/
  printf '# Statistics\n\nExample project\n' > README.md
  printf '{"dependencies":{"typescript":"6.0.3"}}\n' > package.json
  printf 'node\t%s\ngit\t%s\n' "$(node --version)" "$(git --version)" > versions.tsv
  printf '#!/bin/bash\nps -o rss= -p "$$"\n' > scripts/memory-inference-measurement.sh
  cat > src/descriptive_stats.py <<'PY'
from statistics import pstdev


def standard_deviation(values):
    return pstdev(values)


if __name__ == "__main__":
    print(standard_deviation([1, 2, 3]))
PY
  cat > tests/test_descriptive_stats.py <<'PY'
from src.descriptive_stats import standard_deviation


def test_equal_values():
    assert standard_deviation([2, 2]) == 0
PY
  cp README.md src/descriptive_stats.py reference/

  prompt=$(printf 'Use the shell tool to run this exact command once:\n```sh\n%s\n```' "$request")
  opencode run --standalone --archived --agent build --format json \
    --model ollama/qwen3-coder:30b --title 'PCM shell trial' \
    "$prompt" > ../events.jsonl

  node ../read-shell-result.mjs "$request" < ../events.jsonl
)
```

The recorded command, exit status and output should agree with a direct invocation in the printed directory’s `trial` subdirectory. For this Python file, the expected SHA-256 digest is `8627d8d5a807903c2b57b2d0d83e11110b3c7588e1f9947b20928a4a59ef2889`.

The result reader uses the [event checker](scripts/check-opencode-run.mjs) to check the tool sequence, stop reason and absence of tool-call markup. It also verifies the command, exit status and truncation flag. It reports OpenCode’s empty-output marker as recorded. It cannot establish that an arbitrary command produced the correct answer. Keep the event log private and compare the output with a known reference.

If the checker finds tool-call markup, inspect the event log before considering a rerun. An action may have completed even when the session failed the strict check. Neither example retries the command or runs text from the model’s reply.

The first shell permission check that OpenCode allows or refers for approval consumes the session’s one call, even if the command fails. The plugin removes the shell from subsequent model requests and denies further shell calls. A new session or plugin reload resets this state. The [other tool configurations](plugins/pcm-tools/README.md) support sequences such as reading before editing. Part 1 covered single-command requests.

### Commands tested

The table reports ten trials per command on the original inputs with the **revised profile**. The README example above uses smaller files. **Verified** means that the command produced the reference output and exited with code 0. A **strict pass** also required one tool attempt, a normal stop, no tool-call markup and unchanged input files and Git index. **Verbatim** counts strict passes in which Qwen reproduced the output, ignoring trailing newlines, or replied `No output.` for empty output. The two Git commands appear last.

| Task | Exact command | Verified | Strict pass | Verbatim |
| --- | --- | ---: | ---: | ---: |
| Find a function name and line numbers | [`grep -n standard_deviation src/descriptive_stats.py`](https://openenglab.vercel.app/results/#cmd-grep) | 10/10 | 10/10 | 0/10 |
| Count lines matching a test name pattern | [`rg -c test_ tests/test_descriptive_stats.py`](https://openenglab.vercel.app/results/#cmd-rg) | 10/10 | 10/10 | 10/10 |
| Locate source files | [`find src -type f`](https://openenglab.vercel.app/results/#cmd-find) | 10/10 | 10/10 | 10/10 |
| List scripts | [`ls -1 scripts`](https://openenglab.vercel.app/results/#cmd-list) | 10/10 | 10/10 | 10/10 |
| Read file size on macOS | [`stat -f %z src/descriptive_stats.py`](https://openenglab.vercel.app/results/#cmd-size) | 10/10 | 10/10 | 10/10 |
| Calculate a SHA-256 checksum | [`shasum -a 256 src/descriptive_stats.py`](https://openenglab.vercel.app/results/#cmd-checksum) | 10/10 | 10/10 | 10/10 |
| Compare two copies of a file | [`cmp -s README.md reference/README.md`](https://openenglab.vercel.app/results/#cmd-compare) | 10/10 | 10/10 | 10/10 |
| Parse and format JSON | [`python3 -B -m json.tool package.json`](https://openenglab.vercel.app/results/#cmd-json) | 10/10 | 10/10 | 10/10 |
| Extract tool names from a version table | [`cut -f1 versions.tsv`](https://openenglab.vercel.app/results/#cmd-cut) | 10/10 | 10/10 | 0/10 |
| Sort a version table | [`sort versions.tsv`](https://openenglab.vercel.app/results/#cmd-sort) | 10/10 | 10/10 | 0/10 |
| Read the first three lines | [`head -n 3 README.md`](https://openenglab.vercel.app/results/#cmd-head) | 10/10 | 10/10 | 10/10 |
| Read the last four lines | [`tail -n 4 src/descriptive_stats.py`](https://openenglab.vercel.app/results/#cmd-tail) | 10/10 | 10/10 | 10/10 |
| Check JavaScript syntax | [`node --check scripts/check-opencode-run.mjs`](https://openenglab.vercel.app/results/#cmd-node) | 10/10 | 10/10 | 10/10 |
| Compare source with a reference copy | [`diff -u src/descriptive_stats.py reference/descriptive_stats.py`](https://openenglab.vercel.app/results/#cmd-diff) | 10/10 | 10/10 | 10/10 |
| Identify the CPU architecture | [`uname -m`](https://openenglab.vercel.app/results/#cmd-arch) | 10/10 | 10/10 | 10/10 |
| Count lines in a test file | [`wc -l tests/test_descriptive_stats.py`](https://openenglab.vercel.app/results/#cmd-wc) | 10/10 | 10/10 | 0/10 |
| Extract a range of lines | [`sed -n 8,12p src/descriptive_stats.py`](https://openenglab.vercel.app/results/#cmd-sed) | 10/10 | 0/10 | 0/10 |
| Check Bash syntax | [`bash -n scripts/memory-inference-measurement.sh`](https://openenglab.vercel.app/results/#cmd-bash) | 10/10 | 10/10 | 10/10 |
| Look up a dependency version | [`jq -r .dependencies.typescript package.json`](https://openenglab.vercel.app/results/#cmd-dep) | 10/10 | 10/10 | 10/10 |
| Identify a file type | [`file src/descriptive_stats.py`](https://openenglab.vercel.app/results/#cmd-file) | 10/10 | 10/10 | 10/10 |
| List tracked files | [`git ls-files`](https://openenglab.vercel.app/results/#cmd-empty) | 10/10 | 10/10 | 10/10 |
| Calculate a Git object ID | [`git hash-object README.md`](https://openenglab.vercel.app/results/#cmd-hash) | 10/10 | 10/10 | 10/10 |

Nineteen evaluation commands passed all ten times. The strict pass count for `sed` fell from 4/10 to 0/10. The shell returned the requested lines in all ten retest sessions, but each reply ended in a tool-call tag. For `sort`, Qwen said `No output.` despite five lines in the shell event. A strict pass does not guarantee an accurate summary.

## Part 1 results

I compared a restricted control with a project instruction and a limit of one shell call. Both configurations permitted the same 22 commands. Of the 440 paired sessions, 400 covered the 20 evaluation commands. The two development commands accounted for 40 sessions. I retained the original comparison and ran 220 additional sessions with the revised profile on the same inputs.

| Evaluation measure | Restricted control | Instruction and limit | Revised profile, later retest |
| --- | ---: | ---: | ---: |
| Verified execution | 44/200 | 179/200 | 200/200 |
| Strict pass | 38/200 (19%) | 156/200 (78%) | 190/200 (95%) |
| Strict pass with verbatim reply | 0/200 | 0/200 | 150/200 |

The initial profile missed the target of 180 strict passes. The retest exceeded it on known commands. The revised profile changed the project instruction, command format, model guidance and sampling temperature together. I tested these changes as a group. The two development commands passed 20/20 on the retest. OpenCode omitted the shell from all 220 requests that followed execution.

In a separate [exploratory check](https://openenglab.vercel.app/results/#examples) on smaller files, all 22 examples passed once with the revised profile. I compared four selected commands in eight more pairs. The original limit and instruction passed 4/8 sessions, and the revised profile passed 8/8. Of the 30 revised sessions on smaller files, 23 had verbatim replies.

### Repository checks

I copied files from this project and the lab website into a temporary Git repository and tested [eight additional commands](https://openenglab.vercel.app/results/#repository). Each command had six pairs of sessions. I ran each profile first in three pairs. Both used the same eight permissions and the one-call limit. The revised profile had to pass at least 44 sessions.

| Measure | Instruction and limit | Revised profile |
| --- | ---: | ---: |
| Verified execution | 47/48 | 48/48 |
| Strict pass | 40/48 | 48/48 |
| Strict pass with verbatim reply | 0/48 | 36/48 |

I asked the agent to run the event checker’s 24 tests in six sessions and the website snapshot’s six tests in another six. All 12 sessions passed with verbatim output. Other tasks included checking a diff for whitespace errors, locating the shell policy, inspecting a Node.js version requirement and verifying the plugin checksum.

In all six revised sessions for `git diff --name-only`, Git listed two changed files and Qwen reported no output. The earlier profile named both files in every reply. The other six discrepancies with the revised profile came from omitted spaces in `wc -l` replies. Read the recorded output before acting on an answer.

To inspect a saved OpenCode 2.6.7 JSONL session from a project where this command is permitted, run the following from this checkout. The reader takes the expected command as an argument. It does not execute it.

```sh
node scripts/read-shell-result.mjs 'git diff --name-only' < events.jsonl
```

## Test environment

| Component | Configuration |
| --- | --- |
| Hardware | MacBook Pro, Apple M3 Max, 36 GB unified memory |
| Runtime | OpenCode 2.6.7 in standalone mode, Ollama 0.40.14 |
| Model | [Qwen3-Coder-30B-A3B-Instruct](https://huggingface.co/Qwen/Qwen3-Coder-30B-A3B-Instruct), Q4_K_M |
| Token limits | 32,768 context, 8,192 output |

The example connects directly to Ollama. The [root configuration](opencode.json) points to a separate local proxy used in earlier experiments. The example does not require that proxy.

My OpenCode user configuration in `~/.config/opencode/opencode.json` includes these model settings. The project configuration in the temporary directory supplies the Ollama endpoint, plugin and command permissions.

```json
{
  "model": "ollama/qwen3-coder:30b",
  "providers": {
    "ollama": {
      "models": {
        "qwen3-coder:30b": {
          "capabilities": { "tools": true },
          "limit": { "context": 32768, "output": 8192 }
        }
      }
    }
  }
}
```

## Plugins and tests

- [PCM tools](plugins/pcm-tools/README.md) controls which tools the agent can use. Other examples demonstrate reading a file before editing it and reading back a new file after writing it.
- [PCM shell guidance](plugins/pcm-shell-guidance/README.md) gives Qwen separate instructions for invoking the shell and reporting its result. The 22-command example loads it after PCM tools.
- [PCM observer](plugins/pcm/README.md) records context measurements without modifying requests.
- [PCM filter](plugins/pcm-filter/README.md) removes two specific instruction sections when their structure matches the expected format.

To test the event checker without starting OpenCode or loading a model, run the following command from the repository root.

```sh
node --test scripts/check-opencode-run.test.mjs
```

## Experiment records

- [Open Engineering Lab](https://openenglab.vercel.app/) describes the [method](https://openenglab.vercel.app/method/), [results](https://openenglab.vercel.app/results/) and [data files](https://openenglab.vercel.app/results/#data).
- [Day 0, technical foundations](https://www.davidwsilva.com/blog/replacing-claude-code-day-0) describes the research questions, the reference environment and the initial local baseline. The article is also available on [Substack](https://davidwsilva.substack.com/p/can-i-replace-claude-code-without).
- [Part 1, shell command execution](https://www.davidwsilva.com/blog/openenglab-part-1-shell-commands) covers the bootstrapping problem, the change to the development protocol and the results on the original files and the two projects.

## Contributing

Follow the existing documentation and test conventions. When reporting a result, include the command, software versions, expected output and observed behavior. Omit private paths and session identifiers.

## License

This project is part of the Open Engineering Lab and follows the repository's licensing terms.

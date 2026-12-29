# Open Engineering Lab

I am testing whether OpenCode and open-weight models running on a laptop can replace Claude Code in daily engineering work without reducing software quality or increasing the need for human intervention. This repository contains the OpenCode plugins and verification tools for the experiment.

**Maintainer** [David William Silva](https://www.davidwsilva.com/)

## What can you do today?

Install OpenCode and Ollama, download Qwen3-Coder and configure OpenCode to run the model locally. With progressive context management (PCM), you can limit the tools available to the model and run individual shell commands in fresh sessions. I tested source searches, file comparisons, syntax checks, Git diffs and two Node.js test suites.

The [sample configuration](plugins/pcm-tools/examples/shell-22.json) permits 22 specific commands. The optional `singleShell` setting limits each session to one permitted shell call. It also uses the reporting profile adopted in Part 2: when the command printed nothing, Qwen is asked to reply `No output.`, and otherwise to return the output exactly as the tool returned it. Part 1 used the earlier wording, kept as the plugin default and in [AGENTS.part-1.example.md](plugins/pcm-shell-guidance/AGENTS.part-1.example.md). The [repository comparison](#repository-checks) used a different list of eight commands. You can change the list for your project. Keep the default denials and specify each allowed command in both `permissions` and `policies`.

The steps below set up Qwen3-Coder, the model of Parts 1 and 2, for single commands. To run the model selected in Part 3 on longer tasks, see [Run the Part 3 setup](#run-the-part-3-setup).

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

The script copies the event checker and its tests into a temporary Git repository. It allows OpenCode five minutes, enough to load the model on a cold start. Set `OPENENGLAB_TIMEOUT_MS` to change the limit. It enables `pcm-tools` and `pcm-shell-guidance` and permits only the test command below. Qwen must issue the tool call. The script saves the OpenCode events in the private directory it prints, checks the call and reads the output from the shell event.

```sh
node --test --test-reporter=dot scripts/check-opencode-run.test.mjs
```

You can run that same command directly to compare the results. The checker currently has 31 tests, so the test runner prints 31 dots on two lines. A zero exit status means the suite passed. The field `replyMatches` indicates whether Qwen reproduced the output, ignoring trailing newlines and one Markdown code block around the whole reply. A false value warrants inspection even if the shell command succeeded. In the project comparison, Qwen replied `No output.` for this suite in all six sessions, so expect `replyMatches` to be false and read `output` instead.

### Calculate a file checksum

Run this block in Bash or Zsh from the root of the checkout. It creates a temporary project with smaller sample files and permits the original 22 commands. Replace `request` with another exact command from the [table](#commands-tested) and run the block again for a fresh session. The example uses the Part 2 reporting profile from the sample configuration.

```sh
(
  set -eu
  request='shasum -a 256 src/descriptive_stats.py'
  work=$(mktemp -d)
  printf 'Trial directory: %s\n' "$work"
  mkdir -p "$work/openenglab/plugins"
  cp -R plugins/pcm-tools plugins/pcm-shell-guidance "$work/openenglab/plugins/"
  cp scripts/check-opencode-run.mjs scripts/read-shell-result.mjs "$work/"
  git init -q "$work/trial"
  cp plugins/pcm-shell-guidance/AGENTS.example.md "$work/trial/AGENTS.md"
  cd "$work/trial"
  cp ../openenglab/plugins/pcm-tools/examples/shell-22.json opencode.json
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

The first shell permission check that OpenCode allows or refers for approval consumes the session’s one call, even if the command fails. The plugin removes the shell from subsequent model requests and denies further shell calls. The limit applies to the whole session, including a session continued later or forked, because the plugin reads earlier shell results from the history of each request. The [other tool configurations](plugins/pcm-tools/README.md) support sequences such as reading before editing. Part 1 covered single-command requests.

### Run the Part 3 setup

Part 3 used Muse Glimmer 1.5 30B with Ollama 0.40.26, a context of 65,536 tokens and [`pcm-record`](plugins/pcm-record/README.md). In the scored sessions the model took between 19 and 28 GB of memory. Create a model entry with that context:

```sh
ollama pull muse-glimmer-1.5:30b-nvfp4
printf 'FROM muse-glimmer-1.5:30b-nvfp4\nPARAMETER num_ctx 65536\n' > Modelfile
ollama create muse-glimmer-64k -f Modelfile
```

Then add the model and the plugin to the `opencode.json` of your project, with the path to your checkout of this repository. These are the provider, limits and summary settings of the study:

```json
{
  "model": "local/muse-glimmer-64k",
  "plugins": [{ "package": "../openenglab/plugins/pcm-record" }],
  "compaction": { "auto": true, "background": false, "keep": { "tokens": 8000 }, "buffer": 16384 },
  "providers": {
    "local": {
      "package": "@opencode/ai/providers/openai-compatible",
      "settings": { "baseURL": "http://127.0.0.1:11434/v1", "headerTimeout": false, "chunkTimeout": false },
      "models": {
        "muse-glimmer-64k": {
          "capabilities": { "tools": true },
          "limit": { "context": 65536, "input": 65536, "output": 16384 }
        }
      }
    }
  }
}
```

This configuration does not limit what the agent can do. In the study, its commands ran in a container without network access. On your own machine, keep OpenCode's permission prompts on, or limit the agent with [`pcm-tools`](plugins/pcm-tools/README.md#agent-mode). I have not tested the two plugins together.

### Commands tested

The table reports ten trials per command on the original inputs with the **revised profile** of Part 1, before the Part 2 reporting change. The README example above uses smaller files. **Verified** means that the command produced the reference output and exited with code 0. A **strict pass** also required one tool attempt, a normal stop, no tool-call markup and unchanged input files and Git index. **Complete** counts strict passes whose reply contains every non-blank output line and does not say `No output.` when there is output. **Verbatim** counts strict passes in which Qwen reproduced the output, ignoring trailing newlines, or replied `No output.` for empty output. The sessions used a `q8_0` attention cache. The two Git commands appear last.

| Task | Exact command | Verified | Strict pass | Complete | Verbatim |
| --- | --- | ---: | ---: | ---: | ---: |
| Find a function name and line numbers | [`grep -n standard_deviation src/descriptive_stats.py`](https://openenglab.com/results/#cmd-grep) | 10/10 | 10/10 | 0/10 | 0/10 |
| Count lines matching a test name pattern | [`rg -c test_ tests/test_descriptive_stats.py`](https://openenglab.com/results/#cmd-rg) | 10/10 | 10/10 | 10/10 | 10/10 |
| Locate source files | [`find src -type f`](https://openenglab.com/results/#cmd-find) | 10/10 | 10/10 | 10/10 | 10/10 |
| List scripts | [`ls -1 scripts`](https://openenglab.com/results/#cmd-list) | 10/10 | 10/10 | 10/10 | 10/10 |
| Read file size on macOS | [`stat -f %z src/descriptive_stats.py`](https://openenglab.com/results/#cmd-size) | 10/10 | 10/10 | 10/10 | 10/10 |
| Calculate a SHA-256 checksum | [`shasum -a 256 src/descriptive_stats.py`](https://openenglab.com/results/#cmd-checksum) | 10/10 | 10/10 | 10/10 | 10/10 |
| Compare two copies of a file | [`cmp -s README.md reference/README.md`](https://openenglab.com/results/#cmd-compare) | 10/10 | 10/10 | 10/10 | 10/10 |
| Parse and format JSON | [`python3 -B -m json.tool package.json`](https://openenglab.com/results/#cmd-json) | 10/10 | 10/10 | 10/10 | 10/10 |
| Extract tool names from a version table | [`cut -f1 versions.tsv`](https://openenglab.com/results/#cmd-cut) | 10/10 | 10/10 | 0/10 | 0/10 |
| Sort a version table | [`sort versions.tsv`](https://openenglab.com/results/#cmd-sort) | 10/10 | 10/10 | 0/10 | 0/10 |
| Read the first three lines | [`head -n 3 README.md`](https://openenglab.com/results/#cmd-head) | 10/10 | 10/10 | 10/10 | 10/10 |
| Read the last four lines | [`tail -n 4 src/descriptive_stats.py`](https://openenglab.com/results/#cmd-tail) | 10/10 | 10/10 | 0/10 | 0/10 |
| Check JavaScript syntax | [`node --check scripts/check-opencode-run.mjs`](https://openenglab.com/results/#cmd-node) | 10/10 | 10/10 | 10/10 | 10/10 |
| Compare source with a reference copy | [`diff -u src/descriptive_stats.py reference/descriptive_stats.py`](https://openenglab.com/results/#cmd-diff) | 10/10 | 10/10 | 10/10 | 10/10 |
| Identify the CPU architecture | [`uname -m`](https://openenglab.com/results/#cmd-arch) | 10/10 | 10/10 | 10/10 | 10/10 |
| Count lines in a test file | [`wc -l tests/test_descriptive_stats.py`](https://openenglab.com/results/#cmd-wc) | 10/10 | 10/10 | 10/10 | 0/10 |
| Extract a range of lines | [`sed -n 8,12p src/descriptive_stats.py`](https://openenglab.com/results/#cmd-sed) | 10/10 | 0/10 | 0/10 | 0/10 |
| Check Bash syntax | [`bash -n scripts/memory-inference-measurement.sh`](https://openenglab.com/results/#cmd-bash) | 10/10 | 10/10 | 10/10 | 10/10 |
| Look up a dependency version | [`jq -r .dependencies.typescript package.json`](https://openenglab.com/results/#cmd-dep) | 10/10 | 10/10 | 10/10 | 10/10 |
| Identify a file type | [`file src/descriptive_stats.py`](https://openenglab.com/results/#cmd-file) | 10/10 | 10/10 | 10/10 | 10/10 |
| List tracked files | [`git ls-files`](https://openenglab.com/results/#cmd-empty) | 10/10 | 10/10 | 10/10 | 10/10 |
| Calculate a Git object ID | [`git hash-object README.md`](https://openenglab.com/results/#cmd-hash) | 10/10 | 10/10 | 10/10 | 10/10 |

Nineteen evaluation commands passed all ten times. For `sed`, the shell returned the requested lines in all ten sessions, but Qwen then called the shell or a nonexistent `python` tool one to four more times. OpenCode refused every call. For `sort` and `tail`, Qwen said `No output.` despite output in the shell event. A strict pass does not guarantee an accurate summary.

In [agent mode](plugins/pcm-tools/README.md#agent-mode), Qwen chooses its own commands to fix failing tests, within a budget of shell calls and changes, a set of allowed commands and protected paths. These limits are proved in Lean, compared with the plugin on every short sequence of calls and tested against OpenCode; [Part 2](#part-2-results) gives the configuration used in the studies.

## Part 3 results

Part 3 moved to issues from real Python projects, taken from SWE-bench Verified, with a new local model.

| Experiment | Pass mark, set before the run | Result |
| --- | --- | --- |
| Model selection on 40 issues | 28 resolved | Muse Glimmer 1.5 30B resolved 36 |
| Lean proofs that a fix changes nothing outside a stated condition | 16 of 40 reference fixes, no planted bug accepted | 17 of 40, none accepted |
| `pcm-record`, reliability | No fault in the audit of ten sessions | 0 faults |
| `pcm-record`, benefit | More issues resolved than without it, or as many in at most 85% of the time | 6 of 10 against 5 of 10 |

The model, OpenCode and the proofs ran on the laptop. The containers of the projects, in which the agent's commands and the tests ran, were CPU pods on Runpod.

SWE-bench Verified is public, and models may have seen its fixes in training, so the 36 of 40 compares models and does not estimate how often they fix new issues. The proofs cover fixes written by the maintainers of the projects. The benefit of `pcm-record` is a difference of one issue, with one session per issue and version.

[studies/part-3](studies/part-3/README.md) holds the protocols, the harness, the patches, the proofs, the audit and one row of data for each of the 200 scored sessions.

## Part 2 results

Seven preregistered paired studies compared Qwen in agent mode with the same agent without `pcm-tools`, on small JavaScript repositories with a bug in `src/` and failing tests in `tests/`. With the current plugin, the constrained agent produced 49 of 50 verified fixes against 48 of 50 on the first tasks, and 50 of 50 against 47 of 50 on debugging tasks. The protection of `tests/` did not improve the results: Qwen did not change the tests, or try to, in any of 365 sessions without the plugin.

Testing the assumptions of the proofs against OpenCode showed that a compaction removed earlier tool results from the requests, so budgets counted from the history leaked. The plugin now keeps a ledger of the calls that ran, and G8 is proved over compactions.

- [studies/part-2/agent](studies/part-2/agent/README.md) holds the harnesses, tasks, frozen plans, per-session results and scores of every study.
- [formal](formal/README.md) holds the Lean models and proofs, the assumptions about OpenCode with their tests, and the comparisons of the model with the plugin.

The configuration of the study 4 rerun and study 5, without the `ledger` option the harness sets per session:

```json
{
  "package": "../openenglab/plugins/pcm-tools",
  "options": {
    "tools": ["read", "edit", "write", "shell"],
    "budget": { "shell": 8, "edits": 3, "runs": 16 },
    "commands": ["node --test *", "node scratch/*", "git diff *", "git status", "ls *", "ls -la *", "ls -l *"],
    "runs": ["node scratch/*"],
    "protect": ["tests/"],
    "scratch": ["scratch/"],
    "sandbox": true
  }
}
```

The sandbox uses macOS `sandbox-exec`. `npm run test:formal` builds the proofs and runs the comparisons with Lean 4.35.0 on the `PATH`, and `npm run test:assumptions` tests the assumptions against OpenCode with Ollama running.

## Part 1 results

I compared a restricted control with a project instruction and a limit of one shell call. Both configurations permitted the same 22 commands. Of the 440 paired sessions, 400 covered the 20 evaluation commands. The two development commands accounted for 40 sessions. I retained the original comparison and ran 220 additional sessions with the revised profile on the same inputs.

| Evaluation measure | Restricted control | Instruction and limit | Revised profile, later retest |
| --- | ---: | ---: | ---: |
| Verified execution | 62/200 | 182/200 | 200/200 |
| Strict pass | 51/200 (25.5%) | 163/200 (81.5%) | 190/200 (95%) |
| Strict pass with complete reply | 41/200 | 90/200 | 150/200 |
| Strict pass with verbatim reply | 0/200 | 0/200 | 140/200 |

The initial profile missed the target of 180 strict passes. The retest exceeded it on known commands. The revised profile changed the project instruction, command format, model guidance and sampling temperature together. I tested these changes as a group. The two development commands passed 20/20 on the retest. In all 220 sessions, OpenCode omitted the shell from every request that followed execution, 246 requests in total.

The Part 1 sessions used the plugins and event checker at the tag [`part-1`](https://github.com/davidwilliam/openenglab/tree/part-1). Their SHA-256 digests match those on the [method page](https://openenglab.com/method/). Later commits changed `pcm-shell-guidance` and the event checker. With `pcm-tools` loaded first and the Qwen model, as in Part 1, the current plugin sends the same requests, and the checker change alters the score of no recorded session.

These counts come from a rerun with a `q8_0` attention cache. The first run used a 16-bit cache because the setting had been changed while debugging. The [method](https://openenglab.com/method/#cache) describes the rerun and the rule I used to choose between the two series.

In a separate [exploratory check](https://openenglab.com/results/#examples) on smaller files, all 22 examples passed once with the revised profile. These checks ran with the earlier 16-bit cache and were not repeated. I compared four selected commands in eight more pairs. The original limit and instruction passed 4/8 sessions, and the revised profile passed 8/8. Of the 30 revised sessions on smaller files, 23 had verbatim replies.

### Repository checks

I copied files from this project and the lab website into a temporary Git repository and tested [eight additional commands](https://openenglab.com/results/#repository). Each command had six pairs of sessions. I ran each profile first in three pairs. Both used the same eight permissions and the one-call limit. The revised profile had to pass at least 44 sessions.

| Measure | Instruction and limit | Revised profile |
| --- | ---: | ---: |
| Verified execution | 48/48 | 48/48 |
| Strict pass | 43/48 | 48/48 |
| Strict pass with complete reply | 10/48 | 42/48 |
| Strict pass with verbatim reply | 1/48 | 30/48 |

With the revised profile, I asked the agent to run the event checker’s 24 tests (the count at the time) in six sessions and the website snapshot’s six tests in another six. All 12 sessions passed the strict check. With the earlier profile, 8 of the 12 passed. Qwen reproduced the website test output every time, but replied `No output.` in all six event checker sessions, where the runner printed two lines of dots. Other tasks included checking a diff for whitespace errors, locating the shell policy, inspecting a Node.js version requirement and verifying the plugin checksum.

All twelve `git diff --name-only` replies named both changed files. In the first run, with a 16-bit cache, the revised profile replied `No output.` to all six. The other verbatim discrepancies came from omitted spaces in `wc -l` replies and a Markdown code block around a `git grep` result. Read the recorded output before acting on an answer.

To inspect a saved OpenCode 2.6.7 JSONL session from a project where this command is permitted, run the following from this checkout. The reader takes the expected command as an argument. It does not execute it.

```sh
node scripts/read-shell-result.mjs 'git diff --name-only' < events.jsonl
```

## Test environment

This is the environment of Parts 1 and 2. [studies/part-3](studies/part-3/README.md) and the [Part 3 page](https://openenglab.com/parts/3/#setup) describe that of Part 3.

| Component | Configuration |
| --- | --- |
| Hardware | MacBook Pro, Apple M3 Max, 36 GB unified memory |
| Runtime | OpenCode 2.6.7 in standalone mode, Ollama 0.40.14 |
| Model | [Qwen3-Coder-30B-A3B-Instruct](https://huggingface.co/Qwen/Qwen3-Coder-30B-A3B-Instruct), Q4_K_M |
| Token limits | 32,768 context, 8,192 output |
| Attention cache | `q8_0` with flash attention (`OLLAMA_KV_CACHE_TYPE=q8_0`, `OLLAMA_FLASH_ATTENTION=1`) |

The examples connect directly to Ollama on `127.0.0.1:11434`.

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

- [PCM tools](plugins/pcm-tools/README.md) controls which tools the agent can use. In agent mode it enforces budgets, a command scope, protected paths and an optional scratch area with a sandbox. Other examples demonstrate reading a file before editing it and reading back a new file after writing it.
- [PCM shell guidance](plugins/pcm-shell-guidance/README.md) gives Qwen separate instructions for invoking the shell and reporting its result. The 22-command example loads it with PCM tools and the Part 2 reporting profile.
- [PCM session record](plugins/pcm-record/README.md) records the completed calls of a session outside its history. After OpenCode replaces the history with a summary, it lists for the model the calls that the request no longer carries.
- [PCM observer](plugins/pcm/README.md) records context measurements without modifying requests.
- [PCM filter](plugins/pcm-filter/README.md) removes two specific instruction sections when their structure matches the expected format.

PCM tools and PCM session record apply to every model. The other three plugins act only on `ollama/qwen3-coder:30b` unless you list other models in their `models` option.

The tests run without OpenCode or a model. With Node.js 24, install the pinned development dependencies and run every suite from the repository root.

```sh
npm ci
npm test
npm run typecheck
```

`npm test` runs the tests for the event checker, the result reader, the scorer of agent runs and all five plugins. The plugin and scorer tests import TypeScript sources directly, which requires Node.js 24. The event checker and result reader suites also run on Node.js 20 with `npm run test:scripts`.

## Experiment records

- [Open Engineering Lab](https://openenglab.com/) describes the [method](https://openenglab.com/method/), [results](https://openenglab.com/results/) and [data files](https://openenglab.com/results/#data).
- [Day 0, technical foundations](https://www.davidwsilva.com/blog/replacing-claude-code-day-0) describes the research questions, the reference environment and the initial local baseline. The article is also available on [Substack](https://davidwsilva.substack.com/p/can-i-replace-claude-code-without).
- [Part 1, shell command execution](https://www.davidwsilva.com/blog/openenglab-part-1-shell-commands) covers the bootstrapping problem, the change to the development protocol and the results on the original files and the two projects.
- [Part 2, agent commands within proved limits](https://www.davidwsilva.com/blog/openenglab-part-2-agent-commands) covers the guarantees, what testing them against OpenCode found and the seven agent studies, also summarized on the [agent studies page](https://openenglab.com/agents/).
- [Part 3, issues from real Python projects](https://www.davidwsilva.com/blog/openenglab-part-3-real-python-issues) covers the model selection, the proofs about real fixes and the session record, also summarized on the [Part 3 page](https://openenglab.com/parts/3/).

## Contributing

Follow the existing documentation and test conventions. When reporting a result, include the command, software versions, expected output and observed behavior. Omit private paths and session identifiers.

## License

This project is released under the [MIT License](LICENSE).

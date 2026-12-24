# Native filtering and tool calls (Phase 2B)

_24 December 2026_

The test machine was a Mac running OpenCode 2.6.7 and Ollama 0.40.14 with `qwen3-coder:30b`. Qwen authored the [filter](../../plugins/pcm-filter/README.md), checker, tests and docs. The [method](https://openenglab.com/method/#bootstrapping) describes who designed the trials, assembled the drafts and ran the checks.

## Matching Native Filtering Against a Proxy

- 40 fresh `opencode run --standalone` sessions were conducted in a disposable project with five repetitions for each of four tasks per route, using the native filter connected directly to Ollama and omitting the native filter in the proxy-only route.
- Passive measurement hooks were implemented on both routes with configurations allowing only `pwd` in the shell and edits to specific temporary files.
- Task scoring was based on actual tool use and observed results, with extra tool calls recorded separately.
- All 20 paired initial request hashes matched after applying the expected proxy transformation in memory, with no post-proxy capture and continuations not required to match.
- 12 tool definitions remained unchanged while system text length decreased from 25,076 to 2,975 UTF-16 code units.
- The small unseeded sample precludes concluding one route is more reliable.

| Task           | Proxy only | Native only |
| -------------- | ---------- | ----------- |
| Shell `pwd`    | 5/5        | 5/5         |
| Read           | 5/5        | 5/5         |
| Write          | 5/5        | 5/5         |
| Read then edit | 1/5        | 4/5         |
| Total          | 16/20      | 19/20       |

## Investigating Tool Calls Appearing as Plain Text

We conducted 45 follow-up sessions inspecting cloned Ollama streams in memory. Three failed edits occurred when assistant text already contained function tags and closing tool-call tags without corresponding opening tags, with no structured tool calls present. The finish reason was `stop`, indicating errors originated upstream of OpenCode's tool handling. We cannot yet determine if the issue stems from model generation or Ollama parsing behavior.

| Condition                                            | Edit outcomes | Write outcomes |
| ---------------------------------------------------- | ------------- | -------------- |
| Native only                                          | 9/10          | 5/5            |
| Native with added system guidance                    | 8/10          | 5/5            |
| Native with tools ordered explicitly in user request | 10/10         | 4/5            |

Across both experiments all 25 write trials attempted extra actions. One run attempted to delete the disposable test file, which the permission rule blocked. That run ended after 20 tool calls, leaving `ORCHID-43` where `ORCHID-42` was required and reporting `DONE`.

## Checking What Actually Executed

Of 85 runs that exited with code zero, the [offline tool sequence check](../../scripts/check-opencode-run.mjs) accepted 52. It rejected 8 for plain text function markup, 24 for unsuccessful tool attempts and one for extra tools. This check only validates the event sequence. It flags `<function=` in assistant text even in examples. It runs after execution. Restrict permissions beforehand and check actual file contents.

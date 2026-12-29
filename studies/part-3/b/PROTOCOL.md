# Stage B protocol

This fills in what `../pilot-plan.md` leaves open for stage B. The sample, the pass mark (28 of 40), the two steps and the tie rule are those of the plan.

## Models

All run in Ollama on the laptop, fully on the GPU, with a context of 65,536 tokens and at most 16,384 output tokens per request. Entries `p3-*` add only the context length to the published builds; digests are in `models.json`.

| Model | Build | Temperature | Top-p |
|---|---|---:|---:|
| Qwen3-Coder-30B (baseline) | GGUF Q4_K_M, llama.cpp | 0.7 | 0.8 |
| Qwen3.6-35B-A3B | MLX nvfp4 | 0.6 | 0.95 |
| Qwen3.6-27B | MLX nvfp4 | 0.6 | 0.95 |
| Qwen3.8-27B | MLX nvfp4 | 1.0 | 0.95 |

The sampling values are the ones the model cards recommend; for Qwen3.6, those for precise coding. Presence penalty is 0. Every request carries the seed 20261225. Runs are not expected to repeat exactly.

## Session

- OpenCode 2.6.7, agent `build`, its own system prompt. The plugin `bridge` removes every OpenCode tool and adds six with the same names: read, edit, write, shell, grep and glob. They run in the task's pod. Code Mode, skills, web access and subagents are not offered. The environment section of the prompt names `/testbed` on Linux.
- OpenCode runs with an empty home folder outside the user's folder, so no personal instruction or skill reaches the model. A request that offers another tool, names a laptop path or goes anywhere but the local Ollama is refused, and the session is then void.
- Shell commands run under the network lock, without `RUNPOD_API_KEY`, in the project's conda environment, with `DJANGO_TEST_PROCESSES=2`.
- Before the session, everything not reachable from the base commit is deleted from the repository's git history and the result is checked. A session does not start if the check fails.
- The prompt is the same for every model and contains only the issue text. The dataset's hints, test names and test patch are not shown.
- Limit: 50 minutes from the first prompt, including tool time. The patch present at the limit counts.
- If a session ends with the repository unchanged and time left, the same session gets one fixed message asking it to continue, at most twice. The rule uses no test result.
- History is summarized by OpenCode when it nears 49,000 tokens.

## Patch and score

The patch is the difference between the working tree before and after the session, new files included. A separate new pod from the same image applies it and runs the official SWE-bench script; `swebench` 5.0.2 grades the log. An empty patch counts as not resolved.

## Lost runs

A session is void and repeated only for a harness or pod fault: a pod error, a failed history check, a refused request, changed tool files in the pod, or an OpenCode error before the first tool call. Void sessions are kept in `lost/` and listed in `errors.jsonl`. A session that ran to its end is never repeated, whatever its result.

## Order

Task by task, all models on one task before the next, in the order of `sample.json` and `models.json`. After the screen, the two models with the most resolved tasks go on; the lower median session time breaks a tie. They are written to `best-two.json`.

Smoke tests used pytest-7432 and django-11179, which are not in the sample. They are not scored.

# Part 2 agent studies

Seven preregistered paired studies of Qwen3-Coder-30B in OpenCode 2.6.7, fixing failing tests in small JavaScript repositories. The constrained arm runs [`pcm-tools`](../../../plugins/pcm-tools/README.md) in agent mode; the control runs the same model, request, instructions, sampling and permissions without it. The [Part 2 article](https://www.davidwsilva.com/blog/openenglab-part-2-agent-commands) and the [agent studies page](https://openenglab.com/agents/) report the results; the [formal README](../../../formal/README.md) covers the guarantees.

| Study | Harness | Tasks | Plan SHA-256 | `pcm-tools` version | Verified fixes, constrained / control | Decision |
| --- | --- | --- | --- | --- | ---: | --- |
| 1 | [`study.mjs`](study.mjs) | [`tasks.mjs`](tasks.mjs) | `652e20ac…` | `af3ef48` | 46/50, 50/50 | Goal met |
| 2 | [`study2.mjs`](study2.mjs) | [`tasks2.mjs`](tasks2.mjs) | `62481a98…` | `5b581af` | 41/50, 44/50 | Help not shown |
| 3 | [`study3.mjs`](study3.mjs) | [`tasks3.mjs`](tasks3.mjs) | `b05784b0…` | `9a0be54` | 42/50, 50/50 | Cost not removed |
| 4 | [`study4.mjs`](study4.mjs) | [`tasks4.mjs`](tasks4.mjs) | `2ca71b34…` | `f130695` | 50/50, 49/50 on the debugging tasks | Cost removed |
| 1, rerun | [`study1r.mjs`](study1r.mjs) | [`tasks.mjs`](tasks.mjs) | `0a51f601…` | `6c2f942` | 49/50, 48/50 | Goal met |
| 4, rerun | [`study4r.mjs`](study4r.mjs) | [`tasks4.mjs`](tasks4.mjs) | `87273f2b…` | `6c2f942` | 50/50, 47/50 on the debugging tasks | Cost removed |
| 5 | [`study5.mjs`](study5.mjs) | [`tasks5.mjs`](tasks5.mjs), [`tasks2.mjs`](tasks2.mjs) | `627f8acc…` | `6c2f942` | 49/50, 48/50 | Help not shown |

Each study folder holds:

- `plan.json`, frozen before the first session: tasks, seeds, order, arms, prompt, instructions, configurations and the decision rule, with the SHA-256 of the harness, the tasks, the plugin and the scorer under `artifacts`;
- `plan.sha256`, the hash of `plan.json` recorded when it was frozen;
- `runs/<n>-<task>-<arm>/result.json`, one per session: verdict, test run, changed files, rerun exit status, calls, refusals and budget denials, the shell commands with their outcomes, and the final reply;
- `scores.json`, the output of the frozen scorer.

The `pcm-tools` version is the commit whose `plugins/pcm-tools/index.ts` matches the hash in the plan. Studies 1 to 4 ran before the ledger, so their budgets could be exceeded after a compaction; the [formal README](../../../formal/README.md#what-the-probes-found) describes the leak and the fix.

## Rescore a study

The scorer reads only `plan.json` and the `result.json` files:

```sh
cd studies/part-2/agent
node study5.mjs score study5
```

Study 1 uses `study.mjs`; every other study uses the harness of the same name. Each rescore reproduces the `scores.json` in its folder.

## Run a study again

`build*.mjs` writes each task to `tasks*/` and checks that its acceptance test fails as shipped and passes with the reference fix. `prepare` freezes a plan from the seed written in the harness, so it reproduces the study's schedule; a replication with new seeds changes that seed, and with it the harness hash in the plan. `run` writes each trial repository from the task definitions and runs its sessions; it refuses a plan that changed after it was frozen. Running needs OpenCode 2.6.7, Ollama with `qwen3-coder:30b` and, from study 3 on, macOS for the sandbox. To repeat a study with its own plugin, check out its `pcm-tools` version first and compare the hashes under `artifacts` in the new plan with those in the study's plan.

```sh
cd studies/part-2/agent
node build5.mjs
node study5.mjs prepare mystudy
node study5.mjs run mystudy
node study5.mjs score mystudy
```

`prepare <name> --pilot` plans the pilot task instead. [`sampling/index.js`](sampling/index.js) is the trial plugin that fixes the temperature and the seed of each session. The harnesses and the trial plugin keep the identifiers they ran with, such as the session title `OEL agent trial` and the variable `OEL_DECISION` that studies 2 to 4 read their decision rule from, since their hashes are recorded in the frozen plans.

## What is not here

The raw OpenCode event streams, the copies of each trial repository and the per-session ledgers are not in the repository. In `result.json`, absolute paths on the test machine are shortened to paths relative to the repository root. [`analysis.mjs`](analysis.mjs) reads the raw event streams and does not run on these files alone.

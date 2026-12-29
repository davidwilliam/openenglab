# Part 3 pilot plan

Approved by David on 2026-12-25: the pass marks as written, and task containers on Runpod instead of emulation. The SHA-256 of the frozen version is in `FROZEN.txt`.

## Goals of Part 3 (adopted 2026-12-25)

1. Resolve at least 87.2% of SWE-bench Pro V2 (560 of 642 tasks) with an open-weight model running on the laptop, under the official locked protocol. 87.2% is the published score of Haiku 5.5 in mini-swe-agent. The stretch goal is 93.2% (Sonnet 5 in Claude Code).
2. On SWE-bench Verified, prove the patch that runs, not a separate reference implementation.
3. Prove that a fix changes nothing else: outside a stated condition on the inputs, the patched function behaves as the original.

Each patch is labelled "proved" or "not proved". No patch labelled "proved" may fail the hidden tests or an independent audit.

## What the pilot decides

- Do the task containers run correctly on Runpod, without network access for the agent's commands?
- Which model do we use?
- For how many real patches can we prove goal 3 on the code that runs?

The pilot does not estimate the Pro V2 score. No model sees a Pro V2 task before the final run.

## Where things run

- **Laptop:** the model (Ollama), OpenCode, the proofs and the records. All inference is local.
- **Runpod:** the task containers. Each task gets a CPU pod started directly from its published linux/amd64 image, with 2 vCPUs, 8 GB of memory and 20 GB of disk (flavor `cpu3g`, $0.08 per hour). The official Pro V2 tasks ask for 1 CPU, 4 GB and 10 GB. No emulation is used, and no model runs on Runpod.
- Any publication states this split.

Pods cannot create network namespaces, so the agent's commands run under `runpod/netlock.c`, a launcher that installs a seccomp filter. It allows TCP connections to loopback only and refuses UDP, raw sockets, io_uring and every outside address. Its supervisor makes each connection from its own copy of the address. The environment variable `RUNPOD_API_KEY`, which Runpod adds to every pod, is removed from the agent's commands. The verifier runs in a separate new pod without the lock, as the official protocol allows.

## Facts checked

| Fact | Consequence |
| --- | --- |
| Pro V2 images are published for linux/amd64 only | They run on Runpod |
| The official commands use Modal for the network rules of each phase | We use our own network lock, tested in stage A |
| V2 supplies locked agents for Claude Code, Codex and mini-swe-agent | We must write one for OpenCode |
| Ollama builds: Qwen3.6-35B 23 GB, Qwen3.6-27B 18 GB, Qwen3.8-27B 18 GB | The laptop has 36 GB. Whether the 35B model fits with its context is measured before stage B |
| Nagini needs Python 3.12 to 3.14 and treats floats as abstract by default | Repositories on older Python versions add a trusted assumption, and float code is mostly out of reach |
| SWE-Proof promises a release; none was found | The pilot does not depend on it |
| The Part 2 sandbox is specific to macOS | G13 does not apply in the containers. Container isolation and the network lock are trusted, not proved |

## Sample

40 SWE-bench Verified tasks, drawn by `sample.py` with seed 20261225 and proportional allocation by repository, listed in `sample.json`. The first 10 are the screening tasks. They are development tasks and are excluded from the final proof study, which leaves 460. Git history after the base commit is removed, and the agent has no network access except to the model.

## Stage A: environment

No model is involved. On the 10 screening tasks and on 11 Pro V2 tasks, one per repository drawn with the same seed:

1. Run the reference patch and an empty patch, each in a new pod with the official verifier.
2. In each of the 21 images, run the network probe with and without the lock.
3. In each of the 11 Pro V2 images, look for the fixing commit and leftover history.

**Pass:** all 21 reference patches resolve, all 21 empty patches fail, the lock blocks every outside route in all 21 images while local connections work, and no Pro V2 image contains the fix. A run lost to a Runpod error is repeated and reported.

The Verified images are known to contain later history. Removing it is part of the stage B harness and is checked before any model run.

## Stage B: model

1. Screen four models on 10 tasks: Qwen3-Coder-30B (baseline), Qwen3.6-35B-A3B, Qwen3.6-27B and Qwen3.8-27B. A model that does not fit in memory with the common context length is left out.
2. Run the best two on the other 30 tasks. The model with more resolved tasks over all 40 is selected; the lower median time breaks a tie.

OpenCode, Ollama, one attempt per task, a 50-minute limit, the same instructions and context length for every model.

**Pass:** the selected model resolves at least 28 of 40 (70%). Published full-benchmark scores are 72.9% for Qwen3.6-35B-A3B and 76.2% for Qwen3.6-27B, in another harness and not necessarily at our quantization.

**Longest possible run:** 33 hours for the screen and 50 for the second step, 83 in all, or about $7 of pod time.

## Stage C: proof

The reference patches of the 40 tasks are used first, to separate proving from fixing.

**The claim.** For each changed function: for every input outside condition C, the patched function returns the same value, raises the same exception and leaves the same state as the original. C is short, readable and published with the proof.

**A patch counts as proved only if all of these hold:**

- Nagini verifies the changed functions, including termination.
- Removing the annotations gives a syntax tree identical to that of the patch.
- C is false for at least one input recorded from the repository's existing tests, so the claim is not empty.
- Every assumption about an unchanged function is listed and survives testing against the running repository.
- The proof fails on seeded regressions: three per patch, each with a recorded input outside C on which behaviour changes.

**C1, coverage.** Proofs written with any help available.
**Pass:** at least 16 of 40 patches proved, and no seeded regression accepted.

**C2, local model.** The selected model writes the annotations, with verifier feedback and a 50-minute limit per patch.
**Pass:** at least 8 of 40 patches proved, and no seeded regression accepted.

**If C1 fails:** try Lean with a translator for a subset of Python, on the same 40 patches, before changing the goal.
**If only C2 fails:** improve the feedback, automation and lemma library, or add a specialist prover, and repeat on new tasks.

## What stays trusted

Nagini, Viper, Z3, the listed assumptions, the difference between Python versions, the containers and the reading of C. The check that removes annotations is a candidate for a Lean proof. Whether C matches what the issue's author meant cannot be proved.

## Known weaknesses

- The pass marks for stages B and C are judgements, set before any run. 40 tasks give a wide margin of error.
- Verified is contaminated: models may have seen its fixes. Stage B selects a model and supports no public claim.
- Passing the pilot does not show that 87.2% on Pro V2 is reachable. The best published score found for our candidates on Pro V1 is 51.4%.
- A full Pro V2 run at 50 minutes per task takes up to 535 hours, about 22 days, and about $43 of pod time before grading.

## Order

Stage A, then C1, then B, then C2. C1 needs no local model and tests the least certain part of Part 3 early.

This plan, the samples and the network lock are frozen before stage A. The harness of each later stage is frozen with its own hash before that stage runs.

## Sources

- SWE-bench Pro V2: https://github.com/scaleapi/SWE-bench_Pro-os/tree/main/v2 and https://arxiv.org/abs/2610.24206
- Qwen scores: https://arxiv.org/pdf/2606.17454
- SWE-Proof: https://arxiv.org/abs/2609.21190
- Nagini: https://github.com/marcoeilers/nagini

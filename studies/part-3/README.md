# Part 3 studies

Records of three experiments: selecting a local model on real Python issues, proving in Lean that a fix changes nothing outside a stated condition, and giving the model a record of its own work after a history summary.

The model, OpenCode 2.6.7 and the proofs ran on a MacBook Pro with an M3 Max and 36 GB of memory. The task containers, in which the agent's commands and the scoring ran, were CPU pods on Runpod, because the images of SWE-bench Verified are built for x86-64. No model ran there.

## Results

| Experiment | Pass mark, set before the run | Result |
| --- | --- | --- |
| Environment check, [`stage-a`](stage-a/RESULT.md) | 21 reference fixes resolve, 21 empty patches fail, the network lock holds | Passed |
| Model selection, 40 tasks, [`b`](b/PROTOCOL.md), [`b2`](b2/RULES.md), [`b4`](b4/RULES.md) | 28 of 40 resolved | Passed: Muse Glimmer 1.5 30B, 36 of 40 |
| Proofs about reference fixes, [`c1`](c1/RESULT.md) | 16 of 40 patches, no planted bug accepted | Passed: 17 of 40, 0 planted bugs accepted |
| Session record, reliability, [`d`](d/PLAN.md) | No fault in the audit of ten sessions | Passed: 0 faults |
| Session record, benefit, [`d`](d/PLAN.md) | More tasks resolved than without it, or as many in at most 85% of the time | Passed: 6 of 10 against 5 of 10 |

How far each result reaches:

- SWE-bench Verified is public, and models may have seen its fixes in training. The selection compares models under equal conditions. It does not estimate how often they fix new issues.
- Each model had one session per task.
- The proofs cover fixes written by the maintainers of the projects, not by the local model. A proof says what a fix leaves unchanged, not that it solves the issue.
- The benefit of the session record is a difference of one task in ten pairs, with one session per task and version.

The full Pro V2 run named as a goal in [`pilot-plan.md`](pilot-plan.md) was not attempted. It would take up to 22 days. [`AMENDMENTS.md`](AMENDMENTS.md) lists every change to the plan, with its date and reason.

## Data

| File | Content |
| --- | --- |
| [`data/sessions.csv`](data/sessions.csv) | All 200 scored sessions: result, time, calls by tool, tokens, summaries, tests, memory and pod cost |
| [`data/models.csv`](data/models.csv) | Totals per model |
| [`data/record-pairs.csv`](data/record-pairs.csv) | The ten tasks with and without the session record |
| [`data/record-audit.csv`](data/record-audit.csv) | Audit of the ten sessions with the record |
| [`data/record-repeats.csv`](data/record-repeats.csv) | Repeated reads and commands after the first summary, as defined in [`d/SECONDARY.md`](d/SECONDARY.md) |
| [`data/proofs.csv`](data/proofs.csv) | The 20 proved functions with their conditions and recorded inputs |
| [`data/errors.csv`](data/errors.csv) | Every pod or connection error, 13 in all. Sessions lost to one were repeated under the rule of the protocol |

`runs/<task>/<model>/` in `b`, `b2`, `b4` and `d` holds the patch, the test report and the result of each session. In `d`, the versions are `plain` and `record`.

In the files of the harness, `selection` is stage B, the two versions of the last experiment are stage D, and the model names are those of `models.json`.

## Check the proofs

This needs Lean 4.35.0 on the `PATH` and Python with the package `datasets`. The first command downloads the source files of the projects, which are not in this repository. The second builds the 20 proofs and checks that Lean rejects 60 planted bugs, in about a minute.

```sh
cd studies/part-3/c1
python extract.py
python check.py
```

## Frozen files

The `FROZEN` files hold SHA-256 hashes, written before each experiment. Those in `c1` are relative to `c1`, the others to this folder. To check the last experiment:

```sh
cd studies/part-3
shasum -a 256 -c d/FROZEN-D.txt
```

`d/secondary.py`, `data/build.py` and this file were written after the results.

## What is not here

The event streams, the request and call logs, the ledgers and the test logs are not in the repository. `data/build.py`, the audit and the scorer of `d` read them and do not run on these files alone. Sessions lost to an error and practice sessions are not included either.

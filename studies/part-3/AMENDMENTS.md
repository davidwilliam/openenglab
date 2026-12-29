# Amendments after the freeze

The first freeze is in `FROZEN-1.txt`. `FROZEN.txt` holds the current hashes.

1. 2026-12-25, during the first stage A runs: `runpod/pod.py` now waits and retries when Runpod reports no free machine (HTTP 400). Before the change, one run (django__django-11299, reference) had finished and one had failed to start. No rule, sample or verifier changed.

## Amendment 2, 2026-12-25: stage C1 continues in Lean

Nagini can reach at most 15 of the 40 patches (`c1/RESULT-nagini.md`), so the plan's fallback applies. The counting rules that name Nagini are replaced by `c1/CRITERIA-lean.md`, approved by David before any patch was counted. The 40 patches, the pass mark of 16 and the rule that no seeded regression may be accepted are unchanged. Six function proofs already existed as trials when the criteria were frozen. The checker, the translator and the Lean definitions are frozen in `c1/FROZEN-C1.txt`. `lean/PyDiff/Lemmas.lean` and `proofs/` stay open: they hold only definitions and theorems that the Lean kernel checks. The program that checks recorded inputs is frozen separately before it runs.

## Amendment 3, 2026-12-25: two changes to the C1 tools, before any patch was counted

1. `gen.py`: a proof file may prove the claim itself in a theorem `main`, instead of one obligation per change site. The claim is still written by `gen.py` and is unchanged. Reason: a patch that adds a local variable needs a second general theorem (`contained_off` in `Lemmas.lean`), which the first form cannot use.
2. `translate.py`: the alignment enters a `for` loop whose target is a tuple. The check that both halves of the paired program equal the direct translations applies to it as well.

New hashes are in `c1/FROZEN-C1.txt`. All earlier proofs were checked again.

## Amendment 4, 2026-12-25: after the first run of the recorded inputs

First run: 6 of 40 patches count (`c1/inputs/first/judge.txt`). The patched versions behaved as the originals in every stable test wholly outside C.

1. Planted bugs that no recorded test saw were replaced, as the rule set before the run allows: Django15278 (1), Django15252 (3), Django12754 (2), Django14855 (1), Xarray6599 (1), Sphinx9229Doc (1), Sphinx9229Content (1), Sklearn13328 (1). The earlier ones are in `c1/inputs/first/proofs`.
2. `p3rec.py`: the plain runner overwrote its records with an empty file at exit (both sympy patches had no records). `config.py`: the test file of psf__requests-2931 was wrong (no test ran).
3. matplotlib__matplotlib-23412: the assumption that `(0, p)` and the stored dash pattern are the same value failed on 49 of 248 inputs, where the stored offset is `0.0`. Its condition was widened from `self._dash_pattern[0] != 0` to `type(self._dash_pattern[0]) is not int or self._dash_pattern[0] != 0`. This change was made after seeing the records, so results are reported with and without this patch.
4. django__django-12663 does not count: all 12 recorded inputs are inside its condition.

## Amendment 5, 2026-12-25: after the second run of the recorded inputs

Second run: 15 of 40 patches count (`c1/inputs/second/judge.txt`), one of them with the condition widened in amendment 4. Planted bugs that no recorded test saw were replaced again: Sympy11618 (3), Requests2931Encode (2), Requests2931Url (1). Nothing else was changed; only these two tasks were run again.

## Amendment 6, 2026-12-26: Qwen4-35B-A3B is added to stage B

Approved by David after the ten-task screen and before any Qwen4 session. The rules are in `b2/RULES.md`, frozen in `b2/FROZEN-RULES.txt`. The stage B run in `b/` continues unchanged; no frozen file was edited. The final selection of the model waits for the Qwen4 result.

## Amendment 7, 2026-12-26: Inkling 2 Mini on the ten screening tasks

Approved by David before any Inkling session. The rules are in `b3/RULES.md`, frozen in `b3/FROZEN-RULES.txt`. It runs after Qwen4. No frozen file was edited.

## Amendment 8, 2026-12-27: Muse Glimmer 1.5 is added to stage B

Approved by David while the Qwen4 run was in progress and before any session with the model. The rules are in `b4/RULES.md`, frozen in `b4/FROZEN-RULES.txt`. It runs after Qwen4 and before Inkling 2 Mini, which moves back by one place; the rules in `b3/RULES.md` are otherwise unchanged. No frozen file was edited.

## Amendment 9, 2026-12-28: Inkling 2 Mini is withdrawn from Part 3

Decided by David while Muse Glimmer 1.5 was in its 40 tasks (24 of 27 resolved), to keep Part 3 from growing further. The model was never downloaded and no session was run, so there is no result. It may be considered for Part 4. The model of Part 3 is selected among those that completed 40 tasks. The rules in `b3/` remain as written and are not used.

## Amendment 10, 2026-12-28: stage C2 and the side tests move to Part 4

Approved by David. Stage C2 (the local model writes the fix and its proof) was not built or run. The 64K and 128K context test, the search for other December 2026 models and the comparison of inference engines also move. Part 3 keeps stages A, B and C1 and adds one experiment, the selected model with and without PCM, whose plan needs David's approval before any scored session.

## Amendment 11, 2026-12-28: stage D is approved

David approved the ten tasks in `d/final-tasks.json`, the pass marks in `d/PLAN.md` and the start of the scored run once the development sessions are clean. No session of stage D had been run. The files are frozen in `d/FROZEN-D.txt` after development and before the first scored session.

## Amendment 12, 2026-12-28: a Lean proof about the session record is added

Approved by David before any scored session of stage D. It covers a Lean model of `plugins/pcm-record/record.ts`: after any summary, every recorded call is still visible in the history, listed in the record, or counted there as left out. A comparison on enumerated inputs links the model to the code. It says nothing about whether the record helps the model, and the plugin is not described as proved correct.

## Amendment 13, 2026-12-28: stage D is frozen and started

Development ended with clean sessions. `d/FROZEN-D.txt` fixes the harness, the plan, the tasks, the audit, the scorer and the plugin before the first scored session.

## Amendment 14, 2026-12-28: no further PCM experiment in Part 3

Decided by David before any scored result of stage D: the proof G14 and the reliability result, if confirmed, are enough. A memory test after summaries and a "verified" label for patches were considered and not added. The measure in `d/SECONDARY.md`, written before any scored result, uses the same sessions and is reported. The benefit test is reported whatever it shows.

## 15. Stage D finished (2026-12-29)

The 20 scored sessions ended at 03:12. Benefit: pass, `record` resolved 6 of 10 and `plain` 5 of 10, time ratio 0.934. The difference is one task, sympy-14248, with one session per task and version. Reliability: pass, no audit fault in the 10 `record` sessions; one of them (xarray-3993) had no summary, so the record was used in 9. Two sessions of sympy-14248, one of each version, were lost to a DNS failure on the laptop and repeated once each, as PLAN.md allows; both are kept in `d/lost/`. The frozen files are unchanged. `d/secondary.py` was written after the results, from the definition in `d/SECONDARY.md`; its output is `d/secondary-result.txt`.

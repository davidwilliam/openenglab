# Stage D, the selected model with and without PCM

Approved by David on 2026-12-28: the ten tasks in `final-tasks.json`, the pass marks below, and the start of the scored run once the development sessions are clean. Frozen on 2026-12-28 after development.

## What the stage B records show (2026-12-28, Muse Glimmer at 27 of 40)

| | Muse Glimmer 1.5 | Qwen3.8-27B | Qwen4-35B |
|---|---:|---:|---:|
| Sessions | 27 | 40 | 40 |
| Sessions with a history summary | 11 | 19 | 27 |
| Failures | 3 | 9 | 10 |
| Failures with a summary | 3 | 8 | 10 |
| Failures without a summary | 0 | 1 | 0 |
| Reads of a file already read before a summary and not edited since | 115 of 578 | 81 of 594 | 244 of 888 |
| Share of session time spent writing summaries | 5% | 4% | 10% |

Tool time is 7% to 11% of session time. Hard tasks last longer and so reach a summary more often: this is a correlation, not evidence that summaries cause the failures. "Not edited" covers the edit and write tools, not changes made by shell commands. Rereads can cover other line ranges of the same file.

## Proposed mechanism

One new PCM function. The plugin keeps a record of the session outside the history, extending the Part 2 ledger: files changed, files and line ranges read, test commands with exit codes, time left. After a summary, the record is added to the model's context. Size capped. Both arms keep the same tools, prompt, limits and summary settings.

## Proposed comparison

- Development only on stage B tasks. Scored tasks: 10 new SWE-bench Verified tasks, drawn by a fixed seed from the harder ones outside the 40.
- Two sessions per task, with and without the record, order alternated, 50 minutes each. No repeats except for the lost-run rule.
- Guarantee: in every PCM session, each recorded entry agrees with the independent log of the bridge and no recorded entry is lost at a summary.
- Benefit: PCM resolves more issues, or as many with at least 15% less total session time.
- Reported in any case: timeouts, summaries, rereads, tokens. Ten pairs cannot support a statistical claim about the resolve rate.

## State on 2026-12-28, 11:10

- Plugin: `plugins/pcm-record` in the public repository's working copy, not committed. 8 unit tests; `live.mjs` passes in OpenCode 2.6.7 with a scripted model (two summaries, one restart).
- Tasks: `draw.py`, seed 20261228, from the 41 Verified tasks rated 1 hour or more outside the 40 of stage B and the smoke tasks, at most 3 per repository. `check_env.py`: the first 13 all score the reference fix resolved and an empty patch not resolved ($0.03). `final-tasks.json` has the first 10.
- Harness: `stage_d.py`, a copy of stage B's with the arms `plain` and `record`; the arm that runs first alternates by task. `audit.py` checks the ledger and the text sent to the model against the bridge's own log.
- Before the freeze: development sessions on stage B tasks with the selected model, not scored. The plugin may change until the freeze and not after it.
- Tasks in which neither session reaches a summary say nothing about the record. They stay in the totals and are listed separately.

## Rules fixed with the approval

- Model: Muse Glimmer 1.5 30B, by the rule of stage B. Final result 36 of 40, before Qwen3.8-27B (31 of 40).
- Resolved: the official SWE-bench Verified evaluation. Total session time: the sum of `agent_s` over the ten tasks, a session stopped at the limit counting as measured.
- Benefit passes if `record` resolves more tasks than `plain`, or the same number with a total time of at most 85% of that of `plain`. Otherwise the record did not help on these tasks, and that is what is reported.
- Reliability passes if `audit.py` finds no fault in any of the ten `record` sessions. After the freeze, a fault is reported and the plugin is not changed.
- Only a session lost to a pod or harness error is repeated. A model failure, a timeout or an empty patch is a result.
- With ten tasks a difference of one is weak evidence, and the report says so.

## Development log, 2026-12-28

- django-10097, `record`, context forced to 36,000 and 900 s: two summaries, record sent in all 10 later requests, audit without faults. Stopped at the limit without a patch, which the forced settings explain at least in part.
- Plugin: a command without text and a change without a path are now listed; section sizes are whole numbers. `formal/PCM/Record.lean` proves the accounting for the model of `record.ts`; 256,160 lists compared with the code, 0 mismatches.
- Audit: `test_audit.py` plants errors in a copy of a session. The first audit missed two (an invented line, a wrong line range), so the audit now rebuilds the whole text from the log. All 13 planted errors are found.
- A queued run was stopped seconds after its start and started again; no session was affected.
- Real settings: django-10097 `plain`, 746 s, no summary, resolved. sphinx-9229 `record`, 3,001 s (limit), five summaries, record in 90 requests, audit without faults, not resolved (nor in stage B without the record). No harness error. Different tasks, so not a comparison.
- Practice was clean, so the files were frozen in `FROZEN-D.txt` and the scored run was started. The plugin did not change after the practice at the real settings.

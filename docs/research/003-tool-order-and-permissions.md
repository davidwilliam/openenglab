# Permission checks and tool order (Phase 2C)

24 December 2026

The engineering experiment utilized OpenCode 2.6.7 alongside Ollama 0.40.14 serving the qwen3-coder:30b model directly on macOS, employing fresh archived standalone sessions within disposable Git projects for each trial while maintaining default OpenCode settings outside those isolated environments.

Qwen authored changes to the [pcm-tools plugin](../../plugins/pcm-tools/README.md), including the [checker script](../../scripts/check-opencode-run.mjs), tests, examples, and documentation. The [method](https://openenglab.com/method/#bootstrapping) describes who designed the trials, assembled the drafts and ran the checks.

Default deny rules blocked out-of-scope write and shell requests. A separate `tool.use` policy restricted read access despite permission allowance. Registry pruning limited tools offered to the model.

Five sessions with only the write tool available all wrote the same content twice. An edit permission hook then blocked all five duplicate writes in five fresh sessions using the same prompt. Qwen replied `DONE` each time even when the extra write was blocked.

The original checker accepted ten successful read and edit sequences. Seven of these had both calls within a single model step. The new `--sequential` flag rejected those seven. Ten write-then-read trials showed both calls in one step. Eight initial reads reported missing files.

## Matched trials

Both configurations applied an identical single-change limit. The control group offered both tools immediately. The staged plugin released the second tool only in a later step after successful completion of the first tool request.

Both configurations use identical revised prompts for each task with ten unseeded trials recorded per table cell. A pass requires correct file generation along with exact completion of tools using expected arguments and exactly one call per step.

| Task            | Both tools offered | Staged |
| --------------- | ------------------ | ------ |
| Write then read | 10/10              | 10/10  |
| Read then edit  | 6/10               | 2/10   |

Qwen requested edits too early in 8 of the 10 staged edit trials. One control edit timed out at 25 seconds and was counted as a failure. The results were sensitive to wording and task, making broad conclusions premature due to the small sample size.

## Documentation task

A Python statistics module contained incorrect documentation stating that `standard_deviation` raises `ValueError` for singleton inputs. In reality, the function returns `0.0` for such cases. When tools were available, Qwen correctly removed the false error claim in all five attempts but failed to document the actual return behavior.

The implementation required a singleton return value of `0.0` in `Returns` and an empty-input `ValueError` in `Raises` to meet specific prompt requirements. All five repeats with both tools available and all five staged trials satisfied these requirements consistently.

All fifteen module copies retained identical executable code. The same set of 15 Python tests passed on every copy of the statistics module, even when the documentation was incomplete.

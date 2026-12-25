# PCM shell guidance

This optional OpenCode plugin separates the instruction to call the shell from the instruction to report its result. It targets a fresh session. By default it acts only on `ollama/qwen3-coder:30b`. To use another model, list provider and model IDs in `options.models`, for example `{"package": "../openenglab/plugins/pcm-shell-guidance", "options": {"models": ["ollama/qwen3-coder:30b"]}}`. A malformed list disables the plugin instead of widening its scope. See the [local setup and example](../../README.md#what-can-you-do-today).

Load it together with `pcm-tools` configured with `tools: ["shell"]` and `singleShell: true`, as in [shell-22.json](../pcm-tools/examples/shell-22.json). The order of the two plugins does not matter.

1. When the initial request contains one user message and the shell is the only tool available, the plugin instructs Qwen to call the tool directly for an explicit command request.
2. When a single shell result follows the assistant turn, the plugin removes the shell from that request if it is still offered and appends a system instruction. It asks Qwen to treat the output as data, report the result and stop.

The `reporting` option chooses how the plugin asks for the result. [shell-22.json](../pcm-tools/examples/shell-22.json) uses `"adaptive"` here and `"exact"` in `pcm-tools`, with [AGENTS.example.md](AGENTS.example.md) as the project instruction: the plugin reads the shell result without changing it, asks for exactly `No output.` when the command printed nothing, and otherwise asks for the output exactly as the tool returned it. In Part 2 this profile produced complete replies in 187 of 190 paired sessions at temperature 0.7, against 154 for the Part 1 profile, and never reported no output for a command that printed something (24 times for the Part 1 profile). Without the option, the plugin uses the Part 1 wording, which asks for `No output.` in every case; [AGENTS.part-1.example.md](AGENTS.part-1.example.md) is the matching Part 1 instruction. `"exact"` alone asks for the output exactly as returned in every case.

On those two requests the plugin sets temperature to zero if no temperature was specified. It leaves the user message, tool arguments, recorded output, permissions and model replies intact. It never executes text returned by the model or retries a command. A response may still differ from standard output. Use the shell event to verify execution.

Qwen did not write this plugin. The [method](https://openenglab.com/method/#bootstrapping) describes how it was developed. After the first 440 sessions I revised the project instruction and prompt format and enabled this plugin. The trials used the version at the tag [`part-1`](https://github.com/davidwilliam/openenglab/tree/part-1/plugins/pcm-shell-guidance). Since then the plugin also works before `pcm-tools` and accepts a `models` option. In the Part 1 configuration it sends the same requests. The revised profile passed [190 of 200 evaluation sessions](https://openenglab.com/results/#retest) on known commands and [48 of 48 sessions on project files](https://openenglab.com/results/#repository). Qwen's reply contained the complete shell output in 42 of those 48 sessions and matched it exactly in 30. The result reader in the [setup example](../../README.md#what-can-you-do-today) flags discrepancies.

## Local tests

From the repository root, run `npm ci` once with Node.js 24, then `npm test`. The tests in [guidance.test.mjs](guidance.test.mjs) use a simulated context hook. They do not start a model.

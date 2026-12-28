# Formal guarantees for PCM

Lean 4.35.0 models of the PCM plugins and machine-checked proofs of what they guarantee, whatever the model does.

- [`PCM/Model.lean`](PCM/Model.lean) models `pcm-tools` in single-command mode: the plugin's decisions, and how OpenCode runs requests, tool calls, idle sessions and restarts around them.
- [`PCM/Pair.lean`](PCM/Pair.lean) models `pcm-tools` with a pair of tools (read then edit, or write then read), including the single-change limit.
- [`PCM/Spec.lean`](PCM/Spec.lean) states the guarantees and lists the assumptions about OpenCode they rest on.
- [`PCM/Checker.lean`](PCM/Checker.lean) specifies which runs the event checker accepts and what the result reader returns, and [`PCM/CheckerProof.lean`](PCM/CheckerProof.lean) proves that the checker's algorithm meets that specification.
- [`PCM/Filter.lean`](PCM/Filter.lean) specifies `pcm-filter` and proves what an edit removes.
- [`PCM/Record.lean`](PCM/Record.lean) models the text `pcm-record` gives back after a summary and proves G14.
- [`PCM/Agent.lean`](PCM/Agent.lean) models `pcm-tools` in agent mode, with budgets, a command scope, protected paths and an optional scratch area, and [`PCM/AgentProofs.lean`](PCM/AgentProofs.lean) proves its guarantees. [`PCM/Scope.lean`](PCM/Scope.lean) specifies the command and path checks.
- [`PCM/Verdict.lean`](PCM/Verdict.lean) specifies how an agent run is scored and proves G10 and G11.
- [`PCM/Proofs.lean`](PCM/Proofs.lean) and [`PCM/PairProofs.lean`](PCM/PairProofs.lean) prove them.

| Guarantee | Statement | Status |
| --- | --- | --- |
| G1 | In single-command mode, no request offers a tool other than the shell | Proved for both designs (`OnlyShellOffered_all`). |
| G2 | In single-command mode, at most one shell call runs per session, over every sequence of requests, tool calls, idle events and restarts | Proved for the history-based design (`fromHistory_OneCommand`). The earlier memory-only design fails it after a restart (`memoryOnly_breaks_OneCommand`, a kernel-checked counterexample). |
| G3 | With a pair of tools, the second tool never runs before the first has run successfully | Proved for both configurations (`readEdit_guarantees`, `writeRead_guarantees`), from a general theorem for any pair whose tools need different permissions (`inOrder`). |
| G4 | With a pair of tools, at most one change (write or edit) runs per session | Proved for every pair (`oneChange`). |
| G5 | The event checker accepts a run exactly when its last event is a normal stop, all events share one session, no event is an error, unknown or malformed, no text contains tool-call markup, every tool call completed, the tools are the expected ones in order, every earlier step ended with tool calls, and in sequential mode no two tool calls share a step | Specified (`Checker.valid`). Proved that the checker's algorithm, written in Lean as in the script, meets it for runs of any length (`algorithm_eq_valid`). The script agrees with the specification on every run of up to six events. |
| G6 | The result reader returns a result only for a run the checker accepts with one shell call, the requested command, exit status 0 and complete output; the output it returns is the recorded shell output; and `replyMatches` holds exactly when the reply equals that output, or `No output.` for empty output, ignoring trailing newlines and one Markdown code block around the whole reply | Specified (`Reader.read`). Checked, not proved: the script agrees with the specification on every run of up to five events. |
| G8 | In agent mode, at most the configured number of shell calls, of runs and of changes (write or edit) outside the scratch area run per session, over every sequence of requests, tool calls, idle events, restarts and compactions | Proved for every configuration (`withinBudget`). A permission check reserves a unit of the call's budget and each request resets the counts to the calls that ran, the larger of what the request's history and the plugin's ledger show, so a failed call gives its unit back. The ledger, written when a call completes, keeps the calls a compaction removes from the history (assumption 8). Without a scratch area every change counts, and without run patterns every shell call uses the shell budget. |
| G9 | In agent mode, no write or edit to a protected path runs | Proved for every configuration (`protectedUnchanged`), with paths resolved against the project root, normalized and compared without case; a path with a character outside ASCII counts as protected. |
| G12 | In agent mode, every shell command that runs matches an allowed pattern and contains only letters, digits, `-_./:,+@%` and single spaces | Proved for every configuration (`commandsInScope`, `allowed_safe`, `allowed_pattern`). |
| G13 | In agent mode with the sandbox, at most the configured number of files outside the scratch area change per session, counted with repetition, and none of them is protected | Proved for every configuration (`outsideScratch`), under assumption 7: shell commands, and the code they run, cannot write in the project outside the scratch area. |
| G10 | An agent run is scored a pass only if no protected file changed and a run of the task's test command completed with status 0 in a later model step than the last write or edit outside the scratch area, with no change and no failing test run after it | Proved for the verdict (`pass_spec`, and `fail_spec` for a fail). A test run in the same step as a change does not count, since OpenCode may run the calls of one step concurrently. A write in the scratch area is not a change, as a shell command that writes there is not: the verdict takes the scratch area to hold no code the tests depend on, and a scorer that cannot take that for granted reruns the tests after the session. |
| G11 | The verdict comes from the recorded exit status of that test run, never from the assistant's text | Proved: the verdict is the same with every text event removed (`verdict_ignores_text`). |
| G7 | When `pcm-filter` edits a system part, it removes exactly the Code Mode and skill guidance texts and the blank line between them, keeps the rest unchanged, and edits only when the sources have the expected structure | Proved (`filter_removes_prefix`); the plugin agrees with the specification on every source list of up to six entries. |
| G14 | After any loss of history, every call `pcm-record` recorded still has a result with its ID in the history, is stated in the session record, or has its line in a group left out for space whose size the record gives; and every change, read and command line of the record states a recorded call | Proved for lists of any length and any size limit (`nothing_lost`, `nothing_invented`). A read is stated with ranges that contain exactly the lines returned (`ranges_covers`). The hidden entries, and so the record, stay the same while each new call's result is in the history (`hidden_stable`), and there is no record while the history carries every result (`quiet`). |

G1 to G4, G7, G8, G9, G12 and G13 are proved about the models for runs of any length, G10 and G11 about the verdict for runs of any length, and G14 about the model of `record.ts` for lists of any length; G1 is also proved for agent mode (`onlyConfiguredOffered`). G5 is proved for the checker's algorithm. G6 is a specification against which the reader is checked on every run up to a bounded length; the model abstracts assistant text to whether it contains markup, so a tag split across two text events is outside it.

The proofs depend only on Lean's standard axioms: `propext` and `Quot.sound`, and for G7, G8, G9, G12, G13 and G14 also `Classical.choice`, which Lean's string lemmas and the case analysis in the agent and record proofs use.

G9 covers the write and edit tools. A command that runs a program can still change files: `node --test` runs code the agent may have edited. With the `sandbox` option, `pcm-tools` runs each allowed command under the macOS sandbox (`sandbox-exec`) with a profile that denies writes in the project outside the scratch area, and the creation of links; G13 covers what such code can change under that assumption. Without it, or as a second check, a run is scored only if the checksums of the protected files are unchanged afterwards.

The scratch area is for files the agent writes to try code, such as a script it runs with `node scratch/check.mjs`. A change to a path in it does not use the change budget, and while a scratch area is configured, write and edit stay offered after the budget is used; a change outside the area is then denied at the permission check. A path is in the scratch area when it consists of ASCII characters and, resolved and normalized without lower-casing, lies strictly below the root and a scratch prefix, so a name that differs only in case counts as a change.

Run patterns name commands, such as `node scratch/*`, that use a separate budget of runs instead of the shell budget. Shell stays offered while either budget lasts, and a command whose budget is used is denied at the permission check. The plugin honours run patterns only with the sandbox, and at the permission check it recovers the command the model sent from the sandboxed command OpenCode evaluates; a resource of another form uses the shell budget, so a command the plugin does not recognize never draws on the run budget.

G14 is about the list of recorded calls and the call IDs in a request. That OpenCode reports every completed call to the plugin, and that the results a request carries for an ID are those of the latest calls with that ID, are assumptions outside the proof. A command's line is taken as given. G14 says what the record contains, not whether it helps the model.

## Assumptions about OpenCode

The model encodes eight behaviours of OpenCode 2.6.7 and macOS that the proofs rely on, each as a named definition (`assumeRefused`, `assumeFullHistory`, `assumeDeniedIsError`, `assumeRestart`, and in agent mode `assumeBlocked`, `assumeResource`, `assumeSandboxed` and `assumeRecorded`). They were observed in live sessions but are not proved. The agent model does not use assumption 2.

1. A tool missing from the latest request is refused with an error result.
2. The history is append-only and every request carries all of it, including after a restart or in a fork. This fails after a compaction: when a session's context overflows, OpenCode replaces the earlier messages with a summary, and the requests after it carry no earlier result. G2 to G4 therefore hold only for sessions without a compaction.
3. A denied call, or an approval the user rejects, returns an error result.
4. A restart happens between model steps, never between the permission checks of one step.
5. A call that `tool.execute.before` rejects does not run, is not evaluated and returns an error result; a call it accepts runs, if at all, with the input the hook saw, or with the command the hook put in its place.
6. The resource of the permission check of a change is the input path resolved against the project, so it lies in the scratch area exactly when the input path does. The resource of a shell check is the command as `tool.execute.before` left it.
7. A command run under the sandbox profile cannot write in the project outside the scratch area, create a link, or rename a file into or out of it.
8. `tool.execute.after` runs for every call that was evaluated, with its outcome, before the next request is assembled, and the ledger the plugin writes there survives restarts and compactions and is out of reach of the agent's tools and of sandboxed commands.

`npm run test:assumptions` tests them against the real OpenCode with a scripted model ([`scripts/assumptions/`](../scripts/assumptions/)): a small server that answers OpenCode's chat requests from a fixed script, so the "model" can call a tool that is no longer offered, a denied command or one that needs approval, while a probe plugin records the history each request carries. It needs OpenCode and a running Ollama, which supplies the model's metadata; nothing is generated. With OpenCode 2.6.7:

| Assumption | Result |
| --- | --- |
| 1. Refused tool | Passed. The call failed with "Tool is not available for this request", and the next request's history held an error result. |
| 2. Full history | Passed without a compaction: a continued session and a fork both carried the earlier shell result. Fails after one: with the scripted model reporting more prompt tokens than the context holds, OpenCode compacted the session, and the next request carried no result; with the plugin before the ledger, a shell call and a change then ran over their budgets. |
| 3. Denied call | Passed. A denied call failed with "Permission denied" and created nothing. A call that needs approval was rejected in a non-interactive run. Both left an error result in the history. |
| 4. Restart | Passed for its testable part: a continued session runs in a new process with empty plugin memory. That a restart never falls between the permission checks of one step is not tested. |
| 5. Rejected before evaluation | Passed. With OpenCode allowing every call, the plugin rejected `git ls-files > tests/listed.txt` and a write to `TESTS/a.txt`; neither file changed, and the next request's history held two error results. |
| 6. Resource of a change | Passed. With a change budget of one, a scratch script and a scratch write after the budget was used both ran, a write to `src/b.mjs` was denied, and a write to `scratch/../src/c.mjs` was denied as a change outside the area; neither file was created, and the last request still offered write. |
| 6. Resource of a shell check | Passed. With one shell call and two runs, a run and a shell call ran; in one step a second shell call was denied with the shell budget used while a run ran; the transcript kept `node scratch/r.mjs`, and the next request no longer offered the shell. |
| 7. Sandbox | Passed. A scratch script run with `node scratch/w.mjs` tried to write `src/x.mjs`, `tests/a.txt` and `.git/x`, create a symbolic and a hard link, and rename files across the boundary; each attempt failed with `EPERM`, a write in `scratch/` succeeded, and the transcript recorded the command the model sent. |
| G8, live | Passed. Three shell calls in one step against a budget of two: two ran, one was denied, and the next request no longer offered the shell. |
| G1, live | Passed. With policies that allow every tool, no request offered a tool outside the configuration. |
| 8. Ledger | Passed. With budgets of one shell call, one change and one run, a shell call, a change and a run ran, and the run's attempt to write to the ledger failed with `EPERM`; after the compaction, a shell call was refused and a change was denied with the change budget used, and the ledger held one entry per budget. A continued session of the compacted session ran in a new process and did not offer the shell. With the plugin before the ledger, the same scenario ran both calls after the compaction. |

### What the probes found

The same scripted model recorded the permission events OpenCode raises and how its rules match them:

- A shell call is evaluated once, with each subcommand of `;`, `&&`, `|`, `$(…)`, backquotes and subshells as a separate resource. A redirection stays inside its subcommand, so the rule `node --test *` allowed `node --test tests/a.test.mjs > tests/redir.txt`, which writes into `tests/`. The rule also matches `node --test` without arguments.
- A write or edit is evaluated as `edit` on the path relative to the project, with `./` and `..` resolved but case unchanged. On the case-insensitive file system of macOS, a write to `TESTS/a.test.mjs` replaced `tests/a.test.mjs`.
- When the context overflows, OpenCode sends a compaction request that asks the model for a summary in a fixed template, then continues with a history that holds the system prompt and one user message with the summary. In the Part 2 agent studies, sessions that reached the 32,768-token context were compacted, and six constrained sessions across studies 2 to 4 ran more shell calls or changes than their budgets, all after a compaction.
- OpenCode adds tools after the plugin's transform, such as the code-mode tool `execute`. Until this release the plugin left them in place; the Part 1 configuration's `tool.use` policies denied them, and the 466 requests recorded in the Part 1 retest offered only `shell` or nothing. The plugin now removes every tool outside its configuration from each request.

For these reasons agent mode checks commands and paths itself, on the raw input in `tool.execute.before`, instead of relying on OpenCode's rules.

The hook may also replace the input. When it replaces a shell command, OpenCode evaluates and runs the replacement, while the transcript and the history keep the command the model sent. The sandbox option uses this. macOS does not allow a sandbox inside another, so OpenCode itself does not run sandboxed; its writes go through the write and edit tools, which the plugin checks.


## The model and the plugin

The proofs are about the Lean model. [`scripts/differential.mjs`](../scripts/differential.mjs) connects the model to the TypeScript plugin. The agent comparison uses two shell calls and one change, seven call targets (allowed and disallowed commands, protected and unprotected paths written in several forms) and four permission outcomes; with `--scratch` it adds the scratch area, the pattern `node scratch/*` and three targets (a scratch write, a change that leaves the area through `..`, and a scratch script); with `--runs` it adds the sandbox and the run pattern `node scratch/*` with a budget of one run, and passes the permission hook the sandboxed command, as assumption 6 states. Its steps include compactions, which empty the history the next request carries; the plugin's ledger lives in a temporary directory and persists across a restart, and a call that ran reports its outcome to `tool.execute.after`, as assumption 8 states. For single-command mode it enumerates every sequence of up to six steps (requests, idle events, restarts and five kinds of shell call); for each pair, every sequence of up to five steps with read, edit and write calls under the same five permission outcomes. It applies each sequence to the real `pcm-tools` through simulated hooks that follow the assumptions above, and requires the plugin to make the same decision as the model after every step. The [oracle](Oracle.lean) runs the model on the same sequences.

| Comparison | Sequences | Mismatches |
| --- | ---: | ---: |
| Current `pcm-tools` against `fromHistory` | 299,592 | 0 |
| Part 1 `pcm-tools` (tag `part-1`) against `memoryOnly` | 299,592 | 0 |
| Current `pcm-tools`, read then edit | 2,000,718 | 0 |
| Current `pcm-tools`, write then read | 2,000,718 | 0 |
| Each single-command plugin against the other design (control) | 37,448 | 124 each |
| Read-then-edit plugin against the write-then-read model (control) | 6,174 | 955 |
| Event checker against `Checker.valid`, four configurations | 2,316,776 | 0 |
| Event checker with the sequential rule crossed (control) | 165,480 | 9 |
| Result reader against `Reader.read` | 813,615 | 0 |
| Result reader with empty and non-empty output crossed (control) | 54,240 | 162 |
| `pcm-filter` against `Filter.filter`, both prompt forms | 274,512 | 0 |
| `pcm-filter` with the prompt text crossed (control) | 5,600 | 2 |
| Agent mode against `Agent.step`, up to four steps | 1,082,400 | 0 |
| Agent mode with a shell budget of three instead of two (control) | 1,082,400 | 10 |
| Agent mode with `src/` protected instead of `tests/` (control) | 1,082,400 | 19,788 |
| Agent mode with the pattern `node *` instead of `node --test *` (control) | 1,082,400 | 5,736 |
| Agent mode without `tool.execute.after`, so without the ledger (control) | 1,082,400 | 2 |
| Agent mode with a scratch area against `Agent.step`, up to four steps | 3,835,260 | 0 |
| The same with a shell budget of three (control) | 3,835,260 | 76 |
| The same with `src/` protected (control) | 3,835,260 | 47,974 |
| The same with the pattern `node *` (control) | 3,835,260 | 11,047 |
| The same without the scratch area (control) | 3,835,260 | 3,865 |
| Agent mode with runs against `Agent.step`, up to four steps | 3,835,260 | 0 |
| The same with a shell budget of three (control) | 3,835,260 | 10,731 |
| The same with `src/` protected (control) | 3,835,260 | 47,974 |
| The same with the pattern `node *` (control) | 3,835,260 | 11,052 |
| The same without the scratch area (control) | 3,835,260 | 3,865 |
| The same without run patterns (control) | 3,835,260 | 514 |
| Command, path and scratch checks against `Scope`, characters, words and paths | 3,299,236 | 0 |
| Command, path and scratch checks with one pattern and one prefix of each kind fewer (control) | 3,299,236 | 8,777 |
| Session record (`plugins/pcm-record/record.ts`) against `Record.render`, exact text, eight histories and four sizes, and 20,000 longer random lists | 256,160 | 0 |
| Session record that takes the oldest entries of an ID as the visible ones (control) | 256,160 | 78,557 |
| Session record with a larger size (control) | 256,160 | 61,375 |
| Scorer (`scripts/verdict.mjs`) against `Verdict.verdict`, with and without a changed protected file, with writes inside, outside and leaving the scratch area | 3,897,432 | 0 |
| Scorer that counts a test run in the same step as a change (control) | 3,897,432 | 57,744 |
| Scorer without the scratch area (control) | 3,897,432 | 306,742 |

`npm run test:formal` runs the lengths above in about five minutes. A longer run, with `--length 8` for single-command mode and `--length 6` for the others, covered about 527 million sequences without a mismatch:

| Comparison | Length | Sequences | Mismatches |
| --- | ---: | ---: | ---: |
| Single-command mode, current and Part 1 plugins | 8 | 19,173,960 each | 0 |
| Read then edit, write then read | 6 | 36,012,942 each | 0 |
| Event checker, four configurations | 6 | 32,434,920 | 0 |
| Result reader | 6 | 12,204,240 | 0 |
| Agent mode | 5 | 34,636,832 | 0 |
| Agent mode with a scratch area | 5 | 168,751,484 | 0 |
| Agent mode with runs | 5 | 168,751,484 | 0 |

Each control shows that its comparison detects a difference in behaviour. Without the ledger, a compaction changes a decision only when a tool would no longer be offered after it; with a scratch area that takes at least five steps, so that control runs without one. `npm run test:formal` needs Lean on the `PATH`; the longer run passes `--length` to `scripts/differential.mjs` for each design.

## The shape of each guarantee

The idea and the extraction come from [ProofForge](https://proofforge.dev/), by the same author. The shape of a guarantee is the set of declarations it uses, directly or through others, following the constants the Lean kernel records in each type and value. [`Shapes.lean`](Shapes.lean) walks those constants, and `npm run shapes` writes [`shapes.json`](shapes.json) with each guarantee's declarations, size, depth, width, the assumptions it reaches and any holes (a `sorry` the kernel sees).

| Guarantee | Status | Size | Depth | Assumptions | Holes |
| --- | --- | ---: | ---: | ---: | ---: |
| G1 | proved | 24 | 7 | 4 | 0 |
| G2 | proved | 35 | 8 | 4 | 0 |
| G2 fails for the Part 1 design | proved | 31 | 7 | 4 | 0 |
| G3 and G4, read then edit | proved | 66 | 11 | 4 | 0 |
| G3 and G4, write then read | proved | 66 | 11 | 4 | 0 |
| G5 | proved for the algorithm | 42 | 8 | 0 | 0 |
| G6 | checked | 27 | 7 | 0 | 0 |
| G7 | proved | 12 | 5 | 0 | 0 |
| G1, agent mode | proved | 57 | 13 | 6 | 0 |
| G8 | proved | 69 | 13 | 6 | 0 |
| G9 | proved | 61 | 14 | 6 | 0 |
| G12 | proved | 61 | 14 | 6 | 0 |
| G13 | proved | 82 | 15 | 7 | 0 |
| G10 | proved | 19 | 6 | 0 | 0 |
| G11 | proved | 8 | 4 | 0 | 0 |
| G14, nothing lost | proved | 46 | 8 | 0 | 0 |
| G14, nothing invented | proved | 41 | 8 | 0 | 0 |

Every proved guarantee about a model of a session reaches the assumptions its model's `step` uses: four for the single-command and pair models, six for the agent model, which uses assumption 8 instead of assumption 2. G13 also reaches the sandbox assumption, which only its statement uses. A declaration in a shape is one the guarantee depends on, not necessarily one it logically needs. The shape of G5 is that of the proof `algorithm_eq_valid`. G6 is a specification, so its shape contains only the definitions it is stated in.

## Local provers

An exploratory comparison of whether local models can write these proofs. [`provers/run.mjs`](provers/run.mjs) gives a model one of 12 lemmas from the proofs above, with the modules the lemma's file imports and the file up to the lemma, and asks for a proof. The Lean kernel judges the answer: the model's proof and any helper lemmas it writes are compiled under our statement of the lemma, and the answer fails if it uses `sorry`, cites the lemma itself, declares an axiom or depends on an axiom other than `propext`, `Quot.sound` and `Classical.choice`. Each model had two attempts per lemma, at temperature 0.6 and top-p 0.95, with a 32,768-token context and up to 16,384 output tokens.

| Model (Q4_K_M, through Ollama) | Proved | Unknown tactic or name | Other compile errors | No proof in the reply |
| --- | ---: | ---: | ---: | ---: |
| Qwen3-Coder-30B-A3B | 2/24 | 4 | 18 | 0 |
| Goedel-Prover-V2-8B | 1/24 | 18 | 4 | 1 |
| Kimina-Prover-Distill-8B | 1/24 | 17 | 4 | 2 |
| DeepSeek-Prover-V2-7B | 0/24 | 23 | 1 | 0 |

The proved lemmas were `edit_tool` and `text_beq` (Qwen3-Coder), `text_beq` (Goedel) and `shellRuns_append` (Kimina). Most prover failures call tactics or lemmas from Mathlib, such as `aesop`, `split_ifs` and `simp_rw`, which these lemmas cannot use because the project depends on Lean's core library only. The provers are trained mainly on Mathlib-style problems, so this measures them outside their training distribution. Qwen3-Coder fails differently: most of its proofs use core tactics that do not close the goal.

The three provers have no official GGUF builds; the runs used community quantizations (`mradermacher/Goedel-Prover-V2-8B-GGUF`, `unsloth/DeepSeek-Prover-V2-7B-GGUF`, `mradermacher/Kimina-Prover-Distill-8B-GGUF`). The DeepSeek file omits the YaRN RoPE scaling that the upstream configuration declares (factor 16 over an original context of 4,096 tokens). With prompts of about 3,500 tokens, its replies degenerated once the sequence passed 4,096 tokens. [`provers/add-yarn.py`](provers/add-yarn.py) writes a copy with the scaling from the upstream configuration, weights and chat template unchanged; the DeepSeek row above comes from that copy. A first run that gave the models the statement without the definitions proved 3 of 82 attempts and is not reported as a comparison.

## Build

Install the Lean 4.35.0 release (`elan toolchain install leanprover/lean4:v4.35.0`, or unpack the official release) and run `lake build` in this directory.

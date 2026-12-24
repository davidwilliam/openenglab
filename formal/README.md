# Formal guarantees for PCM

Lean 4.35.0 models of the PCM plugins and machine-checked proofs of what they guarantee, whatever the model does.

- [`PCM/Model.lean`](PCM/Model.lean) models `pcm-tools` in single-command mode: the plugin's decisions, and how OpenCode runs requests, tool calls, idle sessions and restarts around them.
- [`PCM/Spec.lean`](PCM/Spec.lean) states the guarantees and lists the assumptions about OpenCode they rest on.
- [`PCM/Proofs.lean`](PCM/Proofs.lean) proves them.

| Guarantee | Statement | Status |
| --- | --- | --- |
| G1 | In single-command mode, no request offers a tool other than the shell | Proved for both designs (`OnlyShellOffered_all`). |
| G2 | In single-command mode, at most one shell call runs per session, over every sequence of requests, tool calls, idle events and restarts | Proved for the history-based design (`fromHistory_OneCommand`). The earlier memory-only design fails it after a restart (`memoryOnly_breaks_OneCommand`, a kernel-checked counterexample). |

The proofs depend only on Lean's standard axioms `propext` and `Quot.sound`.

## Assumptions about OpenCode

The model encodes four behaviours of OpenCode 2.6.7 that the proofs rely on. They were observed in live sessions but are not proved.

1. A tool missing from the latest request is refused with an error result.
2. The history is append-only and every request carries all of it, including after a restart or in a fork.
3. A denied call, or an approval the user rejects, returns an error result.
4. A restart happens between model steps, never between the permission checks of one step.

## The model and the plugin

The proofs are about the Lean model. [`scripts/differential.mjs`](../scripts/differential.mjs) connects the model to the TypeScript plugin. It enumerates every sequence of up to six steps (requests, idle events, restarts and five kinds of shell call), applies each one to the real `pcm-tools` through simulated hooks that follow the assumptions above, and requires the plugin to make the same decision as the model after every step. The [oracle](Oracle.lean) runs the model on the same sequences.

| Comparison | Sequences | Mismatches |
| --- | ---: | ---: |
| Current `pcm-tools` against `fromHistory` | 299,592 | 0 |
| Part 1 `pcm-tools` (tag `part-1`) against `memoryOnly` | 299,592 | 0 |
| Each plugin against the other design (control) | 37,448 | 124 each |

The control shows that the comparison detects a difference in behaviour. Run all of it with `npm run test:formal`, which needs Lean on the `PATH`.

## Build

Install the Lean 4.35.0 release (`elan toolchain install leanprover/lean4:v4.35.0`, or unpack the official release) and run `lake build` in this directory.

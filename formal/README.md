# Formal guarantees for PCM

Lean 4.35.0 models of the PCM plugins and machine-checked proofs of what they guarantee, whatever the model does.

- [`PCM/Model.lean`](PCM/Model.lean) models `pcm-tools` in single-command mode: the plugin's decisions, and how OpenCode runs requests, tool calls, idle sessions and restarts around them.
- [`PCM/Spec.lean`](PCM/Spec.lean) states the guarantees and lists the assumptions about OpenCode they rest on.
- [`PCM/Proofs.lean`](PCM/Proofs.lean) proves them.

| Guarantee | Statement | Status |
| --- | --- | --- |
| G2 | In single-command mode, at most one shell call runs per session, over every sequence of requests, tool calls, idle events and restarts | Proved for the history-based design (`fromHistory_OneCommand`). The earlier memory-only design fails it after a restart (`memoryOnly_breaks_OneCommand`, a kernel-checked counterexample). |

The proofs depend only on Lean's standard axioms `propext` and `Quot.sound`.

## Assumptions about OpenCode

The model encodes four behaviours of OpenCode 2.6.7 that the proofs rely on. They were observed in live sessions but are not proved.

1. A tool missing from the latest request is refused with an error result.
2. The history is append-only and every request carries all of it, including after a restart or in a fork.
3. A denied call, or an approval the user rejects, returns an error result.
4. A restart happens between model steps, never between the permission checks of one step.

## Build

Install the Lean 4.35.0 release (`elan toolchain install leanprover/lean4:v4.35.0`, or unpack the official release) and run `lake build` in this directory.

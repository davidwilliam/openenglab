# Stage C1 with Lean: design, 2026-12-25 (frozen in `FROZEN-C1.txt`)

- `lean/PyDiff/Core.lean`: syntax and meaning of a Python core. Every primitive operation (attribute access, calls, operators, truth tests, iteration, `with` entry and exit) is an arbitrary function of its arguments and the program state, and may raise or change the state.
- `lean/PyDiff/Guard.lean`: `containment`, the general theorem. If the old and new version of each changed statement agree outside condition C, the two functions give the same value or exception and the same state on every run that does not reach a changed statement inside C. Running past any step bound is preserved too, which covers non-termination.
- `translate.py`: turns the real old and new source into one program with change sites. It raises an error on code it does not cover.
- `gen.py`, `check.py`: write the claim in a fixed form, check the proof with the Lean kernel, and check that planted bugs are rejected.

C is a Python expression evaluated when the changed statement is reached. If evaluating it raises or changes the state, the input counts as inside C.

## Trusted

The translator; the Python core semantics; the Lean kernel; that primitive operations are deterministic functions of their arguments and the program state; that a variable captured by a lambda, comprehension or nested function is not reassigned before use (to be checked by the translator); that code does not inspect its own source, stack frames or tracebacks. Listed assumptions of each patch.

## Open before the freeze

- Record inputs from the repositories' tests: one outside C per patch, and a witness for each planted bug.
- Test each listed assumption against the running repository.
- Four functions are still rejected: one chained comparison and three closures over a variable assigned later.

Comparison with CPython: done, see `CONFORMANCE.md`. Criteria: `CRITERIA-lean.md`.

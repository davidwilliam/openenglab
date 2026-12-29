# Stage C1 criteria for the Lean route

Approved by David on 2026-12-25. The last sentence of criterion 5 and the last sentence of criterion 7 were added at the freeze; both are stricter than the approved text.

Unchanged: the 40 patches, the pass mark of 16, no seeded regression accepted.

A patch counts as proved only if all of these hold:

1. Lean accepts the containment claim for every function the patch changes, with no `sorry` and only the axioms `propext`, `Classical.choice` and `Quot.sound`. The claim is written by `gen.py`, not by the proof author. *(Replaces: Nagini verifies the changed functions.)*
2. The translated programs come from the repository's real old and new files. Both versions of each function pass the comparison with CPython, 1,000 runs each, with no difference. *(Replaces: removing annotations gives the patch.)*
3. The patched function is still running after any number of steps only if the original is, for inputs outside C. This is part of the claim in 1. *(Replaces: termination.)*
4. C is a Python expression over what the function can read at the changed statement. It may not compare the old and new results. At least one input recorded from the repository's existing tests reaches the changed statement with C false.
5. Every assumption about code outside the function is listed, and is checked on every recorded input. One failure removes the patch. An assumption describes operations or unchanged code; it may not mention a changed statement as a whole.
6. Three seeded regressions per patch are rejected. Each must have a recorded input outside C on which the behaviour really changes.
7. Not counted: a patch that changes a signature, a class body or module-level code, unless that part only adds a name that the original repository never uses. A special method such as `__hash__` counts as used.

Trusted, and to be stated with any result: the Lean kernel, the translator, the Python core semantics, determinism of operations given the program state, no inspection of source, frames or tracebacks, and the rule for repeated truth tests.

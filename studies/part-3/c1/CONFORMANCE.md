# Comparison of the Lean semantics with CPython, 2026-12-25

`conform.py` runs one function in CPython and in the Lean semantics. Arguments and globals are spies with reproducible random behaviour, including exceptions. The runs must perform the same operations in the same order, with the same result.

Final runs, CPython 3.13.11, final version of the semantics and translator:

| Programs | Runs | Equal in full | Equal until a constant operation | Step limit | Different |
|---|---:|---:|---:|---:|---:|
| 112 old and new versions of functions in the 40 patches | 22,400 | 19,799 | 2,601 | 0 | 0 |
| 1,500 random functions | 51,000 | 45,233 | 5,737 | 30 | 0 |

"Until a constant operation": the run then works on a plain constant, which spies cannot observe. Everything before that point is equal. 8 further versions (4 functions) are rejected by the translator and were not run.

`plant.py`: 9 errors planted in the semantics or translator, 9 reported. With the repository functions alone, 4 of the 9 were missed; the random functions were added for that reason.

## Errors found and corrected
1. Operands of `and`, `or` and `not` were tested twice in a test position.
2. `del x` on an unset variable did not raise.
3. After correction 2, the implicit deletion at the end of `except ... as e` could raise.

## CPython 3.14.5
4 of 15,000 runs differed under 3.14.5 and not under 3.13.11. In `x = (b or c) or d` inside `try`, an exception raised while testing `b` skips the handler: the exception table has a gap there. 3.10, 3.11 and 3.13 are correct. A related open change upstream: python/cpython pull request 159460.

## What the comparison does not cover
Closures, comprehensions, displays, f-strings, imports and starred calls are single logged operations on both sides, so their insides are not tested. Exception context, tracebacks and generators are outside the semantics. An immediately repeated truth test of one value is taken to give the same answer without effect, because CPython's number of such tests depends on its optimizer.

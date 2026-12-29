# Recorded inputs (criteria 4, 5 and 6)

`record.py` runs the existing tests of each repository, at the commit of the task's image, on these variants: the original with the condition and the assumption checks evaluated at the change site (twice, to find unstable tests), the patched version, and each planted bug. `judge.py` applies the criteria.

- Criterion 4: at least one recorded input reaches the change site with C false.
- Criterion 5: each listed assumption has an executable check in `config.py`, evaluated on every recorded input outside C. "Changes nothing" is checked only through repeated evaluation and rebinding of attributes of the objects involved, or not at all where the operation is a type, length or equality test on built-in values.
- Criterion 6: for each planted bug there is an existing test in which every recorded input is outside C, the two runs of the original agree, the patched version behaves as the original, and the planted bug changes the test's outcome or the outcome of a call of a changed function.
- In all tests wholly outside C, the patched version must behave as the original. One difference removes the patch, since the theorem would then not describe the real code.

Rule set before the run: a planted bug that no recorded test sees is replaced by another one and the replacement is listed in `../AMENDMENTS.md`. Conditions, assumptions and their checks are not changed in response to the records without listing the change there as well.

Trial: pydata__xarray-4075, used to correct the recorder (random seeds) and one planted bug that had no effect.

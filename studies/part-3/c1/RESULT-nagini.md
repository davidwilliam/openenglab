# Stage C1 with Nagini: failed, 2026-12-25

The pass mark is 16 of 40. Nagini 1.3.1 can reach at most 15, before any proof is attempted: in 25 patches the changed code uses a construct Nagini rejects whatever annotations are added, or the patch changes only module-level or class-level code. `scan.py` lists the constructs; `try/exclude.py` tests each on a minimal program (`try/exclude.txt`). The 15 include two patches that only add a method.

`with` statements were not counted against Nagini. One full attempt (django__django-15278) was started and not completed.

As the plan states, the next route is Lean with a translator for a subset of Python, on the same 40 patches.

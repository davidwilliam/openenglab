# Late addition of Qwen4-35B-A3B to stage B

Written 2026-12-26, before the model was downloaded and before any Qwen4 session. At that time the ten-task screen of the four planned models was complete (Qwen3.8-27B 10, Qwen3.6-35B 8, Qwen3.6-27B 8, Qwen3-Coder-30B 5) and the other 30 tasks were running for the best two. Reason for the addition: Qwen4-35B-A3B was released in December 2026 and was missed when the pilot was planned.

## Model

Ollama build `qwen4:35b-a3b-nvfp4` (MLX, the same runner and precision as the other Qwen entries), context 65,536, output limit 16,384, temperature 1.0, top-p 0.95, presence penalty 0 (model card, thinking mode), default reasoning effort, seed 20261225. Its digest is recorded after the download and before the first scored session.

## Order

1. Nothing starts and Ollama is not changed until the stage B run in `b/` has ended and is scored.
2. Ollama is updated from 0.40.14 to 0.40.26, because the build requires 0.40.21 or later.
3. Fit: `b/fit.py` at 65,536 tokens. The model is left out if it does not load fully on the GPU at that context or fails on the long prompt. The context is not reduced for it.
4. Smoke: pytest-7432 and django-11179, not scored. Only faults of the harness or of the model entry may be corrected after them, and each correction is recorded in `../AMENDMENTS.md`.
5. Freeze: `FROZEN-B.txt` in this folder.
6. Control for the Ollama update: Qwen3.8-27B repeats the first four screening tasks (django-12741, astropy-14508, django-13809, sympy-24066), all of which it resolved under 0.40.14. If it resolves fewer than three, Qwen3.8-27B is run on all 40 tasks under the new version, and those results replace the earlier ones in the comparison. The control sessions are otherwise not part of any score. Their times are reported.
7. Qwen4 runs all 40 tasks, whatever its result on the first ten.

`stage_b.py`, `rtool.py`, `scrub.sh` and `bridge/` are byte-for-byte copies of the frozen files in `b/`. The session, scoring and lost-run rules of `b/PROTOCOL.md` apply unchanged.

## Selection

The plan's rule over all 40 tasks: most resolved tasks, then lower median session time. The pass mark stays 28 of 40. A model with the same total as another is not described as better on the basis of the tie rule.

## Limits to report

- The model was added after the screen results were known.
- It runs under a newer Ollama version than the other models, so its times are not strictly comparable.
- Verified tasks are public, and a December 2026 model may have seen more of them than the older ones. The result selects a model and supports no public claim.

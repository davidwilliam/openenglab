# Late addition of Muse Glimmer 1.5 to stage B

Written 2026-12-27, before the model was downloaded and before any session with it. At that time stage B had ended for the planned models (Qwen3.8-27B 31 of 40, Qwen3.6-35B 26 of 40) and Qwen4-35B-A3B was in the middle of its 40 tasks. Approved by David. Reason for the addition: the model was released in December 2026 and was missed when the pilot was planned.

## Model

Ollama build `muse-glimmer-1.5:30b-nvfp4` (the precision of the Qwen entries), context 65,536, output limit 16,384, temperature 1.0 and top-p 0.95 (model card), presence penalty 0, the reasoning effort and top-k that the published build sets, seed 20261225. The digest and those two values are recorded after the download and before the first scored session.

## Order

1. Nothing starts until the Qwen4 run in `b2/` has ended and is scored. The model runs before Inkling 2 Mini (`b3/`).
2. Ollama stays at 0.40.26, the version of the Qwen4 run.
3. Fit: `b/fit.py` at 65,536 tokens. The model is left out if it does not load fully on the GPU at that context or fails on the long prompt. The context is not reduced for it.
4. Smoke: pytest-7432 and django-11179, not scored. Only faults of the harness or of the model entry may be corrected after them, and each correction is recorded in `../AMENDMENTS.md`.
5. Freeze: `FROZEN-B.txt` in this folder.
6. The ten screening tasks. With 7 or fewer resolved the model stops there.
7. With 8 or more it runs the other 30 tasks, without a further decision.

`stage_b.py`, `rtool.py`, `scrub.sh`, `score.py` and `bridge/` are byte-for-byte copies of the frozen files in `b/`. The session, scoring and lost-run rules of `b/PROTOCOL.md` apply unchanged.

## Selection

If the model completes 40 tasks, the plan's rule applies to all models that did: most resolved tasks, then lower median session time. The pass mark stays 28 of 40. A model with the same total as another is not described as better on the basis of the tie rule.

## Limits to report

- The model was added after the results of other models were known.
- It runs under a newer Ollama version than Qwen3.6 and the 40-task run of Qwen3.8, so times are not strictly comparable.
- Verified tasks are public, and a December 2026 model may have seen more of them than the older ones. The result selects a model and supports no public claim.

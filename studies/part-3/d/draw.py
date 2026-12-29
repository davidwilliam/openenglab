"""Draws the stage D tasks: SWE-bench Verified, rated 1 hour or more, outside the 40 of stage B and the smoke tasks, at most 3 per repository, in the order of a seeded shuffle. The first 10 that pass the environment check are used; the rest are spares."""
import json, pathlib, random
from datasets import load_dataset
root = pathlib.Path(__file__).resolve().parent.parent; D = {r['instance_id']: r for r in load_dataset('SWE-bench/SWE-bench_Verified', split='test')}
used = set(json.loads((root / 'sample.json').read_text())['verified']) | {'pytest-dev__pytest-7432', 'django__django-11179'}
pool = sorted(t for t, r in D.items() if r['difficulty'] in ('1-4 hours', '>4 hours') and t not in used); random.Random(20261228).shuffle(pool)
out, n = [], {}
for t in pool:
    k = D[t]['repo']
    if n.get(k, 0) < 3: n[k] = n.get(k, 0) + 1; out.append(t)
print(len(pool), 'in the pool'); (root / 'd/tasks.json').write_text(json.dumps({'seed': 20261228, 'order': out}, indent=1))
for t in out: print(t, '|', D[t]['difficulty'], '|', D[t]['problem_statement'].strip().splitlines()[0][:90])

"""Draw the pilot samples with a recorded seed. Usage: sample.py V2_REPO_DIR"""
import json, random, sys, pathlib, collections
from datasets import load_dataset
SEED = 20261225
V2 = pathlib.Path(sys.argv[1])
ds = load_dataset('SWE-bench/SWE-bench_Verified', split='test')
by = collections.defaultdict(list)
for r in ds: by[r['repo']].append(r['instance_id'])
# Proportional allocation of 40 tasks by largest remainder.
q = {k: 40 * len(v) / len(ds) for k, v in by.items()}
n = {k: int(x) for k, x in q.items()}
for k in sorted(q, key=lambda k: (n[k] - q[k], k))[:40 - sum(n.values())]: n[k] += 1
rng = random.Random(SEED)
pick = [i for k in sorted(by) for i in rng.sample(sorted(by[k]), n[k])]
rng.shuffle(pick)
v2 = collections.defaultdict(list)
for p in (V2 / 'v2/tasks').iterdir(): v2[p.name.split('__')[0].removeprefix('instance_')].append(p.name)
pro = [rng.choice(sorted(v2[k])) for k in sorted(v2)]
out = {'seed': SEED, 'verified_total': len(ds), 'verified_fingerprint': ds._fingerprint, 'allocation': n,
       'verified': pick, 'verified_screen': pick[:10], 'pro_v2': pro}
pathlib.Path('sample.json').write_text(json.dumps(out, indent=1) + '\n')
print(json.dumps(n), len(pick), len(pro)); print(*pick[:10], *pro, sep='\n')

"""Stage A's check for the stage D candidates: the reference fix must be scored resolved and an empty patch not resolved. No model is involved."""
import concurrent.futures as cf, json, pathlib, sys, time
root = pathlib.Path(__file__).resolve().parent.parent; sys.path.insert(0, str(root / 'runpod')); sys.argv = ['x', '/nonexistent']
import stage_a as A
from datasets import load_dataset
T = json.loads((root / 'd/tasks.json').read_text())['order'][:13]; A.out = root / 'd/env'; A.out.mkdir(exist_ok=True)
A.data = {r['instance_id']: r for r in load_dataset('SWE-bench/SWE-bench_Verified', split='test') if r['instance_id'] in T}
A.probes = lambda p: {}
def one(j):
    for k in range(3):
        try: return A.run('verified', *j)
        except Exception as e: err = str(e)[:300]; print('ERR', j, err, flush=True)
    return {'resolved': None, 'verify_s': 0, 'cost': 0}
with cf.ThreadPoolExecutor(4) as ex:
    jobs = [(t, a) for t in T for a in ('reference', 'empty')]; R = dict(zip(jobs, ex.map(one, jobs)))
good = []
for t in T:
    a, b = R[t, 'reference'], R[t, 'empty']; ok = a['resolved'] is True and b['resolved'] is False; good += [t] if ok else []
    print('ok ' if ok else 'BAD', t, a['resolved'], b['resolved'], a['verify_s'], 's')
print('cost %.2f' % sum(r['cost'] for r in R.values())); (root / 'd/final-tasks.json').write_text(json.dumps(good[:10], indent=1)); print(len(good), good[:10])

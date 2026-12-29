"""Apply criteria 4, 5 and 6 to the records."""
import json, pathlib, sys
I = pathlib.Path(__file__).parent; sys.path.insert(0, str(I)); from build import PROOFS; from config import TESTS
def load(t, v): p = I / 'runs' / t / f'{v}.json'; return json.loads(p.read_text()) if p.exists() else None
total = 0
for t in TESTS:
    ps = [n for n, m in PROOFS.items() if m['task'] == t]; old, old2, new = (load(t, v) for v in ('old', 'old2', 'new'))
    if not (old and old2 and new): print(f'{t}: no records'); continue
    sites = lambda r, n=None: [s for c in r['calls'] for s in (c['sites'] if 'sites' in c else [c]) if n in (None, s['fn'])]
    trace = lambda r: (r['outcome'], [(c['fn'], c.get('out')) for c in r['calls'] if 'sites' in c])
    stable = {k for k in old if k in old2 and trace(old[k]) == trace(old2[k]) and not old[k].get('capped') and old[k]['outcome']}
    outside = {k for k in stable if sites(old[k]) and not any(s['inside'] for s in sites(old[k]))}
    broken = [k for k in outside if k not in new or trace(new[k]) != trace(old[k])]; good = True; rows = []
    for n in ps:
        ss = [s for r in old.values() for s in sites(r, n)]; out = [s for s in ss if not s['inside']]
        bad = [a for s in out for a in s['assume'] if a is not True]; wit = []
        for k in range(len(PROOFS[n]['mutants'])):
            m = load(t, f'{n}.{k}'); w = [x for x in sorted(outside - set(broken)) if any(sites(old[x], n)) and (m is None or x not in m or trace(m[x]) != trace(old[x]))] if m else []
            wit.append((len(w), w[0].split('::')[-1][-60:] if w else 'NONE'))
        ok = bool(out) and not bad and len(wit) >= 3 and all(c for c, _ in wit); good &= ok
        rows.append(f"   {n:19} {'ok ' if ok else 'NOT'} inputs {len(ss)}, outside C {len(out)}, raised {sum('raised' in s for s in ss)}, failed assumptions {len(bad)} {bad[:1] if bad else ''}, planted bugs seen by {[c for c, _ in wit]} tests")
    good &= not broken; total += good
    print(f"{'COUNTS' if good else 'no    '} {t}: tests {len(old)}, unstable {len(old) - len(stable)}, wholly outside C {len(outside)}, of these changed by the patch {len(broken)} {broken[:2] if broken else ''}"); print('\n'.join(rows))
print(total, 'patches count')

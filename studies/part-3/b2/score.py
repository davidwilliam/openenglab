"""score.py screen|final. Prints the table; `screen` writes best-two.json by the rule in PROTOCOL.md. Refuses while a result is missing."""
import json, pathlib, statistics as st, sys
here = pathlib.Path(__file__).resolve().parent; s = json.loads((here.parent / 'sample.json').read_text()); M = list(json.loads((here / 'models.json').read_text())['models'])
final = sys.argv[1] == 'final'
if final: M = json.loads((here / 'best-two.json').read_text())
tasks = s['verified'] if final else s['verified_screen']; R = {}
for m in M:
    for t in tasks:
        f = here / 'runs' / t / m / 'result.json'
        if not f.exists(): raise SystemExit(f'missing: {t} {m}')
        R[t, m] = json.loads(f.read_text())
row = {m: (sum(R[t, m]['resolved'] for t in tasks), st.median(R[t, m]['agent_s'] for t in tasks)) for m in M}
for t in tasks: print(f'{t:36}', *(f"{m}:{'yes' if R[t, m]['resolved'] else 'no '} {R[t, m]['agent_s']:6.0f}s{'T' if R[t, m]['timed_out'] else ' '}" for m in M))
order = sorted(M, key=lambda m: (-row[m][0], row[m][1]))
for m in order: print(f'{m:18} resolved {row[m][0]} of {len(tasks)}, median {row[m][1]:.0f} s, timeouts {sum(R[t, m]["timed_out"] for t in tasks)}, empty {sum(not R[t, m]["patch_bytes"] for t in tasks)}')
print('pods $%.2f' % sum(r['cost'] + r.get('verify_cost', 0) for r in R.values()))
if final: print('selected', order[0], 'PASS' if row[order[0]][0] >= 28 else 'FAIL', '(28 of 40 needed)')
else: (here / 'best-two.json').write_text(json.dumps(order[:2])); print('go on:', order[:2])

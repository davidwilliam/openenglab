"""score.py: the comparison of PLAN.md. Refuses while a result is missing."""
import json, pathlib, sys
here = pathlib.Path(__file__).resolve().parent; sys.path.insert(0, str(here)); import audit
tasks = json.loads((here / 'final-tasks.json').read_text()); A = ('plain', 'record'); R = {}; W = {}
for t in tasks:
    for a in A:
        f = here / 'runs' / t / a / 'result.json'
        if not f.exists(): raise SystemExit(f'missing: {t} {a}')
        R[t, a] = json.loads(f.read_text()); W[t, a] = sum(w['kind'] == 'compaction' for w in audit.rd(f.parent / 'wire.jsonl'))
for t in tasks: print(f'{t:36}', *(f"{a}:{'yes' if R[t, a]['resolved'] else 'no '} {R[t, a]['agent_s']:6.0f}s{'T' if R[t, a]['timed_out'] else ' '} summaries {W[t, a]}  " for a in A))
n = {a: sum(R[t, a]['resolved'] for t in tasks) for a in A}; s = {a: sum(R[t, a]['agent_s'] for t in tasks) for a in A}
for a in A: print(f"{a:7} resolved {n[a]} of {len(tasks)}, total {s[a]:.0f} s, timeouts {sum(R[t, a]['timed_out'] for t in tasks)}, empty {sum(not R[t, a]['patch_bytes'] for t in tasks)}, summaries {sum(W[t, a] for t in tasks)}")
print('no summary in either session:', [t for t in tasks if not W[t, 'plain'] + W[t, 'record']])
print('record never used:', [t for t in tasks if not W[t, 'record']])
print('BENEFIT', 'PASS' if n['record'] > n['plain'] or n['record'] == n['plain'] and s['record'] <= .85 * s['plain'] else 'FAIL', f"time ratio {s['record'] / s['plain']:.3f}")
F = {t: audit.session(here / 'runs' / t / 'record') for t in tasks}
for t, r in F.items(): print(t, r)
print('RELIABILITY', 'PASS' if not any(r['faults'] for r in F.values()) else 'FAIL')
print('pods $%.2f' % sum(r['cost'] + r.get('verify_cost', 0) for r in R.values()))

"""build.py RAW_DIR: writes the CSV files of this folder from the raw records of the sessions (event streams, request and call logs), which are not in the repository."""
import csv, json, pathlib, re, statistics as st, sys
from collections import Counter
raw = pathlib.Path(sys.argv[1]).resolve(); out = pathlib.Path(__file__).resolve().parent
rd = lambda p: [json.loads(l) for l in p.read_text(errors='replace').splitlines() if l.strip()] if p.exists() else []
TOOLS = ('read', 'grep', 'glob', 'shell', 'edit', 'write')
def row(stage, d):
    r = json.loads((d / 'result.json').read_text()); W = rd(d / 'wire.jsonl'); T = rd(d / 'tools.jsonl'); E = rd(d / 'events.jsonl')
    rep = json.loads((d / 'report.json').read_text()) if (d / 'report.json').exists() else {}; ts = rep.get('tests_status', {}); t = Counter()
    for e in E:
        if e['type'] == 'step_finish':
            k = e['part']['tokens']; t['input'] += k['input']; t['output'] += k['output']; t['reasoning'] += k['reasoning']; t['cached'] += k['cache']['read']; t['steps'] += 1
    n = Counter(x['tool'] for x in T); g = lambda k, s: len(ts.get(k, {}).get(s, []))
    return {'stage': stage, 'task': r['task'], 'repository': r['task'].rsplit('-', 1)[0].split('__')[1], 'model': r['model'], 'resolved': int(r['resolved']), 'seconds': r['agent_s'], 'reached_limit': int(r['timed_out']),
        'prompts': len(r['exits']), 'summaries': sum(w.get('kind') == 'compaction' for w in W), 'requests': r['requests'], 'tool_calls': r['tool_calls'], **{f'{k}_calls': n[k] for k in TOOLS},
        'failed_calls': sum('error' in x['result'] for x in T), 'tool_seconds': round(sum(x['s'] for x in T), 1), 'steps': t['steps'], 'new_input_tokens': t['input'], 'cached_input_tokens': t['cached'], 'output_tokens': t['output'], 'reasoning_tokens': t['reasoning'],
        'patch_bytes': r['patch_bytes'], 'target_tests_passed': g('FAIL_TO_PASS', 'success'), 'target_tests_failed': g('FAIL_TO_PASS', 'failure'), 'other_tests_passed': g('PASS_TO_PASS', 'success'), 'other_tests_failed': g('PASS_TO_PASS', 'failure'),
        'memory_gb': round(r['memory']['size'] / 1e9, 1), 'started': r['started'], 'pod_cost_usd': round(r['cost'] + r.get('verify_cost', 0), 5)}
def write(name, rows):
    with (out / name).open('w', newline='') as f: w = csv.DictWriter(f, rows[0], lineterminator='\n'); w.writeheader(); w.writerows(rows)
    print(name, len(rows))
order = [x['instance_id'] if isinstance(x, dict) else x for x in (lambda s: s if isinstance(s, list) else s.get('tasks') or s.get('verified'))(json.loads((raw / 'sample.json').read_text()))]
S = [row('selection', d.parent) for k in ('b', 'b2', 'b4') for d in sorted((raw / k / 'runs').glob('*/*/result.json'))]
S.sort(key=lambda r: (r['model'], order.index(r['task']))); final = json.loads((raw / 'd/final-tasks.json').read_text())
D = [row('record', raw / 'd/runs' / t / a) for t in final for a in ('plain', 'record')]; write('sessions.csv', S + D)
M = []
for m in sorted({r['model'] for r in S}):
    R = [r for r in S if r['model'] == m]; s = sorted(r['seconds'] for r in R); q = st.quantiles(s, n=4, method='inclusive'); v = lambda k: sum(r[k] for r in R)
    by = lambda lim: sum(r['resolved'] and r['seconds'] <= lim for r in R)
    M.append({'model': m, 'tasks': len(R), 'resolved': v('resolved'), 'resolved_first_10': sum(r['resolved'] for r in R if r['task'] in order[:10]), 'median_seconds': round(st.median(s)), 'quartile_1_seconds': round(q[0]), 'quartile_3_seconds': round(q[2]), 'total_hours': round(sum(s) / 3600, 2),
        'resolved_5_min': by(300), 'resolved_10_min': by(600), 'resolved_20_min': by(1200), 'resolved_50_min': v('resolved'), 'reached_limit': v('reached_limit'), 'empty_patches': sum(not r['patch_bytes'] for r in R),
        'sessions_with_summary': sum(r['summaries'] > 0 for r in R), 'resolved_with_summary': sum(r['resolved'] for r in R if r['summaries']), 'resolved_without_summary': sum(r['resolved'] for r in R if not r['summaries']), 'summaries': v('summaries'),
        'requests': v('requests'), 'tool_calls': v('tool_calls'), 'new_input_tokens': v('new_input_tokens'), 'cached_input_tokens': v('cached_input_tokens'), 'output_tokens': v('output_tokens'), 'reasoning_tokens': v('reasoning_tokens'), 'max_memory_gb': max(r['memory_gb'] for r in R), 'pod_cost_usd': round(v('pod_cost_usd'), 2)})
write('models.csv', M)
P = []
for t in final:
    a, b = (next(r for r in D if r['task'] == t and r['model'] == k) for k in ('plain', 'record')); x = {'task': t}
    for k in ('resolved', 'seconds', 'reached_limit', 'summaries', 'requests', 'tool_calls', 'read_calls', 'output_tokens', 'target_tests_passed', 'target_tests_failed'): x[f'{k}_without'], x[f'{k}_with'] = a[k], b[k]
    P.append(x)
write('record-pairs.csv', P)
sys.path[:0] = [str(raw / 'd')]; import audit, secondary
A = []
for t in final:
    r = audit.session(raw / 'd/runs' / t / 'record'); A.append({'task': t, 'successful_calls': r['calls'], 'recorded_calls': r['entries'], 'summaries': r['summaries'], 'requests_with_record': r['requests with record'], 'faults': len(r['faults'])})
write('record-audit.csv', A)
write('record-repeats.csv', [{'task': t, 'version': 'with' if a == 'record' else 'without', **{n: c[k] for n, k in (('calls_after_first_summary', 'calls_after'), ('reads', 'reads'), ('repeated_reads', 'rep_reads'), ('commands', 'cmds'), ('repeated_commands', 'rep_cmds'))}} for t in final for a in ('plain', 'record') for c in [secondary.one(raw / 'd/runs' / t / a, False)]])
L = []
for l in (raw / 'c1/RESULT.md').read_text().splitlines():
    m = re.match(r'\| ([\w-]+-\d+) \| `(.+?)` \| `(.+)` \| (\d) \| (\d+) of (\d+) \| (yes|no) \|', l)
    if m: L.append(dict(zip(('patch', 'function', 'condition', 'assumptions', 'recorded_inputs_outside', 'recorded_inputs', 'counts'), m.groups())))
write('proofs.csv', L)

"""test_audit.py SESSION_DIR. Plants one error at a time in a copy of a `record` session and checks that audit.py reports it."""
import copy, json, pathlib, re, shutil, sys, tempfile
import audit
src = pathlib.Path(sys.argv[1]); tmp = pathlib.Path(tempfile.mkdtemp())
T = audit.rd(src / 'tools.jsonl'); W = audit.rd(src / 'wire.jsonl'); lf = next((src / 'ledger').glob('*.json')); L = json.loads(lf.read_text())
def run(t, w, l):
    d = tmp / 's'; shutil.rmtree(d, ignore_errors=True); (d / 'ledger').mkdir(parents=True)
    for n, x in (('tools', t), ('wire', w)): (d / f'{n}.jsonl').write_text('\n'.join(map(json.dumps, x)) + '\n')
    (d / 'ledger/s.json').write_text(json.dumps(l)); return audit.session(d)['faults']
first = next(i for i, w in enumerate(W) if w['kind'] == 'compaction'); after = next(i for i in range(first, len(W)) if W[i]['kind'] == 'primary' and W[i]['record'])
kind = lambda *k: next((i for i, e in enumerate(L['entries']) if e['tool'] in k), None)
def edit(f):
    t, w, l = copy.deepcopy((T, W, L)); return (t, w, l) if f(t, w, l) is not False else None
def cut(l, i): del l['entries'][i]
def put(x, k, v): x[k] = v
def on(i, f): return lambda t, w, l: False if i is None else f(l['entries'][i])
C = {'entry removed': lambda t, w, l: cut(l, 0), 'entry invented': lambda t, w, l: l['entries'].append({**l['entries'][0], 'key': 'x/y'}),
     'read lines changed': on(kind('read'), lambda e: put(e, 'to', e['to'] + 1)), 'path changed': on(kind('read', 'edit', 'write'), lambda e: put(e, 'path', e['path'] + 'x')),
     'command changed': on(kind('shell'), lambda e: put(e, 'command', e['command'] + 'x')), 'exit code changed': on(kind('shell'), lambda e: put(e, 'exit', 'exit 99')),
     'output line changed': on(next((i for i, e in enumerate(L['entries']) if e.get('last')), None), lambda e: put(e, 'last', e['last'] + 'x')),
     'change text changed': on(kind('edit', 'write'), lambda e: put(e, 'text', e['text'] + 'x')),
     'record missing after a summary': lambda t, w, l: put(w[after], 'record', ''), 'record before a summary': lambda t, w, l: put(w[0], 'record', 'x')}
def drop(t, w, l):
    for i in range(len(w) - 1, first, -1):
        ps = {e['path'] for e in l['entries'] if e['tool'] in ('edit', 'write')}
        for p in ps:
            if w[i]['record'] and f'- {p}: ' in w[i]['record']: w[i]['record'] = w[i]['record'].replace(f'- {p}: ', '- /other: '); return
    return False
C['changed file renamed in the record'] = drop
def ghost(t, w, l): w[after]['record'] = w[after]['record'].replace('</session-record>', '- /testbed/ghost.py: 1 change\n</session-record>')
def lines(t, w, l):
    r = re.sub(r'lines (\d+)-(\d+)', lambda m: f'lines {m[1]}-{int(m[2]) + 7}', w[after]['record'], count=1)
    if r == w[after]['record']: return False
    w[after]['record'] = r
C['invented line in the record'] = ghost; C['wrong line range in the record'] = lines
bad = 0; print('unchanged:', run(T, W, L) or 'no fault'); bad += bool(run(T, W, L))
for n, f in C.items():
    x = edit(f)
    if x is None: print(f'{n}: not possible in this session'); continue
    r = run(*x); bad += not r; print(f"{n}: {'found' if r else 'MISSED'}")
shutil.rmtree(tmp); sys.exit(bool(bad))

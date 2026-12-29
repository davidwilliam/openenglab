"""Instrumented source files for every variant of a task: old (condition and assumption checks), new, and each planted bug."""
import ast, json, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent.parent))
from extract_lib import funcs
from translate import find, here
from config import SITES
PROOFS = {f.stem: json.loads(f.read_text()) for f in sorted((here / 'proofs').glob('*.json'))}
def lines_of(src, m): fn = find(funcs(src)[1][m['function'].split(':')[1]], m.get('inner', ())); return fn
def edit(src, m, a, b):
    fn = lines_of(src, m); L = src.splitlines(True); i, j = fn.lineno - 1, fn.end_lineno; body = ''.join(L[i:j])
    assert body.count(a) == 1, (body.count(a), a); return ''.join(L[:i]) + body.replace(a, b) + ''.join(L[j:])
def probe(src, name, m):
    s = SITES[name]; fn = lines_of(src, m); L = src.splitlines(True); key = s.get('at') or s['after']
    hit = [i for i in range(fn.lineno - 1, fn.end_lineno) if L[i].strip().startswith(key)]
    assert len(hit) == 1, (name, len(hit), key); i = hit[0]; ind = L[i][:len(L[i]) - len(L[i].lstrip())]
    assert bool(m.get('assumptions')) == bool(s['assume']), name  # every proof with assumptions has executable checks
    guard = f"if {s['guard']}: " if 'guard' in s else ''
    line = f"{ind}{guard}__import__('p3rec').site({name!r}, lambda: ({m['condition']}), [{', '.join(f'lambda: ({a})' for a in s['assume'])}])\n"
    L.insert(i + ('after' in s), line); out = ''.join(L); ast.parse(out); return out
def wrap(src, name, m):
    fn = lines_of(src, m); L = src.splitlines(True); i = fn.lineno - 1; ind = L[i][:len(L[i]) - len(L[i].lstrip())]
    first = min([d.lineno for d in fn.decorator_list] + [fn.lineno]) - 1
    L.insert(i, f'{ind}@_p3fn({name!r})\n'); L.insert(first, f'{ind}from p3rec import fn as _p3fn\n'); out = ''.join(L); ast.parse(out); return out
def variants(task):
    ps = {n: m for n, m in PROOFS.items() if m['task'] == task}; files = sorted({m['function'].split(':')[0] for m in ps.values()}); out = {}
    # Every file the patch changes is taken from src, so new differs from old by the whole patch.
    d = here / 'src' / task; allf = sorted({str(f.relative_to(d / v)) for v in ('old', 'new') for f in (d / v).rglob('*.py')})
    def make(base, ed=None, sites=False):
        r = {}
        for f in allf:
            s = (d / base / f).read_text()
            for n, m in ps.items():
                if m['function'].split(':')[0] != f: continue
                if ed and ed[0] == n: s = edit(s, m, *ed[1])
                if sites: s = probe(s, n, m)
                s = wrap(s, n, m)
            ast.parse(s); r[f] = s
        return r
    out['old'] = make('old', sites=True); out['old2'] = out['old']; out['new'] = make('new')
    for n, m in ps.items():
        for k, e in enumerate(m['mutants']): out[f'{n}.{k}'] = make('new', (n, e))
    return out
if __name__ == '__main__':
    for t in sorted({m['task'] for m in PROOFS.values()}):
        try: v = variants(t); print('ok ', t, len(v))
        except Exception as e: print('BAD', t, type(e).__name__, e)

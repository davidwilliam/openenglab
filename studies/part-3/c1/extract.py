"""Fetch every file the 40 reference patches touch, apply the patch, and cut out the changed functions."""
import ast, collections, json, pathlib, subprocess, tempfile, urllib.request
from datasets import load_dataset
here = pathlib.Path(__file__).parent; s = json.loads((here.parent / 'sample.json').read_text())
rows = {x['instance_id']: x for x in load_dataset('SWE-bench/SWE-bench_Verified', split='test')}
def funcs(src):
    out = {}
    def walk(n, q):
        for c in ast.iter_child_nodes(n):
            if isinstance(c, (ast.FunctionDef, ast.AsyncFunctionDef)): out['.'.join(q + [c.name])] = c
            if isinstance(c, ast.ClassDef): walk(c, q + [c.name])
    t = ast.parse(src); walk(t, []); return t, out
def strip(n):
    n = ast.parse(ast.unparse(n))
    for x in ast.walk(n):
        if isinstance(x, (ast.FunctionDef, ast.ClassDef, ast.Module)) and x.body and isinstance(x.body[0], ast.Expr) and isinstance(x.body[0].value, ast.Constant) and isinstance(x.body[0].value.value, str): x.body = x.body[1:] or [ast.Pass()]
    return ast.dump(n)
summary = []
for i in s['verified']:
    r = rows[i]; d = here / 'src' / i; files = [l[6:] for l in r['patch'].splitlines() if l.startswith('--- a/')]; new = [l[6:] for l in r['patch'].splitlines() if l.startswith('+++ b/')]
    with tempfile.TemporaryDirectory() as t:
        for f in files:
            for base in (d / 'old', pathlib.Path(t)):
                p = base / f; p.parent.mkdir(parents=True, exist_ok=True)
                if base != pathlib.Path(t) and p.exists(): continue
                src = d / 'old' / f
                p.write_bytes(src.read_bytes() if base == pathlib.Path(t) else urllib.request.urlopen(f"https://raw.githubusercontent.com/{r['repo']}/{r['base_commit']}/{f}").read())
        (pathlib.Path(t) / 'p.diff').write_text(r['patch']); subprocess.run(['git', 'apply', '--unsafe-paths', 'p.diff'], cwd=t, check=True, env={'GIT_DIR': '/dev/null', 'PATH': '/usr/bin:/bin'})
        for f in new: (d / 'new' / f).parent.mkdir(parents=True, exist_ok=True); (d / 'new' / f).write_bytes((pathlib.Path(t) / f).read_bytes())
    e = {'id': i, 'changed': [], 'added': [], 'removed': [], 'outside_functions': [], 'nonpython': [f for f in new if not f.endswith('.py')]}
    for f in new:
        if not f.endswith('.py'): continue
        o = d / 'old' / f; to, a = funcs(o.read_text() if o.exists() else ''); tn, b = funcs((d / 'new' / f).read_text())
        for k in b:
            if k not in a: e['added'].append(f'{f}:{k}')
            elif strip(a[k]) != strip(b[k]): e['changed'].append(f'{f}:{k}')
        e['removed'] += [f'{f}:{k}' for k in a if k not in b]
        def rest(t):
            t = ast.parse(ast.unparse(t))
            for x in ast.walk(t):
                if isinstance(x, (ast.ClassDef, ast.Module)): x.body = [c for c in x.body if not isinstance(c, (ast.FunctionDef, ast.AsyncFunctionDef))] or [ast.Pass()]
            return strip(t)
        if rest(to) != rest(tn): e['outside_functions'].append(f)
    summary.append(e)
(here / 'functions.json').write_text(json.dumps(summary, indent=1))
for e in summary: print(e['id'], '| changed', len(e['changed']), 'added', len(e['added']), 'removed', len(e['removed']), 'module-level', len(e['outside_functions']))

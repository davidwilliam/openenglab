"""Criterion 2 for proofs about a nested function: compare that function itself with CPython."""
import json, pathlib
src = pathlib.Path(__file__).with_name('conform.py').read_text()
a = "            fn = ast.parse(ast.unparse(fs[name])).body[0]\n"; assert src.count(a) == 1
src = src.replace(a, "            if label.rsplit(':', 1)[0] not in INNER: continue\n            fn = ast.parse(ast.unparse(find(fs[name], INNER[label.rsplit(':', 1)[0]]))).body[0]\n")
here_ = pathlib.Path(__file__).parent; INNER = {}
for f in (here_ / 'proofs').glob('*.json'):
    m = json.loads(f.read_text())
    if m.get('inner'): INNER[m['task'] + ':' + m['function'].split(':')[1]] = m['inner']
exec(compile(src, str(here_ / 'conform.py'), 'exec'), {'__file__': str(here_ / 'conform.py'), '__name__': '__main__', 'INNER': INNER})

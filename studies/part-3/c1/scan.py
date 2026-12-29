"""Per patch: constructs in the changed functions that Nagini rejects whatever annotations are added."""
import ast, json, pathlib, collections
from extract_lib import funcs
here = pathlib.Path(__file__).parent; tot = collections.Counter(); free = []
def bad(fn):
    b = set()
    for n in ast.walk(fn):
        if isinstance(n, ast.GeneratorExp): b.add('generator')
        if isinstance(n, ast.Lambda): b.add('lambda')
        if isinstance(n, ast.NamedExpr): b.add('walrus')
        if isinstance(n, ast.Starred): b.add('star')
        if n is not fn and isinstance(n, (ast.FunctionDef, ast.ClassDef)): b.add('nested def')
        if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in ('getattr', 'hasattr', 'setattr'): b.add(n.func.id)
        if isinstance(n, ast.Call) and any(k.arg is None for k in n.keywords): b.add('** call')
        if isinstance(n, (ast.Import, ast.ImportFrom)): b.add('local import')
    return b
for e in json.loads((here / 'functions.json').read_text()):
    b = set(); loc = 0
    for k in e['changed'] + e['added']:
        f, q = k.split(':'); fn = funcs((here / 'src' / e['id'] / 'new' / f).read_text())[1][q]; b |= bad(fn); loc += fn.end_lineno - fn.lineno + 1
    if e['outside_functions']: b.add('module or class level')
    if not e['changed']: b.add('no function changed')
    tot.update(b); print(f"{e['id']:36} {loc:4} lines  {', '.join(sorted(b)) or '-'}"); free += [] if b else [e['id']]
print(tot.most_common()); print(len(free), 'without any:', *free)

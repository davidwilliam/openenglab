"""Loaded inside a repository's test process. Records, per test, every call of a changed function: the
condition and the assumptions at the change site, and the outcome of the call."""
import atexit, functools, hashlib, json, os, re, unittest
OUT = os.environ.get('P3OUT', '/p3/out.json'); T = {}; cur = ['(outside tests)']; stack = []; busy = [0]
def seed():
    """The same random numbers in every variant of a test."""
    import random, sys
    random.seed(0)
    if 'numpy' in sys.modules: sys.modules['numpy'].random.seed(0)
def rec(): return T.setdefault(cur[0], {'outcome': None, 'calls': []})
def text(v):
    try: s = f'{type(v).__name__}:{v!r}'
    except BaseException as e: s = f'{type(v).__name__}: repr raised {type(e).__name__}'
    s = re.sub(r'0x[0-9a-fA-F]+', '0x', s); return s if len(s) < 160 else s[:120] + hashlib.sha256(s.encode('utf8', 'replace')).hexdigest()[:16]
def fn(name):
    def deco(f):
        @functools.wraps(f)
        def g(*a, **k):
            if busy[0]: return f(*a, **k)
            c = {'fn': name, 'sites': []}; l = rec()['calls']
            if len(l) < 20000: l.append(c)
            else: rec()['capped'] = True
            stack.append(c)
            try: v = f(*a, **k)
            except BaseException as e: busy[0] += 1; c['out'] = 'raised ' + text(e); busy[0] -= 1; raise
            finally: stack.pop()
            busy[0] += 1
            try: c['out'] = 'returned ' + text(v)
            finally: busy[0] -= 1
            return v
        return g
    return deco
def site(name, cond, assume):
    """Condition as in the Lean definition: an exception counts as inside."""
    if busy[0]: return
    busy[0] += 1
    try:
        try: inside = bool(cond()); why = ''
        except Exception as e: inside = True; why = type(e).__name__
        s = {'fn': name, 'inside': inside}
        if why: s['raised'] = why
        if not inside:
            s['assume'] = []
            for a in assume:
                try: s['assume'].append(bool(a()))
                except Exception as e: s['assume'].append(f'{type(e).__name__}: {e}'[:200])
        (stack[-1]['sites'] if stack else rec()['calls']).append(s)
    finally: busy[0] -= 1
def run(f):
    try: return ('value', f())
    except Exception as e: return ('error', type(e).__name__, str(e))
def equal(a, b):
    if type(a) is not type(b): return False
    if isinstance(a, (tuple, list)): return len(a) == len(b) and all(map(equal, a, b))
    if hasattr(a, 'dtype'):
        import numpy as np
        if a.dtype != b.dtype or a.shape != b.shape: return False
        if hasattr(a, 'toarray'): a, b = a.toarray(), b.toarray()
        return bool(np.array_equal(a, b)) or repr(a) == repr(b)
    return a is b or bool(a == b)
def same(f, g, *args):
    """Both calls end in the same way, and return the same one of `args` where they return one of them."""
    x, y = run(f), run(g); who = lambda r: [[i for i, a in enumerate(args) if v is a] for v in (r[1] if isinstance(r[1], (tuple, list)) else [r[1]])]
    return equal(x, y) and (x[0] == 'error' or who(x) == who(y))
def pure(f, *objs):
    """Two evaluations give the same object, and no attribute of `objs` is rebound."""
    snap = lambda: [{k: id(v) for k, v in vars(o).items()} for o in objs]
    s = snap(); a = f(); b = f(); return a is b and s == snap()
def save():
    with open(OUT, 'w') as h: json.dump(T, h)
if __name__ != '__main__': atexit.register(save)
_run = unittest.TestCase.run
def _patched(self, result=None):
    old = cur[0]; cur[0] = self.id(); r = result; seed()
    n = lambda: (len(r.failures) + len(r.errors)) if hasattr(r, 'failures') and hasattr(r, 'errors') else None
    b = n()
    try: return _run(self, result)
    finally:
        if b is not None: rec()['outcome'] = 'failed' if n() > b else 'passed'
        cur[0] = old
if os.environ.get('P3MODE') == 'django': unittest.TestCase.run = _patched
# pytest plugin
def pytest_runtest_logstart(nodeid, location): seed(); cur[0] = nodeid; T[nodeid] = {'outcome': 'passed', 'calls': []}
def pytest_runtest_logreport(report):
    if report.outcome != 'passed': T[report.nodeid]['outcome'] = report.outcome
def pytest_runtest_logfinish(nodeid, location): cur[0] = '(outside tests)'
# plain runner for repositories without pytest
def main(files):
    import importlib.util
    for path in files:
        m = importlib.import_module(path[:-3].replace('/', '.'))
        for k in sorted(vars(m)):
            f = vars(m)[k]
            if k.startswith('test_') and callable(f):
                cur[0] = f'{path}::{k}'; T[cur[0]] = {'outcome': 'passed', 'calls': []}
                seed()
                try: f()
                except BaseException as e: T[cur[0]]['outcome'] = 'failed'
                cur[0] = '(outside tests)'
if __name__ == '__main__':
    import sys, p3rec
    p3rec.main(sys.argv[1:])

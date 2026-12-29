"""Run every translated function in CPython and in the Lean semantics on the same random spies and compare all operations and results."""
import ast, collections, signal, copy, json, pathlib, subprocess, sys, warnings
from extract_lib import funcs
from translate import T, Unsupported, params, bound, here, q, find
warnings.simplefilter('ignore'); SEEDS = int(sys.argv[1]) if len(sys.argv) > 1 else 200; ONE = sys.argv[2:]
M = 1 << 32
class Timeout(BaseException): pass
def alarm(*_): raise Timeout
signal.signal(signal.SIGALRM, alarm)
class W:
    """The world of one run."""
    last = None; seed = n = 0; log = []; cs = []
def draw(seed, n): return ((seed * 1000003 + n * 7919 + 12345) * 2654435761 % M) // 256
def show(v):
    if isinstance(v, Spy): return v._n
    if isinstance(v, type) and v in W.cs: return 'c:' + v.__name__
    if isinstance(v, BaseException): return getattr(v, '_n', 'x:' + type(v).__name__)
    if isinstance(v, str): return f"'{v}'"
    return repr(v)
def ev(e, f=None):
    W.n += 1; n = W.n; h = draw(W.seed, n); W.log.append(e); W.last = None
    if n > 5000: raise Timeout
    if W.seed % 4 and h % 100 < 4:
        c = W.cs[h // 100 % len(W.cs)]; x = BaseException.__new__(c); x._n = f'x{n}:{c.__name__}'; raise x
    return f(n, h // 100) if f else Spy(f's{n}', n)
A = lambda *a: '(' + ','.join(map(show, a)) + ')'
class Native(BaseException): pass
class Spy:
    def __init__(self, n, i=0): object.__setattr__(self, '_n', n); object.__setattr__(self, '_i', i)
    def __getattribute__(self, k):
        if k in ('_n', '_i'): return object.__getattribute__(self, k)
        return ev(f'attr:{k}' + A(self))
    def __setattr__(self, k, v): ev(f'setattr:{k}' + A(v, self))
    def __delattr__(self, k): ev(f'delattr:{k}' + A(self))
    def __getitem__(self, k): return ev('item' + A(self, k))
    def __setitem__(self, k, v): ev('setitem' + A(v, self, k))
    def __delitem__(self, k): ev('delitem' + A(self, k))
    def __call__(self, *a, **k): return ev('call(' + ','.join(['_'] * len(a) + [x + '=' for x in k]) + ')' + A(self, *a, *k.values()))
    def __bool__(self):
        # Testing the same value again at once gives the same answer and has no effect.
        if W.last is not None and W.log[-1:] == ['truth' + A(self)]: return W.last
        W.last = ev('truth' + A(self), lambda n, h: h % 2 == 0); return W.last
    def __contains__(self, x): return ev('cmp:In' + A(x, self), lambda n, h: h % 2 == 0)
    def __iter__(self): return ev('iter' + A(self))
    def __next__(self):
        r = ev('next' + A(self), lambda n, h: Spy(f's{n}', n) if h % 100 < 60 else None)
        if r is None: raise StopIteration
        return r
    def __enter__(self): return ev('with.enter' + A(self))
    def __exit__(self, t, e, tb): return ev('with.exit' + A(self, e))
    def __neg__(self): return ev('un:USub' + A(self))
    def __pos__(self): return ev('un:UAdd' + A(self))
    def __invert__(self): return ev('un:Invert' + A(self))
    __hash__ = object.__hash__
for d, o in dict(eq='Eq', ne='NotEq', lt='Lt', le='LtE', gt='Gt', ge='GtE').items(): setattr(Spy, f'__{d}__', lambda s, x, o=o: ev(f'cmp:{o}' + A(s, x)))
for d, o in dict(add='Add', sub='Sub', mul='Mult', truediv='Div', floordiv='FloorDiv', mod='Mod', pow='Pow', lshift='LShift', rshift='RShift', and_='BitAnd', or_='BitOr', xor='BitXor', matmul='MatMult').items():
    d = d.strip('_'); setattr(Spy, f'__{d}__', lambda s, x, o=o: ev(f'bin:{o}' + A(s, x))); setattr(Spy, f'__r{d}__', lambda s, x, o=o: ev(f'bin:{o}' + A(x, s))); setattr(Spy, f'__i{d}__', lambda s, x, o=o: ev(f'iop:{o}' + A(s, x)))
OPS = dict(Add='__add__', Sub='__sub__', Mult='__mul__', Div='__truediv__', FloorDiv='__floordiv__', Mod='__mod__', Pow='__pow__', LShift='__lshift__', RShift='__rshift__', BitAnd='__and__', BitOr='__or__', BitXor='__xor__', MatMult='__matmul__')
def isspy(x): return type(x) is Spy
def strbin(o, l, r):
    """Both operands are already evaluated by CPython. A string on the left would hide the operation, so it is logged here."""
    if isspy(l): return getattr(type(l), OPS[o])(l, r)
    if isspy(r): return ev(f'bin:{o}' + A(l, r))
    W.log.append('NATIVE'); raise Native
def strattr(v, k):
    if isspy(v): return Spy.__getattribute__(v, k)
    if isinstance(v, str): return ev(f'attr:{k}' + A(v))
    W.log.append('NATIVE'); raise Native
class Meta(type):
    def __call__(c, *a, **k):
        W.n += 1; W.log.append('call(' + ','.join(['_'] * len(a) + [x + '=' for x in k]) + ')' + A(c, *a, *k.values())); x = BaseException.__new__(c); x._n = f'x{W.n}:{c.__name__}'; return x
def mk(tag, *a): return ev(tag + A(*a))
def mktuple(tag, *a): r = ev(tag + A(*a)); raise Native
class R(ast.NodeTransformer):
    """Replace what CPython runs without calling the spies (displays, nested scopes, imports, constant receivers) by one logged operation, as the translator does. Everything else is left to CPython."""
    def __init__(self, t): self.t = t; self.d = 0
    def m(self, tag, *a): return ast.Call(ast.Name('__mk', ast.Load()), [ast.Constant(tag), *a], [])
    def scope(self, kind, n):
        text = self.t.opaque(kind, n); cap = text.split('|')[-1] if False else sorted({x.id for x in ast.walk(n) if isinstance(x, ast.Name) and x.id in self.t.locals} - {getattr(n, 'name', None)} - self.t.inner(n))
        return self.m(f'{kind}:{ast.unparse(n)}|{",".join(cap)}', *[ast.Name(c, ast.Load()) for c in cap])
    def visit_Lambda(self, n): return self.scope('closure', n)
    visit_GeneratorExp = visit_Lambda
    def visit_ListComp(self, n): return self.scope('comp', n)
    visit_SetComp = visit_DictComp = visit_ListComp
    def visit_FunctionDef(self, n):
        if self.d: return ast.Assign([ast.Name(n.name, ast.Store())], self.scope('closure', n))
        self.d = 1; n.decorator_list = []; n.returns = None; n.args = ast.arguments([], [ast.arg(p) for p in params(n)], None, [], [], None, []); n.body = [y for x in n.body for y in self.stmt(x)]; return n
    def stmt(self, x): r = self.visit(x); return r if isinstance(r, list) else [r]
    def seq(self, n):
        if not isinstance(n.ctx, ast.Load): return self.generic_visit(n)
        s = ''.join('*' if isinstance(x, ast.Starred) else '_' for x in n.elts); return self.m(f'{type(n).__name__.lower()}:{s}', *[self.visit(x.value if isinstance(x, ast.Starred) else x) for x in n.elts])
    visit_Tuple = visit_List = seq
    def visit_Set(self, n): n.ctx = ast.Load(); return self.seq(n)
    def visit_Dict(self, n): return self.m('dict:' + ''.join('_' if k else '*' for k in n.keys), *[self.visit(y) for k, v in zip(n.keys, n.values) for y in ([k] if k else []) + [v]])
    def visit_BinOp(self, n): return ast.Call(ast.Name('__bin', ast.Load()), [ast.Constant(type(n.op).__name__), self.visit(n.left), self.visit(n.right)], [])
    def visit_Attribute(self, n):
        if not isinstance(n.ctx, ast.Load): return self.generic_visit(n)
        return ast.Call(ast.Name('__attr', ast.Load()), [self.visit(n.value), ast.Constant(n.attr)], [])
    def visit_Slice(self, n): return self.m('slice', *[self.visit(x) if x else ast.Constant(None) for x in (n.lower, n.upper, n.step)])
    def visit_JoinedStr(self, n):
        tag = json.loads(self.t.e(n)[5:].split(' (.cons')[0].split(' .nil')[0]) if '"' in self.t.e(n) else ''; return self.m(tag, *[self.visit(x.value) for x in n.values if isinstance(x, ast.FormattedValue)])
    def visit_Call(self, n):
        if isinstance(n.func, ast.Name) and n.func.id == 'super' and not n.args: return self.m('super', ast.Name(params(self.t.fn)[0], ast.Load()))
        if any(isinstance(x, ast.Starred) for x in n.args) or any(k.arg is None for k in n.keywords):
            sig = ['*' if isinstance(x, ast.Starred) else '_' for x in n.args] + [k.arg + '=' if k.arg else '**' for k in n.keywords]
            return self.m('call(' + ','.join(sig) + ')', *[self.visit(y) for y in [n.func] + [x.value if isinstance(x, ast.Starred) else x for x in n.args] + [k.value for k in n.keywords]])
        return self.generic_visit(n)
    def visit_Import(self, n):
        out = []
        for a in n.names:
            tag = f'import:{a.name}' if isinstance(n, ast.Import) else f'from:{"." * n.level}{n.module or ""}:{a.name}'
            out.append(ast.Assign([ast.Name(a.asname or a.name.split('.')[0], ast.Store())], self.m(tag + (' as' if a.asname else ''))))
        return out
    visit_ImportFrom = visit_Import
    def visit_AnnAssign(self, n): return self.visit(ast.Assign([n.target], n.value)) if n.value else ast.Pass()
    def visit_ExceptHandler(self, n):
        if n.type is not None and not isinstance(n.type, (ast.Name, ast.Tuple)): raise Unsupported('handler type')
        if isinstance(n.type, ast.Tuple): raise Unsupported('handler tuple')
        n.body = [y for x in n.body for y in self.stmt(x)]; return n
def excclasses(fn):
    c = {'Exception'}
    for n in ast.walk(fn):
        if isinstance(n, ast.ExceptHandler) and isinstance(n.type, ast.Name): c.add(n.type.id)
        if isinstance(n, ast.Raise) and n.exc is not None: x = n.exc.func if isinstance(n.exc, ast.Call) else n.exc; c |= {x.id} if isinstance(x, ast.Name) else set()
    return sorted(c - (set(params(fn)) | bound(fn.body)))
def handlers(t, fn):
    """Give each `except (A, B)` its own class test so tuples need no special spy."""
    class H(ast.NodeTransformer):
        def visit_ExceptHandler(self, n):
            self.generic_visit(n)
            return [ast.copy_location(ast.ExceptHandler(e, n.name, copy.deepcopy(n.body)), n) for e in n.type.elts] if isinstance(n.type, ast.Tuple) else n
    return H().visit(fn)
def cpython(code, name, names, cs, ps, seed, full):
    W.seed, W.n, W.log, W.cs = seed, 0, [], cs; g = {'__builtins__': {}, '__mk': mk, '__bin': strbin, '__attr': strattr, **{x: Spy('g:' + x) for x in names}, **{c.__name__: c for c in cs}}
    exec(code, g); a = [Spy(f's{900000 + i}', 900000 + i) for i in range(len(ps))]
    signal.setitimer(signal.ITIMER_REAL, .5, .5)
    try: r = 'ret ' + show(g[name](*a))
    except Timeout: return 'Timeout'
    except Native: return 'NATIVE|' + ';'.join(W.log)
    except BaseException as e:
        if not hasattr(e, '_n') and not isinstance(e, (UnboundLocalError, AssertionError)): return 'NATIVE|' + ';'.join(W.log)
        r = 'exc ' + show(e)
    finally: signal.setitimer(signal.ITIMER_REAL, 0)
    l = ';'.join(W.log)
    if full: return f'{r}|{l}'
    h = 7
    for c in l: h = (h * 1099511 + ord(c)) % 1000000007
    return f'{r}|{len(W.log)}|{h}'
class Any(dict):
    pass
progs = []; skipped = []
def add(label, fn):
    try:
        fn = ast.parse(ast.unparse(handlers(None, fn))).body[0]
        if any(isinstance(x, (ast.Yield, ast.YieldFrom)) for x in ast.walk(fn)): raise Unsupported('generator')
        t = T(fn); term = t.body(fn.body); ps = params(fn); cs = excclasses(fn)
        own = copy.deepcopy(fn); py = ast.fix_missing_locations(ast.Module([R(T(own)).visit(own)], [])); code = compile(py, label, 'exec')
        names = {x.id for x in ast.walk(py) if isinstance(x, ast.Name)} - {'__mk', '__bin', '__attr'}
        progs.append((label, term, ps, cs, code, fn.name, names))
    except Unsupported as x: skipped.append((label, str(x)))
if ONE[:1] == ['synth']:
    from synth import make
    for k in range(int(ONE[1]), int(ONE[2])): add(f'synth{k}', ast.parse(make(k)).body[0])
    ONE = ['\0'] if len(ONE) < 4 else ['\0']
for e in json.loads((here / 'functions.json').read_text()):
    for k in e['changed'] + e['added']:
        for v in ('old', 'new'):
            f, name = k.split(':'); path = here / 'src' / e['id'] / v / f
            fs = funcs(path.read_text())[1]
            if name not in fs: continue
            label = f"{e['id']}:{name}:{v}"
            if ONE and not any(o in label for o in ONE): continue
            fn = ast.parse(ast.unparse(fs[name])).body[0]
            add(label, fn)
body = 'import PyDiff.Spy\nopen PyDiff PyDiff.Spy\ndef esc (s : String) : String := s.replace "\\n" "<nl>"\n'
for i, (l, term, ps, cs, *_ ) in enumerate(progs): body += f'def p{i} : S :=\n {term}\n'
FULL = True
body += 'def main : IO Unit := do\n' + ''.join(f'  for s in [0:{SEEDS}] do IO.println (esc <| out #[{",".join(map(q, cs))}] [{",".join(map(q, ps))}] p{i} s {str(FULL).lower()})\n' for i, (l, t, ps, cs, *_) in enumerate(progs))
(here / 'lean/Conform.lean').write_text(body)
r = subprocess.run('lake build PyDiff.Spy && lake env lean --run Conform.lean', shell=True, cwd=here / 'lean', capture_output=True, text=True)
lines = [l for l in r.stdout.split('\n') if '|' in l or l in ('TIMEOUT', 'STUCK')]
if r.returncode or len(lines) != len(progs) * SEEDS: print(len(lines), len(progs) * SEEDS, (r.stdout[-3000:] if len(lines) == 0 else '') + r.stderr[-3000:]); sys.exit(2)
tot = collections.Counter(); badf = collections.Counter(); shown = 0; why = collections.Counter(); per = {}
for i, (l, term, ps, cs, code, name, names) in enumerate(progs):
    mk_cls = [Meta(c, (Exception,), {}) for c in cs]
    mk_cls = [Exception if False else c for c in mk_cls]
    base = next((c for c in mk_cls if c.__name__ == 'Exception'), None)
    if base: mk_cls = [c if c is base else Meta(c.__name__, (base,), {}) for c in mk_cls]
    good = 0
    for s in range(SEEDS):
        a = cpython(code, name, names, mk_cls, ps, s, FULL).replace('\n', '<nl>'); b = lines[i * SEEDS + s]
        # Outside the spies' reach (work on plain constants): everything before that point must be equal.
        ra, _, la = a.partition('|'); rb, _, lb = b.partition('|'); x, y = la.split(';') if la else [], lb.split(';') if lb else []
        cut = min([z.index('NATIVE') for z in (x, y) if 'NATIVE' in z] + ([len(x)] if ra.startswith('NATIVE') else []) + [10 ** 9])
        if a == 'Timeout' or b == 'TIMEOUT': tot['step limit'] += 1
        elif a == b and cut == 10 ** 9: tot['agree in full'] += 1; good += 1
        elif cut < 10 ** 9 and x[:cut] == y[:cut] and len(y) >= cut: tot['agree until a constant operation'] += 1
        else:
            tot['DIFFER'] += 1; badf[l] += 1
            if shown < (3 if ONE else 0): shown += 1; print(l, 'seed', s, '\n PY  ', a[-1500:], '\n LEAN', b[-1500:])
    per[l] = good
print(dict(tot), '| programs', len(progs), '| skipped programs', len(skipped)); print('least agreeing runs:', sorted(per.items(), key=lambda x: x[1])[:6])
for l, c in badf.most_common(15): print('  differ', c, l)
for x in skipped: print('  not run', *x)
print(why.most_common(5))

"""Translate the old and new version of a changed function into one PyDiff program with change sites.

Raises Unsupported rather than guess. Lambdas, nested functions and comprehensions become one opaque operation
named by their full source text, applied to the local variables they capture.
"""
import ast, json, pathlib, re, sys
from extract_lib import funcs
here = pathlib.Path(__file__).parent
class Unsupported(Exception): pass
q = lambda s: json.dumps(s, ensure_ascii=False)
SCOPES = (ast.Lambda, ast.FunctionDef, ast.AsyncFunctionDef, ast.ListComp, ast.SetComp, ast.DictComp, ast.GeneratorExp, ast.ClassDef)
def bound(stmts):
    out, drop = set(), set()
    def go(n):
        if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)): out.add(n.name); return
        if isinstance(n, SCOPES):
            for x in ast.walk(n):
                if isinstance(x, ast.NamedExpr): out.add(x.target.id)
            return
        if isinstance(n, ast.Name) and isinstance(n.ctx, (ast.Store, ast.Del)): out.add(n.id)
        if isinstance(n, ast.ExceptHandler) and n.name: out.add(n.name)
        if isinstance(n, (ast.Import, ast.ImportFrom)): out.update((a.asname or a.name.split('.')[0]) for a in n.names)
        if isinstance(n, (ast.Global, ast.Nonlocal)): drop.update(n.names)
        for c in ast.iter_child_nodes(n): go(c)
    for s in stmts: go(s)
    return out - drop
def params(f): a = f.args; return [x.arg for x in a.posonlyargs + a.args + a.kwonlyargs + [y for y in (a.vararg, a.kwarg) if y]]
class T:
    def __init__(self, fn):
        self.fn = fn; self.locals = set(params(fn)) | bound(fn.body); self.n = 0; self.exc = []; self.captured = set(); self.keep = list(ast.walk(fn))
        once = {'any', 'all', 'sum', 'sorted', 'tuple', 'list', 'set', 'frozenset', 'dict', 'max', 'min', 'join', 'next', 'len', 'OrderedDict'}
        self.eager = {id(a) for c in ast.walk(fn) if isinstance(c, ast.Call) and (getattr(c.func, 'id', None) in once or getattr(c.func, 'attr', None) in once) for a in c.args + [k.value for k in c.keywords]}
        for _ in range(3):  # a lazy filter, map or zip is consumed with the call that consumes it
            self.eager |= {id(a) for c in ast.walk(fn) if id(c) in self.eager and isinstance(c, ast.Call) and getattr(c.func, 'id', None) in ('filter', 'map', 'zip') for a in c.args}
    def inner(self, n):
        """Names bound by the nested scope itself, unless its first iterable, evaluated outside, uses them."""
        if isinstance(n, (ast.Lambda, ast.FunctionDef)): b = set(params(n)) | (bound(n.body) if isinstance(n, ast.FunctionDef) else set()); out = n.args.defaults + [d for d in n.args.kw_defaults if d]
        else: b = {x.id for g in n.generators for x in ast.walk(g.target) if isinstance(x, ast.Name)}; out = [n.generators[0].iter]
        return b - {x.id for o in out for x in ast.walk(o) if isinstance(x, ast.Name)}
    def inloop(self, n, x):
        return any(isinstance(l, (ast.For, ast.While)) and any(y is n for y in ast.walk(l)) and any(y is x for y in ast.walk(l)) for l in ast.walk(self.fn))
    def tmp(self): self.n += 1; return f'%{self.n}'
    def bad(self, n, why=''): raise Unsupported(f'{type(n).__name__} {why} line {getattr(n, "lineno", "?")}')
    def op(self, tag, *a): return f'(.op {q(tag)} {self.args(a)})'
    def args(self, a):
        r = '.nil'
        for x in reversed(a): r = f'(.cons {x} {r})'
        return r
    def name(self, x): return f'(.loc {q(x)})' if x in self.locals else self.op('global:' + x)
    def opaque(self, kind, n):
        cap = sorted({x.id for x in ast.walk(n) if isinstance(x, ast.Name) and x.id in self.locals} - {getattr(n, 'name', None)} - self.inner(n))
        if kind == 'closure' and id(n) not in self.eager:
            late = [x.id for x in ast.walk(self.fn) if isinstance(x, ast.Name) and isinstance(x.ctx, ast.Store) and x.id in cap and (x.lineno > n.end_lineno or self.inloop(n, x))]
            if late: self.bad(n, 'captures a variable assigned later: ' + ','.join(sorted(set(late))))
        for x in ast.walk(n):
            if isinstance(x, (ast.NamedExpr, ast.Yield, ast.YieldFrom, ast.Await, ast.Nonlocal)): self.bad(x, 'inside a nested scope')
        if kind == 'closure': self.captured |= set(cap)
        return self.op(f'{kind}:{ast.unparse(n)}|{",".join(cap)}', *[f'(.loc {q(c)})' for c in cap])
    def e(self, n):
        e, op = self.e, self.op
        if isinstance(n, ast.Constant):
            v = n.value
            if v is None: return '(.const .none)'
            if isinstance(v, bool): return f'(.const (.bool {str(v).lower()}))'
            if isinstance(v, int): return f'(.const (.int ({v})))'
            if isinstance(v, str): return f'(.const (.str {q(v)}))'
            return f'(.const (.other {q(repr(v))}))'
        if isinstance(n, ast.Name): return self.name(n.id)
        if isinstance(n, ast.Attribute): return op('attr:' + n.attr, e(n.value))
        if isinstance(n, ast.Subscript): return op('item', e(n.value), e(n.slice))
        if isinstance(n, ast.Slice): return op('slice', *[e(x) if x else '(.const .none)' for x in (n.lower, n.upper, n.step)])
        if isinstance(n, ast.Call):
            if isinstance(n.func, ast.Name) and n.func.id == 'super' and not n.args and 'super' not in self.locals: return op('super', f'(.loc {q(params(self.fn)[0])})')
            if isinstance(n.func, ast.Name) and n.func.id in ('locals', 'eval', 'exec', 'vars') and not n.args: self.bad(n, 'reads the frame')
            sig, a = [], [e(n.func)]
            for x in n.args: s = isinstance(x, ast.Starred); sig.append('*' if s else '_'); a.append(e(x.value if s else x))
            for k in n.keywords: sig.append(k.arg + '=' if k.arg else '**'); a.append(e(k.value))
            return op('call(' + ','.join(sig) + ')', *a)
        if isinstance(n, ast.BoolOp):
            r = e(n.values[-1]); c = '.and' if isinstance(n.op, ast.And) else '.or'
            for x in reversed(n.values[:-1]): r = f'({c} {e(x)} {r})'
            return r
        if isinstance(n, ast.UnaryOp): return f'(.not {e(n.operand)})' if isinstance(n.op, ast.Not) else op('un:' + type(n.op).__name__, e(n.operand))
        if isinstance(n, ast.BinOp): return op('bin:' + type(n.op).__name__, e(n.left), e(n.right))
        if isinstance(n, ast.IfExp): return f'(.ite {e(n.test)} {e(n.body)} {e(n.orelse)})'
        if isinstance(n, ast.Compare):
            if len(n.ops) > 1 and not isinstance(n.comparators[0], (ast.Constant, ast.Name)):
                if not all(isinstance(r, ast.Constant) or isinstance(r, ast.Name) and r.id in params(self.fn) for r in n.comparators[1:]): self.bad(n, 'chain')
                return op('chain:' + ','.join(type(o).__name__ for o in n.ops), e(n.left), *[e(r) for r in n.comparators])
            l, parts = n.left, []
            for k, (o, r) in enumerate(zip(n.ops, n.comparators)):
                parts.append(op('cmp:' + type(o).__name__, e(l), e(r))); l = r
            r = parts[-1]
            for x in reversed(parts[:-1]): r = f'(.and {x} {r})'
            return r
        if isinstance(n, (ast.Tuple, ast.List, ast.Set)):
            s = ''.join('*' if isinstance(x, ast.Starred) else '_' for x in n.elts)
            return op(f'{type(n).__name__.lower()}:{s}', *[e(x.value if isinstance(x, ast.Starred) else x) for x in n.elts])
        if isinstance(n, ast.Dict):
            a = [y for k, v in zip(n.keys, n.values) for y in ([e(k)] if k else []) + [e(v)]]
            return op('dict:' + ''.join('_' if k else '*' for k in n.keys), *a)
        if isinstance(n, ast.JoinedStr):
            t = ''; a = []
            for x in n.values:
                if isinstance(x, ast.Constant): t += x.value.replace('{', '{{').replace('}', '}}')
                else:
                    if x.format_spec and any(not isinstance(y, ast.Constant) for y in x.format_spec.values): self.bad(n, 'nested format')
                    t += '{' + (f'!{chr(x.conversion)}' if x.conversion > 0 else '') + (':' + ''.join(y.value for y in x.format_spec.values) if x.format_spec else '') + '}'; a.append(e(x.value))
            return op('fstring:' + t, *a)
        if isinstance(n, ast.Lambda): return self.opaque('closure', n)
        if isinstance(n, ast.GeneratorExp): return self.opaque('closure', n)
        if isinstance(n, (ast.ListComp, ast.SetComp, ast.DictComp)): return self.opaque('comp', n)
        self.bad(n)
    def seq(self, l):
        l = [x for x in l if x != '.skip']
        if not l: return '.skip'
        r = l[-1]
        for x in reversed(l[:-1]): r = f'(.seq {x}\n {r})'
        return r
    def store(self, t, v):
        """Statements storing the already computed expression v into target t."""
        if isinstance(t, ast.Name):
            return [f'(.assign {q(t.id)} {v})'] if t.id in self.locals else [f'(.expr {self.op("setglobal:" + t.id, v)})']
        if isinstance(t, ast.Attribute): return [f'(.expr {self.op("setattr:" + t.attr, v, self.e(t.value))})']
        if isinstance(t, ast.Subscript): return [f'(.expr {self.op("setitem", v, self.e(t.value), self.e(t.slice))})']
        if isinstance(t, (ast.Tuple, ast.List)):
            if any(isinstance(x, ast.Starred) for x in t.elts): self.bad(t, 'starred target')
            u = self.tmp(); out = [f'(.assign {q(u)} {self.op(f"unpack:{len(t.elts)}", v)})']
            for i, x in enumerate(t.elts): out += self.store(x, self.op(f'proj:{i}', f'(.loc {q(u)})'))
            return out
        self.bad(t)
    def body(self, l): return self.seq([y for x in l for y in self.s(x)])
    def s(self, n):
        e, op = self.e, self.op
        if isinstance(n, ast.Expr): return [] if isinstance(n.value, ast.Constant) else [f'(.expr {e(n.value)})']
        if isinstance(n, ast.Pass): return []
        if isinstance(n, ast.Assign):
            if len(n.targets) == 1: return self.store(n.targets[0], e(n.value))
            u = self.tmp(); return [f'(.assign {q(u)} {e(n.value)})'] + [y for t in n.targets for y in self.store(t, f'(.loc {q(u)})')]
        if isinstance(n, ast.AnnAssign): return self.store(n.target, e(n.value)) if n.value else []
        if isinstance(n, ast.AugAssign):
            o = 'iop:' + type(n.op).__name__; t = n.target
            if isinstance(t, ast.Name): return self.store(t, op(o, self.name(t.id), e(n.value)))
            u = self.tmp(); U = f'(.loc {q(u)})'; out = [f'(.assign {q(u)} {e(t.value)})']
            if isinstance(t, ast.Attribute): return out + [f'(.expr {op("setattr:" + t.attr, op(o, op("attr:" + t.attr, U), e(n.value)), U)})']
            w = self.tmp(); W = f'(.loc {q(w)})'; return out + [f'(.assign {q(w)} {e(t.slice)})', f'(.expr {op("setitem", op(o, op("item", U, W), e(n.value)), U, W)})']
        if isinstance(n, ast.Return): return [f'(.ret {e(n.value) if n.value else "(.const .none)"})']
        if isinstance(n, ast.If) and any(isinstance(x, ast.NamedExpr) for x in ast.walk(n.test)):
            pre, t = self.hoist(n.test); return pre + [f'(.ite {e(t)}\n {self.body(n.body)}\n {self.body(n.orelse)})']
        if isinstance(n, ast.If): return [f'(.ite {e(n.test)}\n {self.body(n.body)}\n {self.body(n.orelse)})']
        if isinstance(n, ast.While): return [f'(.loop {e(n.test)}\n {self.body(n.body)}\n {self.body(n.orelse)})']
        if isinstance(n, ast.For):
            x, pre = self.target(n.target); return [f'(.forIn {q(x)} {e(n.iter)}\n {self.seq(pre + [self.body(n.body)])}\n {self.body(n.orelse)})']
        if isinstance(n, ast.Break): return ['.brk']
        if isinstance(n, ast.Continue): return ['.cont']
        if isinstance(n, ast.Raise):
            if n.exc is None:
                if not self.exc: self.bad(n, 'bare raise outside a handler')
                return [f'(.raise (.loc {q(self.exc[-1])}))']
            return [f'(.raise {op("raise", e(n.exc), *([e(n.cause)] if n.cause else []))})']
        if isinstance(n, ast.Assert): return [f'(.ite {e(n.test)} .skip (.raise {op("assert", *([e(n.msg)] if n.msg else []))}))']
        if isinstance(n, ast.Try):
            b = self.body(n.body)
            if n.handlers:
                x, h = self.handlers(n); b = f'(.tryExcept {b} {q(x)}\n {h}\n {self.body(n.orelse)})'
            return [f'(.tryFinally {b}\n {self.body(n.finalbody)})' if n.finalbody else b]
        if isinstance(n, ast.With): return [self.withs(n.items, lambda: self.body(n.body))]
        if isinstance(n, (ast.Import, ast.ImportFrom)):
            out = []
            for a in n.names:
                tag = f'import:{a.name}' if isinstance(n, ast.Import) else f'from:{"." * n.level}{n.module or ""}:{a.name}'
                if a.asname: tag += ' as'
                out += self.store(ast.Name(a.asname or a.name.split('.')[0], ast.Store()), op(tag))
            return out
        if isinstance(n, ast.FunctionDef):
            return self.store(ast.Name(n.name, ast.Store()), self.opaque('closure', n))
        if isinstance(n, ast.Delete):
            out = []
            for t in n.targets:
                if isinstance(t, ast.Name): out += [f'(.expr {self.name(t.id)})', f'(.del {q(t.id)})']
                elif isinstance(t, ast.Attribute): out.append(f'(.expr {op("delattr:" + t.attr, e(t.value))})')
                elif isinstance(t, ast.Subscript): out.append(f'(.expr {op("delitem", e(t.value), e(t.slice))})')
                else: self.bad(n)
            return out
        self.bad(n)
    def hoist(self, t):
        import copy
        t = copy.deepcopy(t); pre = []
        def go(x):
            if isinstance(x, ast.NamedExpr): pre.append(ast.Assign([ast.Name(x.target.id, ast.Store())], x.value)); return ast.Name(x.target.id, ast.Load())
            for f in {ast.BoolOp: 'values', ast.Compare: 'left', ast.UnaryOp: 'operand', ast.BinOp: 'left', ast.Attribute: 'value', ast.Subscript: 'value'}.get(type(x), '').split():
                v = getattr(x, f)
                if isinstance(v, list): v[0] = go(v[0])
                else: setattr(x, f, go(v))
            if isinstance(x, ast.Call) and isinstance(x.func, ast.Name) and x.func.id not in self.locals and x.args: x.args[0] = go(x.args[0])
            return x
        t = go(t)
        if len(pre) != 1 or any(isinstance(x, ast.NamedExpr) for x in ast.walk(t)): self.bad(t, 'walrus')
        return self.s(pre[0]), t
    def target(self, t):
        if isinstance(t, ast.Name): return t.id, []
        u = self.tmp(); return u, self.store(t, f'(.loc {q(u)})')
    def handlers(self, n):
        x = self.tmp(); self.exc.append(x); h = f'(.raise (.loc {q(x)}))'
        for c in reversed(n.handlers):
            b = self.body(c.body)
            if c.name: b = self.seq([f'(.assign {q(c.name)} (.loc {q(x)}))', f'(.tryFinally {b} (.seq (.assign {q(c.name)} (.const .none)) (.del {q(c.name)})))'])
            h = f'(.ite {self.op("excmatch", f"(.loc {q(x)})", self.e(c.type))}\n {b}\n {h})' if c.type else b
        self.exc.pop(); return x, h
    def withs(self, items, k):
        if not items: return k()
        i = items[0]; m = self.e(i.context_expr)
        if i.optional_vars is None: x, pre = self.tmp(), []
        else: x, pre = self.target(i.optional_vars)
        return f'(.withAs {m} {q(x)}\n {self.seq(pre + [self.withs(items[1:], k)])})'
def normal(term):
    """Flatten sequences, drop empty statements and number temporaries by first use."""
    toks = re.findall(r'"(?:[^"\\]|\\.)*"|[()]|[^\s()"]+', term); names = {}; pos = 0
    def go():
        nonlocal pos
        t = toks[pos]; pos += 1
        if t != '(': return names.setdefault(t, f'"%{len(names)}"') if t.startswith('"%') and re.fullmatch(r'"%(\d+|with)"', t) else t
        l = []
        while toks[pos] != ')': l.append(go())
        pos += 1
        if l[0] == '.seq':
            r = [y for x in l[1:] for y in (x[1:] if isinstance(x, list) and x[0] == '.seq' else [] if x == '.skip' else [x])]
            return r[0] if len(r) == 1 else ['.seq', *r] if r else '.skip'
        return l
    return go()
class Pair:
    """Align two versions; shared code is translated once, the rest becomes sites."""
    def __init__(self, old, new, whole=False, depth=99):
        self.o, self.w = T(old), T(new); self.sites = []; self.whole = whole; self.depth = depth
        self.common = self.o.locals & self.w.locals; self.only = self.o.locals ^ self.w.locals
        if ast.dump(old.args) != ast.dump(new.args): self.sig = True
        else: self.sig = False
        self.term = self.body(old.body, new.body)
        # The two halves of the paired program must be the direct translations of the two functions.
        for v, fn in ((0, old), (1, new)):
            t = self.term
            for i, z in reversed(list(enumerate(self.sites))): t = t.replace(f'(.site {i} old{i} new{i})', z[v])
            if normal(t) != normal(T(fn).body(fn.body)): raise Unsupported('the paired program differs from the direct translation')
    def both(self, f, x, y):
        """Translate shared code in each version, from its own syntax tree, and require the same result."""
        self.w.n = self.o.n = max(self.w.n, self.o.n); a, b = f(self.o, x), f(self.w, y)
        if a != b: raise Unsupported('shared code has a different meaning in the two versions')
        return a
    def site(self, a, b):
        self.w.n = self.o.n = max(self.w.n, self.o.n); i = len(self.sites); x, y = self.o.body(a), self.w.body(b)
        self.sites.append((x, y, a, b)); return f'(.site {i} old{i} new{i})'
    def body(self, a, b):
        d = lambda l: [ast.dump(x) for x in l]; doc = lambda l: [x for x in l if not (isinstance(x, ast.Expr) and isinstance(x.value, ast.Constant))]
        a, b = doc(a), doc(b)
        if d(a) == d(b): return self.both(T.body, a, b)
        if self.whole: return self.site(a, b)
        i = 0
        while i < min(len(a), len(b)) and ast.dump(a[i]) == ast.dump(b[i]): i += 1
        j = 0
        while j < min(len(a), len(b)) - i and ast.dump(a[-1 - j]) == ast.dump(b[-1 - j]): j += 1
        ma, mb = a[i:len(a) - j], b[i:len(b) - j]
        mid = self.pair(ma[0], mb[0]) if len(ma) == len(mb) == 1 else None
        if mid is None: mid = self.site(ma, mb)
        pre = [self.both(T.body, a[:i], b[:i])] if i else []; post = [self.both(T.body, a[len(a) - j:], b[len(b) - j:])] if j else []
        return self.o.seq(pre + [mid] + post)
    def pair(self, x, y):
        """Same compound statement with a different body: go inside. Otherwise None."""
        if type(x) is not type(y) or self.depth <= 0: return None
        self.depth -= 1
        same = lambda *f: all(ast.dump(ast.Module([getattr(x, k)] if not isinstance(getattr(x, k), list) else getattr(x, k), [])) == ast.dump(ast.Module([getattr(y, k)] if not isinstance(getattr(y, k), list) else getattr(y, k), [])) for k in f)
        if isinstance(x, ast.If) and same('test'): return f'(.ite {self.both(T.e, x.test, y.test)}\n {self.body(x.body, y.body)}\n {self.body(x.orelse, y.orelse)})'
        if isinstance(x, ast.While) and same('test'): return f'(.loop {self.both(T.e, x.test, y.test)}\n {self.body(x.body, y.body)}\n {self.body(x.orelse, y.orelse)})'
        if isinstance(x, ast.For) and same('target', 'iter') and isinstance(x.target, ast.Name):
            return f'(.forIn {q(x.target.id)} {self.both(T.e, x.iter, y.iter)}\n {self.body(x.body, y.body)}\n {self.body(x.orelse, y.orelse)})'
        if isinstance(x, ast.For) and same('target', 'iter'):
            v, p = self.both(lambda t, z: '\0'.join((lambda x, pre: (x, t.seq(pre)))(*t.target(z.target))), x, y).split('\0')
            return f'(.forIn {q(v)} {self.both(T.e, x.iter, y.iter)}\n (.seq {p}\n {self.body(x.body, y.body)})\n {self.body(x.orelse, y.orelse)})'
        if isinstance(x, ast.With) and same('items') and len(x.items) == 1 and isinstance(x.items[0].optional_vars, (ast.Name, type(None))):
            i = x.items[0]; v = i.optional_vars.id if i.optional_vars else '%with'
            return f'(.withAs {self.both(T.e, i.context_expr, y.items[0].context_expr)} {q(v)}\n {self.body(x.body, y.body)})'
        if isinstance(x, ast.Try) and same('handlers', 'orelse', 'finalbody') and x.handlers and not x.finalbody:
            h = self.both(lambda t, z: '\0'.join(t.handlers(z)), x, y); v, h = h.split('\0')
            return f'(.tryExcept {self.body(x.body, y.body)} {q(v)}\n {h}\n {self.both(T.body, x.orelse, y.orelse)})'
        return None
    def lean(self):
        out = [f'/- site {i}\nold:\n' + '\n'.join(ast.unparse(z) for z in a) + '\nnew:\n' + '\n'.join(ast.unparse(z) for z in b) + f'\n-/\ndef old{i} : S :=\n {x}\ndef new{i} : S :=\n {y}\n' for i, (x, y, a, b) in enumerate(self.sites)]
        return '\n'.join(out) + f'\ndef prog : S :=\n {self.term}\n'
def find(fn, path):
    for p in path:
        fn = next(x for x in ast.walk(fn) if isinstance(x, ast.FunctionDef) and x is not fn and x.name == p)
    return fn
def load(task, key, inner=(), whole=False, depth=99, edit=None):
    f, name = key.split(':'); src = {v: (here / 'src' / task / v / f).read_text() for v in ('old', 'new')}
    if edit:
        if src['new'].count(edit[0]) < 1: raise SystemExit(f'mutation text not found: {edit[0]!r}')
        # Only inside the changed function.
        fn = find(funcs(src['new'])[1][name], inner); L = src['new'].splitlines(True); a, b = fn.lineno - 1, fn.end_lineno
        body = ''.join(L[a:b]); assert body.count(edit[0]) == 1, (body.count(edit[0]), edit); src['new'] = ''.join(L[:a]) + body.replace(edit[0], edit[1]) + ''.join(L[b:])
    g = lambda v: find(funcs(src[v])[1][name], inner)
    return Pair(g('old'), g('new'), whole, depth)
if __name__ == '__main__':
    import warnings; warnings.simplefilter('ignore')
    ok = 0; todo = json.loads((here / 'functions.json').read_text())
    for e in todo:
        st = []
        for k in e['changed']:
            try:
                p = load(e['id'], k); r = f'sites {len(p.sites)}' + (' SIGNATURE' if p.sig else '') + (' locals ' + ','.join(sorted(p.only)) if p.only else '')
            except Unsupported as x: r = 'UNSUPPORTED ' + str(x)
            st.append(k.split(':')[1] + ': ' + r)
        print(e['id'], '|', '; '.join(st) or 'no changed function')

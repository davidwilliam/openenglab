"""Random Python functions that combine every statement and expression form the translator covers."""
import random
def make(k):
    r = random.Random(k); V = ['a', 'b', 'c', 'u', 'v']; G = ['g1', 'g2']
    def x(d=2):
        if d <= 0 or r.random() < .25: return r.choice(V[:3] * 3 + V + G)
        y = lambda: x(d - 1)
        return r.choice([lambda: f'{r.choice(V + G)}.{r.choice("pqr")}', lambda: f'{r.choice(V + G)}({y()}, {y()})', lambda: f'{r.choice(V + G)}({y()}, k={y()})', lambda: f'{r.choice(V + G)}(*{y()}, **{y()})',
            lambda: f'{r.choice(V)}[{y()}]', lambda: f'{r.choice(V)}[{y()}:]', lambda: f'({y()} and {y()})', lambda: f'({y()} or {y()} or {y()})', lambda: f'(not {y()})', lambda: f'({y()} if {y()} else {y()})',
            lambda: f'({r.choice(V)} {r.choice(["+", "-", "%"])} {y()})', lambda: f'({r.choice(V)} {r.choice(["==", "<", "!=", ">="])} {y()})', lambda: f'({r.choice(V)} is {r.choice(["None", "a", "b"])})', lambda: f'({y()} in {r.choice(V)})',
            lambda: f'({r.choice(V)} < {r.choice(V)} < {y()})', lambda: f'[{y()}, *{y()}]', lambda: f'({y()}, {y()})', lambda: '{' + f'{y()}: {y()}' + '}', lambda: f"f'k{{{y()}}}'", lambda: f'(-{r.choice(V)})', lambda: f'(lambda z: z + d)', lambda: f'[z for z in {y()} if z]'])()
    def block(d, loop, exc, ind):
        out = []
        for _ in range(r.randint(1, 3)): out += stmt(d, loop, exc, ind)
        return out
    def stmt(d, loop, exc, ind):
        p = ' ' * ind; b = lambda l=loop, e=exc: block(d - 1, l, e, ind + 1); simple = ['assign'] * 4 + ['expr', 'aug', 'attr', 'item', 'augattr', 'augitem', 'multi', 'unpack', 'del', 'assert', 'ret', 'raise', 'delattr', 'delitem', 'import'] + ['brk', 'cont'] * 2 * loop + ['reraise'] * exc
        k = r.choice(simple if d <= 0 else simple + ['if', 'for', 'while', 'try', 'tryelse', 'finally', 'tryfull', 'with'] * 3)
        t = r.choice(V); y = x()
        match k:
            case 'assign': return [f'{p}{t} = {y}']
            case 'expr': return [f'{p}{y}']
            case 'aug': return [f'{p}{t} += {y}']
            case 'attr': return [f'{p}{t}.p = {y}']
            case 'item': return [f'{p}{t}[{x(1)}] = {y}']
            case 'augattr': return [f'{p}{t}.p += {y}']
            case 'augitem': return [f'{p}{t}[{x(1)}] -= {y}']
            case 'multi': return [f'{p}{t} = {r.choice(V)}.q = {y}']
            case 'unpack': return [f'{p}{t}, {r.choice(V)} = {y}']
            case 'del': return [f'{p}del {t}']
            case 'delattr': return [f'{p}del {t}.q']
            case 'delitem': return [f'{p}del {t}[{x(1)}]']
            case 'assert': return [f'{p}assert {y}, {x(1)}']
            case 'ret': return [f'{p}if {x(1)}:', f'{p} return {y}']
            case 'raise': return [f'{p}if {x(1)}:', f'{p} raise {r.choice(["KeyError", "ValueError"])}({x(1)})']
            case 'reraise': return [f'{p}if {x(1)}:', f'{p} raise']
            case 'import': return [f'{p}from m.n import {t}']
            case 'brk': return [f'{p}if {x(1)}:', f'{p} break']
            case 'cont': return [f'{p}if {x(1)}:', f'{p} continue']
            case 'if': return [f'{p}if {y}:', *b(), f'{p}else:', *b()]
            case 'for': return [f'{p}for {r.choice([t, "u, v"])} in {y}:', *b(True), f'{p}else:', *b()]
            case 'while': return [f'{p}while {y}:', *b(True), f'{p}else:', *b()]
            case 'with': return [f'{p}with {y} as {t}:', *b()]
            case _:
                h = r.choice(['KeyError', '(KeyError, ValueError)', 'Exception']) + r.choice(['', f' as e'])
                o = [f'{p}try:', *b()]
                if k != 'finally': o += [f'{p}except {h}:', *b(loop, True)]
                if k in ('tryelse', 'tryfull'): o += [f'{p}else:', *b()]
                if k in ('finally', 'tryfull'): o += [f'{p}finally:', *block(d - 1, False, False, ind + 1)]
                return o
    return '\n'.join([f'def f{k}(a, b, c, d):', ' g1.start', *block(3, False, False, 1), *block(3, False, False, 1), f' return {x()}'])
if __name__ == '__main__': print(make(3))

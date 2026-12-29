"""Check every proof and every planted bug, then list the patches whose changed functions are all proved.
This covers criteria 1, 3 and 7 and the first half of 6. Recorded inputs are checked by a separate program."""
import json, subprocess, sys
from gen import generate, screen, here
OK = {'propext', 'Classical.choice', 'Quot.sound'}; only = sys.argv[1:]
def lean(name, text, tag):
    f = here / 'lean/Patches' / f'{name}{tag}.lean'; f.write_text(text)
    r = subprocess.run(['lake', 'env', 'lean', str(f)], cwd=here / 'lean', capture_output=True, text=True); o = r.stdout + r.stderr
    if tag: f.unlink()
    ax = o.split('depends on axioms: [')[-1].split(']')[0] if 'depends on axioms' in o else ''
    return r.returncode == 0 and 'error' not in o and bool(ax) and set(ax.replace('\n', ' ').replace(' ', '').split(',')) <= OK, o
def excluded(e):
    if e['outside_functions'] or e['nonpython'] or e['removed']: return 'changes code outside functions'
    if any(k.split('.')[-1].startswith('__') for k in e['added']): return 'adds a special method'
    return '' if e['changed'] else 'changes no function'
screen((here / 'lean/PyDiff/Lemmas.lean').read_text().split('/- lemmas -/')[1].rsplit('end PyDiff', 1)[0])
if subprocess.run(['lake', 'build', 'PyDiff'], cwd=here / 'lean', capture_output=True).returncode: sys.exit('PyDiff does not build')
bad = 0; proved = {}
for f in sorted((here / 'proofs').glob('*.json')):
    if only and f.stem not in only: continue
    m = json.loads(f.read_text()); res = []
    try: ok, o = lean(f.stem, generate(f.stem, m), '')
    except Exception as x: ok, o = False, f'{type(x).__name__}: {x}'
    for k, e in enumerate(m['mutants']):
        try: r = 'ACCEPTED' if lean(f.stem, generate(f.stem, m, e), f'_m{k}')[0] else 'rejected'
        except BaseException as x: r = f'NOT RUN ({type(x).__name__}: {x})'
        res.append(r)
    good = ok and len(res) >= 3 and all(r == 'rejected' for r in res); bad += not good
    if good: proved.setdefault(m['task'], set()).add(m['function'])
    print(f"{f.stem:18} {'PROVED' if ok else 'NOT PROVED'}  assumptions {len(m.get('assumptions', []))}  planted bugs: {', '.join(res)}  | C: {m['condition']}", flush=True)
    if not ok: print(o[:3000])
if not only:
    n = 0
    for e in json.loads((here / 'functions.json').read_text()):
        x = excluded(e); done = proved.get(e['id'], set()); full = not x and set(e['changed']) <= done; n += full
        if full or done: print('patch', e['id'], 'PROVED IN LEAN' if full else f"incomplete: {x or sorted(set(e['changed']) - done)}")
    print(n, 'patches proved in Lean; recorded inputs still to be checked')
sys.exit(bad > 0)

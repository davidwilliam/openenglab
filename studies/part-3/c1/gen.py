"""Generate lean/Patches/<name>.lean from the real sources and a proof file. gen.py [mutation]"""
import ast, json, pathlib, re, sys
from translate import T, Unsupported, load, here, q
import warnings; warnings.simplefilter('ignore')
def cond(pair, text):
    t = T.__new__(T); t.__dict__.update(pair.o.__dict__); t.locals = pair.o.locals; return t.e(ast.parse(text, mode='eval').body)
WORDS = r'\b(axiom|sorry|admit|macro|macro_rules|syntax|notation|infixl?|infixr|prefix|postfix|elab|elab_rules|namespace|open|set_option|instance|attribute|unsafe|opaque|native_decide|end|section|import|export|run_cmd|initialize|deriving|local|scoped|abbrev|class|structure|inductive)\b|#|@\[|«'
def screen(text):
    """A proof file holds only definitions and theorems, and cannot change the meaning of the claim."""
    code = re.sub(r'/-.*?-/', '', text, flags=re.S); code = re.sub(r'--.*', '', code); x = re.search(WORDS, code)
    if x: raise Unsupported(f'`{x.group()}` is not allowed in a proof file')
    for l in code.split('\n'):
        if l and not l[0].isspace() and not re.match(r'(theorem|def) ', l): raise Unsupported(f'unexpected top-level text: {l[:60]}')
    return text
def generate(name, m, edit=None):
    p = load(m['task'], m['function'], m.get('inner', ()), m.get('whole', False), m.get('depth', 99), edit)
    if p.sig: raise Unsupported('signature changed')
    c = m['condition']; c = c if isinstance(c, list) else [c] * len(p.sites)
    out = f"import PyDiff\nopen PyDiff\nnamespace {name}\n\n/-! {m['task']}, `{m['function']}`\n\nCondition: " + '; '.join(f'`{x}`' for x in dict.fromkeys(c)) + ' -/\n\n' + p.lean()
    out += '\ndef cond : Nat → E\n' + ''.join(f'  | {i} => {cond(p, x)}\n' for i, x in enumerate(c)) + '  | _ => .const .none\n\n'
    proof = screen((here / 'proofs' / f'{name}.lean').read_text()); hyp = 'A' if re.search(r'^def A ', proof, re.M) else '(fun _ => True)'
    if (hyp == 'A') != bool(m.get('assumptions')): raise Unsupported('the assumption in the proof and the listed assumptions do not match')
    if re.search(r'\b(old|new)\d+\b|\bprog\b', proof.split('def A ')[-1].split('\ntheorem')[0]) and hyp == 'A': raise Unsupported('an assumption mentions a changed statement as a whole')
    # A proof ends in `main`, the claim itself, or in `sites`, the obligation of each change site.
    term = 'main' if re.search(r'^theorem main ', proof, re.M) else '_root_.PyDiff.contained_of fun I a => sites I a'
    return out + proof + f'\n/-- The claim, in a fixed form that the proof file cannot change. -/\ntheorem claim : _root_.PyDiff.Contained {hyp} _root_.{name}.cond _root_.{name}.prog := {term}\nend {name}\n#print axioms {name}.claim\n'
if __name__ == '__main__':
    for f in sorted((here / 'proofs').glob('*.json')):
        m = json.loads(f.read_text()); (here / 'lean/Patches' / f'{f.stem}.lean').write_text(generate(f.stem, m)); print('generated', f.stem)

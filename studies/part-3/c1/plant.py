"""Plant errors in the semantics and the translator, in a copy, and confirm that the comparison with CPython reports them."""
import pathlib, shutil, subprocess, sys
here = pathlib.Path(__file__).parent; work = pathlib.Path(sys.argv[1]); C, T = 'lean/PyDiff/Core.lean', 'translate.py'
P = [('or: branches swapped', C, "      | (.ok true, s) => (.ok u, s)\n      | (.ok false, s) => b.eval r s", "      | (.ok false, s) => (.ok u, s)\n      | (.ok true, s) => b.eval r s"),
 ('for: break runs else', C, "      | .normal r s => forSem it x body orelse n r s\n      | .cont r s => forSem it x body orelse n r s\n      | .brk r s => .normal r s", "      | .normal r s => forSem it x body orelse n r s\n      | .cont r s => forSem it x body orelse n r s\n      | .brk r s => orelse r s"),
 ('try: else part skipped', C, "    | .normal r s => e.sem p n r s\n    | o => o\n  | .tryFinally", "    | .normal r s => .normal r s\n    | o => o\n  | .tryFinally"),
 ('finally skipped after an exception', C, "    | .exc v r s => (f.sem p n r s).bind fun r s => .exc v r s", "    | .exc v r s => .exc v r s"),
 ('with: no exit call on return', C, "        | .ret v r s => exitWith I m (I.const .none) r s fun _ s => .ret v r s", "        | .ret v r s => .ret v r s"),
 ('not: result inverted in tests', C, "    | (.ok t, s) => (.ok !t, s)", "    | (.ok t, s) => (.ok t, s)"),
 ('call: function evaluated last', T, "            return op('call(' + ','.join(sig) + ')', *a)", "            return op('call(' + ','.join(sig) + ')', *a[1:], a[0])"),
 ('item store: key before object', T, 'self.op("setitem", v, self.e(t.value), self.e(t.slice))', 'self.op("setitem", v, self.e(t.slice), self.e(t.value))'),
 ('for: else part dropped', T, "{self.seq(pre + [self.body(n.body)])}\\n {self.body(n.orelse)})", "{self.seq(pre + [self.body(n.body)])}\\n .skip)")]
missed = 0
for name, f, a, b in P:
    if work.exists(): shutil.rmtree(work)
    shutil.copytree(here, work, ignore=shutil.ignore_patterns('.venv', 'tools', 'try', 'Patches'))
    t = (work / f).read_text(); assert t.count(a) == 1, (name, t.count(a)); (work / f).write_text(t.replace(a, b))
    l = ''
    for a in (['100'], ['30', 'synth', '0', '100']):
        o = subprocess.run([sys.executable, 'conform.py', *a], cwd=work, capture_output=True, text=True).stdout
        l += next((x.split('|')[0] for x in o.split('\n') if x.startswith('{')), o[-300:])
    missed += "'DIFFER'" not in l; print(f'{name:36} {l}', flush=True)
shutil.rmtree(work); print('missed', missed)

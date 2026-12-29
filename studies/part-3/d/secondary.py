"""secondary.py: the measure of SECONDARY.md. An `edit` or `write` call counts as "in between" whether or not it succeeded, as written; the second run counts only those that succeeded."""
import json, pathlib, re
here = pathlib.Path(__file__).resolve().parent; tasks = json.loads((here / 'final-tasks.json').read_text())
rd = lambda p: [json.loads(l) for l in p.read_text(errors='replace').splitlines() if l.strip()]
def one(d, only_ok):
    S = [w['at'] / 1000 for w in rd(d / 'wire.jsonl') if w['kind'] == 'compaction']; T = sorted(rd(d / 'tools.jsonl'), key=lambda x: x['at'])
    c = dict(reads=0, rep_reads=0, cmds=0, rep_cmds=0, calls_after=0)
    if not S: return c
    lines = lambda x: {int(n) for n in re.findall(r'^\s*(\d+): ?', str(x['result'].get('content') or ''), re.M)} if x['tool'] == 'read' and 'error' not in x['result'] else set()
    N = [lines(x) for x in T]; ch = [x['tool'] in ('edit', 'write') and not (only_ok and 'error' in x['result']) for x in T]
    for i, x in enumerate(T):
        past = [s for s in S if s < x['at']]
        if not past: continue
        c['calls_after'] += 1; prev = [j for j in range(i) if T[j]['at'] < past[-1]]
        if N[i]:
            c['reads'] += 1; p = x['input']['path']
            c['rep_reads'] += any(N[j] & N[i] and T[j]['input']['path'] == p and not any(ch[k] and T[k]['input'].get('path') == p for k in range(j + 1, i)) for j in prev)
        if x['tool'] == 'shell':
            c['cmds'] += 1; c['rep_cmds'] += any(T[j]['tool'] == 'shell' and T[j]['input']['command'] == x['input']['command'] and not any(ch[j + 1:i]) for j in prev)
    return c
if __name__ == '__main__':
  for only_ok in (False, True):
      print('edits in between:', 'only successful' if only_ok else 'any (as written)')
      for a in ('plain', 'record'):
          R = {t: one(here / 'runs' / t / a, only_ok) for t in tasks}; s = {k: sum(r[k] for r in R.values()) for k in R[tasks[0]]}
          print(f"{a:7} repeated reads {s['rep_reads']} of {s['reads']} ({100 * s['rep_reads'] / max(1, s['reads']):.0f}%), repeated commands {s['rep_cmds']} of {s['cmds']} ({100 * s['rep_cmds'] / max(1, s['cmds']):.0f}%), calls after the first summary {s['calls_after']}")
          if not only_ok:
              for t, r in R.items(): print('   ', t, r)

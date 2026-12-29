"""audit.py RUNS_DIR. For each `record` session: the plugin's ledger against the bridge's own log of the calls, and the text sent to the model against both.
A session passes when (1) every ledger entry matches a logged call that succeeded, field by field, (2) every logged read, edit, write and shell call that succeeded is in the ledger, except reads without line numbers, (3) no request before the first summary has a record, (4) every request after a summary has one, unless nothing was hidden, and (5) the text sent equals, line by line, the one rebuilt here from the calls whose results the request does not carry (the line with the time used is only checked for its form)."""
import json, pathlib, re, sys
rd = lambda p: [json.loads(l) for l in p.read_text(errors='replace').splitlines() if l.strip()]
size = lambda s: len(s.encode('utf-16-le', 'surrogatepass')) // 2  # JavaScript string length
cut = lambda s, n: s if size(s) <= n else s.encode('utf-16-le', 'surrogatepass')[:2 * n].decode('utf-16-le', 'replace') + ' [cut]'
MAX = 6000
def hidden(entries, results):
    left = {}; out = []
    for r in results: left[r] = left.get(r, 0) + 1
    for e in reversed(entries):
        if left.get(e['call'], 0): left[e['call']] -= 1
        else: out.insert(0, e)
    return out
def section(title, lines, tenths, what):
    if not lines: return []
    room, used, n = MAX * tenths // 10, size(title), 0
    while n < len(lines) and used + size(lines[n]) + 1 <= room: used += size(lines[n]) + 1; n += 1
    return [title, *lines[:n], *([f'({len(lines) - n} more {what} not shown)'] if n < len(lines) else [])]
def spans(rs):
    """Line ranges from the set of lines read."""
    s = sorted({n for a, b in rs for n in range(a, b + 1)}); out = []
    for n in s:
        if out and out[-1][1] == n - 1: out[-1][1] = n
        else: out.append([n, n])
    return ', '.join(f'{a}-{b}' for a, b in out)
def expected(gone):
    one = lambda s: re.sub(r'\s*\n\s*', ' ; ', s).strip(); ch = [e for e in gone if e['tool'] in ('edit', 'write')]; files = list(dict.fromkeys(e['path'] for e in ch))
    n = {p: sum(e['path'] == p for e in ch) for p in files}; last = {e['path']: e['text'] for e in ch}
    rd_ = {}
    for i, e in enumerate(gone):
        if e['tool'] == 'read': rd_.setdefault(e['path'], []).append((i, e['from'], e['to']))
    newest = sorted(rd_, key=lambda p: -rd_[p][-1][0]); lc = {e['path']: i for i, e in enumerate(gone) if e['tool'] in ('edit', 'write')}
    reads = [f"- {p}: lines {spans([x[1:] for x in rd_[p]])}{' (changed after this read)' if lc.get(p, -1) > rd_[p][-1][0] else ''}" for p in newest]
    cmds = [f"- {one(e['command']) or '(empty command)'}{' => ' + e['exit'] if e.get('exit') else ''}{' => ' + one(e['last']) if e.get('last') else ''}" for e in reversed(gone) if e['tool'] == 'shell']
    return '\n'.join([*section('Files changed with edit or write:', [f"- {p}: {n[p]} change{'s' if n[p] > 1 else ''}" for p in files], 2, 'files'),
        *section('Latest changes:', [f'- {p}, new text of the last change:\n{last[p]}' for p in reversed(files) if last[p]], 3, 'changes'),
        *section('Commands run, newest first:', cmds, 3, 'commands'), *section('Files read, newest first:', reads, 2, 'files'), '</session-record>'])
HEAD = re.compile(r'<session-record>\nThe history above was summarized\. [^\n]*\nTime used at the last summary: \d+ of \d+ minutes\.\n')
def session(d):
    bad = []; T = rd(d / 'tools.jsonl'); W = rd(d / 'wire.jsonl'); L = [e for f in sorted((d / 'ledger').glob('*.json')) for e in json.loads(f.read_text())['entries']]
    ok = {f"{x['message']}/{x['call']}": x for x in T if 'error' not in x['result'] and x['tool'] in ('read', 'edit', 'write', 'shell')}
    for e in L:
        x = ok.get(e['key'])
        if x is None: bad.append(('entry without a call', e['key'])); continue
        i, c = x['input'], str(x['result'].get('content') or '')
        if x['tool'] != e['tool'] or (e['tool'] == 'shell' and e['command'] != cut(i['command'], 200)) or (e['tool'] != 'shell' and e['path'] != i['path']): bad.append(('entry differs', e['key']))
        if e['tool'] in ('edit', 'write') and e['text'] != cut(i.get('newString', i.get('content', '')), 600): bad.append(('text differs', e['key']))
        if e['tool'] == 'read':
            n = [int(m) for m in re.findall(r'^\s*(\d+): ?', c, re.M)]
            if [e['from'], e['to']] != [n[0], n[-1]]: bad.append(('lines differ', e['key']))
        m = re.search(r'\(Exit code (-?\d+)\)\s*$', c)
        if e['tool'] == 'shell' and (f'exit {m[1]}' if m else None) != (e.get('exit') if 'stopped' not in e.get('exit', '') else None): bad.append(('exit code differs', e['key']))
        if e['tool'] == 'shell':
            body = [l.strip() for l in re.sub(r'\(?(Exit code:? -?\d+|Command stopped after [\d.]+ seconds)\)?$', '', c.rstrip(), flags=re.I).split('\n') if l.strip()]
            if ('last' in e) != bool(body) or ('last' in e and e['last'] not in [cut(l, 160) for l in body]): bad.append(('output line differs', e['key']))
    have = {e['key'] for e in L}; last = max((w['at'] for w in W), default=0)
    for k, x in ok.items():
        if k not in have and x['at'] * 1000 < last and not (x['tool'] == 'read' and not re.search(r'^\s*\d+: ?', str(x['result'].get('content')), re.M)): bad.append(('call missing', k))
    first = next((i for i, w in enumerate(W) if w['kind'] == 'compaction'), None); recs = 0
    for i, w in enumerate(W):
        if w['kind'] != 'primary': continue
        if first is None or i < first:
            if w['record']: bad.append(('record before a summary', i))
            continue
        done = [e for e in L if (ok[e['key']]['at'] + ok[e['key']]['s']) * 1000 < w['at']] if not bad else []
        gone = hidden(done, w['results'])
        if gone and not w['record']: bad.append(('no record', i)); continue
        recs += bool(w['record'])
        if w['record']:
            m = HEAD.match(w['record'])
            if not m or w['record'][m.end():] != expected(gone): bad.append(('text differs from the calls', i))
    return {'calls': len(ok), 'entries': len(L), 'summaries': sum(w['kind'] == 'compaction' for w in W), 'requests with record': recs, 'faults': bad}
if __name__ == '__main__':
    n = 0
    for d in sorted(pathlib.Path(sys.argv[1]).glob('*/*record')):
        r = session(d); n += bool(r['faults']); print('ok ' if not r['faults'] else 'BAD', d.parent.name, {k: v for k, v in r.items() if k != 'faults'}, r['faults'][:4])
    print('sessions with faults', n)

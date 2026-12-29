"""Runs one OpenCode tool call inside the task container. Usage: rtool.py CALL_ID [B64GZ_PARTS...]; prints one JSON line.
A repeated call id never runs twice: it only reports the state of the first run."""
import base64, gzip, json, os, re, signal, subprocess, sys, time
HOME = '/opt/p3'; ROOT = '/testbed'; CAP = 30000; LINES = 2000
class Fail(Exception): pass
def path(p): return os.path.normpath(os.path.join(ROOT, p or '.'))
def load(p):
    if not os.path.exists(p): raise Fail('File not found: ' + p)
    if os.path.isdir(p): raise Fail('Path is a directory: ' + p)
    b = open(p, 'rb').read()
    if b'\0' in b[:8000]: raise Fail('Cannot read binary file: ' + p)
    return b.decode('utf-8', 'surrogateescape')
def store(p, s):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, 'wb') as f: f.write(s.encode('utf-8', 'surrogateescape'))
def read(i, d):
    p = path(i['path']); off = max(1, int(i.get('offset') or 1)); lim = min(LINES, int(i.get('limit') or LINES))
    if os.path.isdir(p): items = sorted(n + ('/' if os.path.isdir(os.path.join(p, n)) else '') for n in os.listdir(p)); fmt = lambda n, x: x
    else:
        items = load(p).split('\n'); items = items[:-1] if items[-1] == '' else items
        fmt = lambda n, x: '%d: %s' % (n, x.rstrip('\r') if len(x) <= 2000 else x[:2000] + '... (line truncated to 2000 characters)')
    if off > max(1, len(items)): raise Fail('Offset %d is past the end (%d lines)' % (off, len(items)))
    out, size = [], 0
    for n, x in enumerate(items[off - 1:off - 1 + lim], off):
        s = fmt(n, x); size += len(s) + 1
        if out and size > CAP: break
        out.append(s)
    last = off + len(out) - 1
    return '\n'.join(out) + ('\n\n(%d of %d shown. Use offset=%d to continue.)' % (len(out), len(items), last + 1) if last < len(items) else '\n\n(End, %d total)' % len(items))
SAME = {**dict.fromkeys(map(ord, '\u2018\u2019\u201a\u201b'), "'"), **dict.fromkeys(map(ord, '\u201c\u201d\u201e\u201f'), '"'), **dict.fromkeys(map(ord, '\u2010\u2011\u2012\u2013\u2014\u2015\u2212'), '-'), **dict.fromkeys(map(ord, '\u00a0\u2002\u2003\u2009\u202f\u3000'), ' ')}
def edit(i, d):
    p = path(i['path']); s = load(p); a, b = i['oldString'], i['newString']
    if a == b: raise Fail('oldString and newString are identical')
    if a == '': raise Fail('oldString is empty. Use write to create a file.')
    if '\r\n' in s and '\r' not in a + b: a, b = a.replace('\n', '\r\n'), b.replace('\n', '\r\n')
    spans = [(m.start(), m.end()) for m in re.finditer(re.escape(a), s)]
    if not spans: spans = [(m.start(), m.end()) for m in re.finditer(re.escape(a.translate(SAME)), s.translate(SAME))]
    if not spans: spans = [(m.start(), m.end()) for m in re.finditer(r'[ \t]*\r?\n'.join(re.escape(l.rstrip()) for l in a.translate(SAME).split('\n')), s.translate(SAME)) if m.end() > m.start()]
    if not spans: raise Fail('oldString not found in ' + p + '. Read the file and copy the text exactly, without line numbers.')
    if len(spans) > 1 and not i.get('replaceAll'): raise Fail('oldString matches %d locations. Add surrounding context to make it unique, or set replaceAll to true.' % len(spans))
    for x, y in reversed(spans): s = s[:x] + b + s[y:]
    store(p, s); return 'Edited %s (%d replacement%s)' % (p, len(spans), '' if len(spans) == 1 else 's')
def write(i, d):
    p = path(i['path'])
    if os.path.isdir(p): raise Fail('Path is a directory: ' + p)
    new = not os.path.exists(p); store(p, i['content']); return ('Created ' if new else 'Wrote ') + p
def files(base, hidden=False):
    r = subprocess.run(['git', '-C', base, 'ls-files', '-co', '--exclude-standard', '-z'], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) if os.path.isdir(base) else None
    if r and r.returncode == 0 and r.stdout: names = sorted(set(r.stdout.decode('utf-8', 'surrogateescape').split('\0')) - {''})
    else:
        names = []
        for q, ds, fs in os.walk(base):
            ds[:] = sorted(x for x in ds if x != '.git'); names += [os.path.relpath(os.path.join(q, f), base) for f in sorted(fs)]
            if len(names) > 200000: break
    return [n for n in names if (hidden or not any(x.startswith('.') for x in n.split('/'))) and os.path.isfile(os.path.join(base, n))]
def pattern(g):
    def tr(g):
        o, k = '', 0
        while k < len(g):
            c = g[k]
            if g[k:k + 3] == '**/': o += '(?:.*/)?'; k += 3; continue
            if g[k:k + 2] == '**': o += '.*'; k += 2; continue
            if c == '*': o += '[^/]*'
            elif c == '?': o += '[^/]'
            elif c == '[' and ']' in g[k + 1:]: e = g.index(']', k + 1); o += '[' + g[k + 1:e].replace('!', '^', 1).replace('\\', '\\\\') + ']'; k = e
            elif c == '{' and '}' in g[k:]: e = g.index('}', k); o += '(?:' + '|'.join(tr(x) for x in g[k + 1:e].split(',')) + ')'; k = e
            else: o += re.escape(c)
            k += 1
        return o
    return re.compile(tr(g) + r'\Z')
def glob(i, d):
    base = path(i.get('path')); g = i['pattern']; lim = int(i.get('limit') or 100)
    if not os.path.isdir(base): raise Fail('Directory not found: ' + base)
    if g.startswith('/'):
        g = os.path.normpath(g)
        if not g.startswith(base.rstrip('/') + '/'): raise Fail('Use a pattern relative to ' + base + ', or set path.')
        g = g[len(base.rstrip('/')) + 1:]
    rx = pattern(g[2:] if g.startswith('./') else g)
    hit = [os.path.join(base, n) for n in files(base, i.get('hidden')) if rx.match(n)]
    return '\n'.join(hit[:lim]) + ('\n\n(%d of %d shown)' % (lim, len(hit)) if len(hit) > lim else '') if hit else 'No files found'
def grep(i, d):
    base = path(i.get('path')); lim = int(i.get('limit') or 100); t0 = time.time()
    if not os.path.exists(base): raise Fail('Path not found: ' + base)
    try: rx = re.compile(re.escape(i['pattern']) if i.get('literal') else i['pattern'], 0 if i.get('caseSensitive', True) else re.I)
    except re.error as e: raise Fail('Invalid regular expression: %s' % e)
    names = [''] if os.path.isfile(base) else files(base); inc = i.get('include')
    if inc and names != ['']: r = pattern(inc if '/' in inc else '**/' + inc); names = [n for n in names if r.match(n)]
    out, size, more = [], 0, ''
    for n in names:
        p = os.path.join(base, n) if n else base
        try: b = open(p, 'rb').read()
        except OSError: continue
        if b'\0' in b[:8000]: continue
        for k, l in enumerate(b.decode('utf-8', 'replace').split('\n'), 1):
            if rx.search(l):
                s = '%s:%d: %s' % (p, k, l.strip('\r')[:400]); size += len(s) + 1
                if len(out) >= lim or size > CAP: more = '\n\n(More matches exist. Narrow the search with path or include.)'; break
                out.append(s)
        if more: break
        if time.time() - t0 > 15: more = '\n\n(Search stopped after 15 seconds. Narrow it with path or include.)'; break
    return '\n'.join(out) + more if out else 'No matches found' + more
def shell_start(i, d):
    wd = path(i.get('workdir'))
    if not os.path.isdir(wd): raise Fail('Directory not found: ' + wd)
    lim = min(600.0, float(i['timeout']) / 1000 if i.get('timeout') else 120.0)
    with open(d + '/cmd.sh', 'w', encoding='utf-8', errors='surrogateescape') as f: f.write('source /opt/miniconda3/bin/activate testbed\ncd -- "$P3_WD"\nunset P3_WD\n' + i['command'] + '\n')
    env = {k: v for k, v in os.environ.items() if not k.startswith('RUNPOD')}
    env.update(P3_WD=wd, PAGER='cat', GIT_PAGER='cat', TERM='dumb', HOME='/root', PYTHONDONTWRITEBYTECODE='1', DJANGO_TEST_PROCESSES='2')
    if os.fork() == 0:  # the watcher: outlives this request, stops the command at its limit, writes the exit code
        os.setsid(); null = os.open('/dev/null', os.O_RDWR)
        for fd in (0, 1, 2): os.dup2(null, fd)
        t0 = time.time(); late = False
        with open(d + '/out', 'wb') as o: c = subprocess.Popen([HOME + '/netlock', 'bash', d + '/cmd.sh'], stdin=null, stdout=o, stderr=o, env=env, start_new_session=True)
        while c.poll() is None:
            if time.time() - t0 > lim or os.path.getsize(d + '/out') > 200000000: late = True; os.killpg(c.pid, signal.SIGKILL); c.wait(); break
            time.sleep(0.05)
        with open(d + '/rc.tmp', 'w') as f: json.dump([c.returncode, late, lim], f)
        os.rename(d + '/rc.tmp', d + '/rc'); os._exit(0)
def shell_result(d):
    rc, late, lim = json.load(open(d + '/rc'))
    n = os.path.getsize(d + '/out')
    with open(d + '/out', 'rb') as f:
        if n <= CAP: s = f.read().decode('utf-8', 'replace')
        else:
            h = f.read(CAP // 3).decode('utf-8', 'replace'); f.seek(n - 2 * CAP // 3); t = f.read().decode('utf-8', 'replace')
            s = h + '\n\n... (%d bytes omitted; the complete output is in %s/out) ...\n\n' % (n - CAP, d) + t
    s = s.rstrip('\n') or '(no output)'
    return s + ('\n\n(Command stopped after %g seconds)' % lim if late else '\n\n(Exit code %d)' % rc if rc else '')
def main():
    d = HOME + '/calls/' + re.sub(r'\W', '_', sys.argv[1]); os.makedirs(HOME + '/calls', exist_ok=True); done = d + '/result.json'
    try: os.mkdir(d); first = True
    except FileExistsError: first = False
    if first:
        q = json.loads(gzip.decompress(base64.b64decode(''.join(sys.argv[2:])))); i = q['input'] or {}
        try:
            if q['tool'] == 'shell': shell_start(i, d); r = None
            else: r = {'content': {'read': read, 'edit': edit, 'write': write, 'glob': glob, 'grep': grep}[q['tool']](i, d)}
        except Fail as e: r = {'error': str(e)}
        except Exception as e: r = {'error': type(e).__name__ + ': ' + str(e)}
        if r is not None:
            with open(done + '.tmp', 'w') as f: json.dump(r, f)
            os.rename(done + '.tmp', done)
    t0 = time.time()
    while time.time() - t0 < 18:
        if os.path.exists(done): print(open(done).read()); return
        if os.path.exists(d + '/rc'): print(json.dumps({'content': shell_result(d)})); return
        time.sleep(0.05)
    print('{"running": true}')
main()

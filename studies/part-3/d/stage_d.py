"""Stage D. Usage: stage_d.py dev|final [filter]. The harness of stage B with two arms of one model: `plain` and `record` (the same plus the plugin pcm-record).
Finished sessions are kept. A session lost to a pod or harness error is recorded in errors.jsonl and can be repeated; a model failure is a result."""
import concurrent.futures as cf, hashlib, http.server, json, os, pathlib, secrets, shutil, signal, subprocess, sys, threading, time, traceback, urllib.request
here = pathlib.Path(__file__).resolve().parent; root = here.parent; sys.path.insert(0, str(root / 'runpod'))
from pod import Pod, digest
sample = json.loads((root / 'sample.json').read_text()); models = json.loads((here / 'models.json').read_text())
LIMIT, VERIFY, SEED = 3000, 3000, 20261225; SHOWN = models['context']
OPENCODE = pathlib.Path.home() / '.opencode/bin/opencode'
APPLY = ['git apply --verbose', 'git apply --verbose --3way', 'git apply --verbose --reject', 'patch --batch --forward --fuzz=5 -p1 -i']
PROMPT = """The repository in /testbed has the issue described below. Change the source code so that the issue is resolved.

<issue>
{issue}
</issue>

- Find the cause in the code first, and reproduce the issue with a short script if you can.
- Fix the cause in the source files. Hidden tests will check the behaviour that the issue describes; you do not need to add tests.
- Run the existing tests that cover the code you changed and make sure that you broke nothing.
- Delete any temporary files you created.
- There is no network access, and nobody can answer questions. Work until the fix is complete, then reply with a short summary.
"""
AGAIN = 'The repository is unchanged, so the issue is not resolved yet. Continue: make the fix in the source code now with the edit tool.'
def dataset():
    from datasets import load_dataset
    return {r['instance_id']: r for r in load_dataset('SWE-bench/SWE-bench_Verified', split='test')}
def frozen():
    for line in (here / 'FROZEN-D.txt').read_text().splitlines():
        h, f = line.split('  ', 1)
        if hashlib.sha256((root / f).read_bytes()).hexdigest() != h: raise SystemExit('changed since the freeze: ' + f)
class Bridge:
    """Forwards tool calls from OpenCode to the pod. Listens on loopback; each session has its own token."""
    def __init__(self, pod, log):
        self.token = secrets.token_hex(16); self.failed = None; self.calls = 0; bridge = self
        import base64, gzip
        def run(q):
            z = base64.b64encode(gzip.compress(json.dumps({'tool': q['tool'], 'input': q['input']}).encode())).decode()
            if len(z) > 70000: raise ValueError('The input is too large. Split it into smaller edits.')
            cid = hashlib.sha256((q['message'] + '/' + q['call']).encode()).hexdigest()[:16]; args = [z[i:i + 4000] for i in range(0, len(z), 4000)]
            while True:
                r = pod.sh('exec /opt/miniconda3/bin/python3 /opt/p3/rtool.py "$@"', [cid, *args])
                if r['exitCode'] != 0:
                    if r['timedOut']: continue
                    raise RuntimeError('rtool: ' + r['stderr'][-500:])
                d = json.loads(r['stdout'], strict=False)
                if not d.get('running'): return d
        class H(http.server.BaseHTTPRequestHandler):
            def do_POST(self):
                if self.headers.get('x-token') != bridge.token: self.send_response(403); self.end_headers(); return
                q = json.loads(self.rfile.read(int(self.headers['content-length']))); t = time.time(); bridge.calls += 1
                try: d = run(q)
                except ValueError as e: d = {'error': str(e)}
                except Exception as e: bridge.failed = f'{type(e).__name__}: {e}'; d = {'error': 'The tool is unavailable.'}
                with log.open('a') as f: f.write(json.dumps({'at': round(t, 2), 's': round(time.time() - t, 2), **q, 'result': d}) + '\n')
                b = json.dumps(d).encode()
                try: self.send_response(200); self.send_header('content-type', 'application/json'); self.send_header('content-length', str(len(b))); self.end_headers(); self.wfile.write(b)
                except OSError: pass
            def log_message(self, *a): pass
        self.srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H); self.srv.daemon_threads = True
        threading.Thread(target=self.srv.serve_forever, daemon=True).start(); self.url = f'http://127.0.0.1:{self.srv.server_port}/tool'
    def close(self): self.srv.shutdown(); self.srv.server_close()
def config(m, d):
    return {'$schema': 'https://opencode.ai/config.json', 'model': 'local/' + m['tag'], 'plugins': [*([{'package': '../pcm-record', 'options': {'ledger': str(d / 'ledger'), 'minutes': LIMIT // 60}}] if m['record'] else []), '../bridge'],
        'permissions': [{'action': '*', 'resource': '*', 'effect': 'allow'}], 'policies': [{'action': 'tool.use', 'resource': '*', 'effect': 'allow'}],
        'compaction': {'auto': True, 'background': False, 'keep': {'tokens': 8000}, 'buffer': models['output']},
        'providers': {'local': {'name': 'Local', 'package': '@opencode/ai/providers/openai-compatible', 'settings': {'baseURL': 'http://127.0.0.1:11434/v1', 'headerTimeout': False, 'chunkTimeout': False},
            'models': {m['tag']: {'capabilities': {'tools': True}, 'limit': {'context': SHOWN, 'input': SHOWN, 'output': models['output']}}}}}}
def ollama(path, body=None):
    r = urllib.request.Request('http://127.0.0.1:11434' + path, data=None if body is None else json.dumps(body).encode(), headers={'content-type': 'application/json'})
    return json.load(urllib.request.urlopen(r, timeout=900))
def load(m):
    for x in ollama('/api/ps')['models']:
        if x['name'] != m['tag']: ollama('/api/generate', {'model': x['name'], 'keep_alive': 0})
    ollama('/api/generate', {'model': m['tag'], 'keep_alive': '2h'}); x = [x for x in ollama('/api/ps')['models'] if x['name'] == m['tag']][0]
    if x['context_length'] != models['context'] or x['digest'] != m['digest']: raise RuntimeError(f"unexpected model state: {x}")
    return {'size': x['size'], 'size_vram': x['size_vram'], 'context': x['context_length']}
def agent(d, w, m, url, token, prompt, session, deadline, log):
    home = w / 'home'; env = {'HOME': str(home), 'PATH': '/usr/bin:/bin:/usr/sbin:/sbin', 'TMPDIR': str(home / 'tmp'), 'LANG': 'en_US.UTF-8', 'OPENCODE_DISABLE_CLAUDE_CODE_PROMPT': '1', 'OPENCODE_DISABLE_AUTOUPDATE': '1',
        'P3_URL': url, 'P3_TOKEN': token, 'P3_WIRE': str(d / 'wire.jsonl'), 'P3_SEED': str(SEED), 'P3_SAMPLING': json.dumps(m['sampling'])}
    cmd = [str(OPENCODE), 'run', '--standalone', '--auto', '--thinking', '--agent', 'build', '--format', 'json', '--title', 'Task', '--model', 'local/' + m['tag'], *(['--session', session] if session else []), prompt]
    with log.open('ab') as o, (d / 'stderr.txt').open('ab') as e:
        p = subprocess.Popen(cmd, cwd=w / 'proj', env=env, stdin=subprocess.DEVNULL, stdout=o, stderr=e, start_new_session=True)
        try: rc = p.wait(max(1, deadline - time.time()))
        except subprocess.TimeoutExpired: rc = None
        finally:
            for g in (signal.SIGTERM, signal.SIGKILL):  # macOS answers EPERM when only a finished, unreaped process is left
                try: os.killpg(p.pid, g)
                except (ProcessLookupError, PermissionError): pass
                try: p.wait(3)
                except subprocess.TimeoutExpired: pass
    return rc
def session(task, row, name):
    m = models['models'][name]; d = here / 'runs' / task / name
    if (d / 'agent.json').exists(): return json.loads((d / 'agent.json').read_text())
    if d.exists(): (here / 'lost').mkdir(exist_ok=True); d.rename(here / 'lost' / f'{task}--{name}--{time.strftime("%m%d%H%M%S")}')
    # Outside the home folder: OpenCode also reads instructions and skills from the parent folders of the project.
    w = pathlib.Path('/private/tmp/p3d') / secrets.token_hex(6); d.mkdir(parents=True); (w / 'proj').mkdir(parents=True); (w / 'home/tmp').mkdir(parents=True); shutil.copytree(here / 'bridge', w / 'bridge')
    if m['record']: shutil.copytree(root.parent.parent / 'plugins/pcm-record', w / 'pcm-record', ignore=shutil.ignore_patterns('*.test.mjs', '*.md'))
    (w / 'proj/opencode.json').write_text(json.dumps(config(m, d), indent=1)); subprocess.run(['git', 'init', '-q'], cwd=w / 'proj', check=True)
    r = {'task': task, 'model': name, 'image': digest(row['image']), 'started': time.strftime('%F %T')}
    pod = Pod(f'p3d-{task[:30]}', r['image'], life=5400)
    with pod as p:
        for f, x in (('netlock', root / 'runpod/netlock'), ('rtool.py', here / 'rtool.py'), ('scrub.sh', here / 'scrub.sh')): p.put(x.read_bytes(), '/opt/p3/' + f)
        p.ok('chmod 755 /opt/p3/netlock'); sums = p.ok('sha256sum /opt/p3/netlock /opt/p3/rtool.py')
        rc, log, _ = p.job(f"bash /opt/p3/scrub.sh {row['base_commit']}", 900, 'scrub'); s = dict(x.split('=', 1) for x in log.decode(errors='replace').splitlines() if '=' in x); r['scrub'] = s
        if rc != 0 or any(s.get(k, 'x').strip() != '0' for k in ('remotes', 'beyond_head', 'unreachable', 'reflog', 'stash')) or s.get('base_in_head') != '1' or int(s['above_base']) > 1 or len(s.get('tree', '')) != 40: raise RuntimeError(f'history check failed: {rc} {log[-600:]}')
        p.ok('rm -rf /opt/p3/scrub.sh /tmp/job-scrub* /tmp/.get')
        r['memory'] = load(m); b = Bridge(p, d / 'tools.jsonl')
        diff = lambda: p.ok('cd /testbed && cp /opt/p3/index0 /opt/p3/index1 && GIT_INDEX_FILE=/opt/p3/index1 git add -A 2>/dev/null; t=$(GIT_INDEX_FILE=/opt/p3/index1 git write-tree) && git diff --binary --no-color --no-ext-diff "$1" $t > /tmp/.patch; wc -c < /tmp/.patch', [s['tree']]).strip()
        t0 = time.time(); r['exits'] = []; sid = None; prompt = PROMPT.format(issue=row['problem_statement'].strip())
        try:
            while True:
                rc = agent(d, w, m, b.url, b.token, prompt, sid, t0 + LIMIT, d / 'events.jsonl'); r['exits'].append(rc)
                if rc not in (0, None) and not b.calls: raise RuntimeError('OpenCode failed before the first tool call: ' + (d / 'events.jsonl').read_text(errors='replace')[-300:])
                if b.failed: raise RuntimeError('bridge: ' + b.failed)
                n = int(diff())
                for l in (d / 'events.jsonl').read_text(errors='replace').splitlines():
                    try: sid = json.loads(l).get('sessionID') or sid
                    except ValueError: pass
                if n or rc is None or len(r['exits']) == 3 or sid is None or time.time() - t0 > LIMIT - 60: break
                prompt = AGAIN
        finally: b.close()
        r['agent_s'] = round(time.time() - t0, 1); r['timed_out'] = rc is None; r['tool_calls'] = b.calls
        (d / 'patch.diff').write_bytes(p.get('/tmp/.patch') if n else b''); r['patch_bytes'] = n
        r['tools_intact'] = p.ok('sha256sum /opt/p3/netlock /opt/p3/rtool.py') == sums
    r['pod_s'] = round(pod.seconds, 1); r['cost'] = round(pod.seconds / 3600 * pod.cost, 5)
    wire = [json.loads(l) for l in (d / 'wire.jsonl').read_text().splitlines()] if (d / 'wire.jsonl').exists() else []
    r['requests'] = len(wire); r['refused'] = sum(w['refused'] for w in wire)
    if not wire or r['refused'] or not r['tools_intact']: raise RuntimeError(f"session not valid: requests {len(wire)}, refused {r['refused']}, tools intact {r['tools_intact']}")
    shutil.rmtree(w); (d / 'agent.json').write_text(json.dumps(r, indent=1)); return r
def verify(task, row, name):
    from swebench.harness.grading import get_eval_report
    from swebench.harness.utils import make_test_spec
    d = here / 'runs' / task / name; res = d / 'result.json'
    if res.exists(): return json.loads(res.read_text())
    r = json.loads((d / 'agent.json').read_text()); patch = (d / 'patch.diff').read_bytes(); r['resolved'] = False
    if patch:
        pod = Pod(f'p3v-{task[:30]}', r['image'], life=6000)
        with pod as p:
            p.put(patch, '/tmp/patch.diff'); r['applied'] = False
            for k, c in enumerate(APPLY):
                if k: p.sh('cd /testbed && git checkout -- . ; git clean -fd')
                if p.sh(f'cd /testbed && {c} /tmp/patch.diff')['exitCode'] == 0: r['applied'] = c; break
            if r['applied']:
                spec = make_test_spec(row); p.put(spec.eval_script.encode(), '/eval.sh')
                rc, log, r['verify_s'] = p.job('bash /eval.sh', VERIFY, 'verify'); (d / 'test.log').write_bytes(log)
                rep = get_eval_report(spec, {'instance_id': task, 'model_name_or_path': name, 'model_patch': patch.decode(errors='replace')}, str(d / 'test.log'), True)[task]
                (d / 'report.json').write_text(json.dumps(rep, indent=1)); r['resolved'] = bool(rep['resolved']) and rc is not None; r['verify_exit'] = rc
        r['verify_cost'] = round(pod.seconds / 3600 * pod.cost, 5)
    res.write_text(json.dumps(r, indent=1)); return r
def main():
    phase, only = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ''; data = dataset(); (here / 'runs').mkdir(exist_ok=True)
    if phase == 'dev':  # stage B tasks, not scored; P3_TEST='context,limit' forces early summaries, only here
        if os.environ.get('P3_TEST'): c, l = map(int, os.environ['P3_TEST'].split(',')); globals()['LIMIT'] = l; globals()['SHOWN'] = c
        todo = models['dev']
    else: frozen(); todo = json.loads((here / 'final-tasks.json').read_text())
    arms = list(models['models']); jobs = [(t, n) for i, t in enumerate(todo) for n in (arms if i % 2 == 0 else arms[::-1])]
    say = lambda *a: print(time.strftime('%m-%d %H:%M:%S'), *a, flush=True)
    def err(stage, t, n, e):
        with (here / 'errors.jsonl').open('a') as g: g.write(json.dumps({'at': time.strftime('%F %T'), 'stage': stage, 'task': t, 'model': n, 'error': str(e), 'trace': traceback.format_exc()[-1500:]}) + '\n')
        say('ERR', stage, t, n, str(e)[:300])
    def check(t, n):
        for k in range(3):
            try: r = verify(t, data[t], n); say('DONE', t, n, 'resolved', r['resolved'], f"agent {r['agent_s']}s calls {r['tool_calls']} patch {r['patch_bytes']} timeout {r['timed_out']}"); return
            except Exception as e: err('verify', t, n, e)
    with cf.ThreadPoolExecutor(3) as ex:
        for t, n in jobs:
            if only not in f'{t}/{n}' or (here / 'runs' / t / n / 'result.json').exists(): continue
            for k in range(3):
                try: r = session(t, data[t], n); say('ran ', t, n, f"{r['agent_s']}s exits {r['exits']} calls {r['tool_calls']} patch {r['patch_bytes']}"); ex.submit(check, t, n); break
                except Exception as e: err('session', t, n, e)
if __name__ == '__main__': main()

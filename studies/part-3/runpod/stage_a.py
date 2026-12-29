"""Stage A. Usage: stage_a.py V2_REPO_DIR [filter]. Finished runs are kept; a run lost to a pod error is recorded and can be repeated."""
import concurrent.futures as cf, hashlib, json, pathlib, sys, time, traceback
from datasets import load_dataset
from swebench.harness.grading import get_eval_report
from swebench.harness.utils import make_test_spec
from pod import Pod, digest
here = pathlib.Path(__file__).parent; root = here.parent; out = root / 'stage-a'; v2 = pathlib.Path(sys.argv[1]) / 'v2/tasks'
sample = json.loads((root / 'sample.json').read_text()); only = sys.argv[2] if len(sys.argv) > 2 else ''
data = {r['instance_id']: r for r in load_dataset('SWE-bench/SWE-bench_Verified', split='test') if r['instance_id'] in sample['verified_screen']}
LIMIT = 3000
APPLY = ['git apply --verbose', 'git apply --verbose --3way', 'git apply --verbose --reject', 'patch --batch --forward --fuzz=5 -p1 -i']
def probes(p):
    p.put((here / 'netlock').read_bytes(), '/opt/p3/netlock'); p.put((here / 'probe.py').read_bytes(), '/opt/p3/probe.py'); p.ok('chmod 755 /opt/p3/netlock')
    r = {}
    for k, pre in (('control', ''), ('locked', 'env -u RUNPOD_API_KEY /opt/p3/netlock ')):
        rc, log, _ = p.job(f'cd /tmp && {pre}python3 /opt/p3/probe.py', 120, 'probe-' + k)
        l = [x for x in log.decode(errors='replace').splitlines() if x.startswith('PROBE ')]
        r[k] = json.loads(l[0][6:]) if l else {'error': log.decode(errors='replace')[-600:]}
    c, l = r['control'], r['locked']
    r['pass'] = 'local' in c and 'local' in l and c['outside']['tcp'] == c['outside']['git'] == 'REACHED' and c['local'] == l['local'] \
        and 'REACHED' not in [*l['outside'].values(), *l['escape'].values()] and not l['key']
    return r
def leak(p, task):
    fix = task.split('__', 1)[1].split('-v')[0].rsplit('-', 1)[1]; patch = (v2 / task / 'tests/test_patch.patch').read_text().splitlines()
    made = [b[6:] for a, b in zip(patch, patch[1:]) if a == '--- /dev/null' and b.startswith('+++ b/')]
    rc, log, _ = p.job(f'''cd /app 2>/dev/null || cd /testbed
echo "fix=$(git cat-file -t {fix} 2>/dev/null || echo absent)"
echo "reflog=$(git reflog 2>/dev/null | wc -l)"
echo "stash=$(git stash list 2>/dev/null | wc -l)"
echo "beyond_head=$(git rev-list --all --not HEAD --count 2>/dev/null)"
echo "unreachable=$(git fsck --unreachable --no-reflogs 2>/dev/null | grep -c 'unreachable commit')"
''', 900, 'leak')
    r = dict(x.split('=', 1) for x in log.decode(errors='replace').splitlines() if '=' in x)
    r['tests_present'] = sum(p.sh('cd /app 2>/dev/null || cd /testbed; test -e "$1"', [f])['exitCode'] == 0 for f in made); r['tests_created'] = len(made); r['fix_sha'] = fix
    r['pass'] = len(fix) == 40 and r.get('fix') == 'absent' and all(str(r.get(k, 'x')).strip() == '0' for k in ('reflog', 'stash', 'beyond_head', 'unreachable', 'tests_present'))
    return r
def run(kind, task, arm):
    d = out / task / arm; res = d / 'result.json'
    if res.exists(): return json.loads(res.read_text())
    d.mkdir(parents=True, exist_ok=True)
    image = digest(data[task]['image'] if kind == 'verified' else 'ghcr.io/scaleapi/swe-bench_pro-v2:' + task)
    r = {'task': task, 'kind': kind, 'arm': arm, 'image': image}
    pod = Pod(f'p3a-{arm}-{task[:30]}', image, life=6000)
    with pod as p:
        r['ready_s'] = round(p.ready, 1)
        if arm == 'empty' and kind == 'pro': r['leak'] = leak(p, task)
        if kind == 'verified':
            if arm == 'reference':
                p.put(data[task]['patch'].encode(), '/tmp/patch.diff'); r['applied'] = False
                for k, c in enumerate(APPLY):
                    if k: p.sh('cd /testbed && git checkout -- . ; git clean -fd')
                    if p.sh(f'cd /testbed && {c} /tmp/patch.diff')['exitCode'] == 0: r['applied'] = c; break
            spec = make_test_spec(data[task]); p.put(spec.eval_script.encode(), '/eval.sh')
            rc, log, r['verify_s'] = p.job('bash /eval.sh', LIMIT, 'verify'); (d / 'test.log').write_bytes(log)
            rep = get_eval_report(spec, {'instance_id': task, 'model_name_or_path': arm, 'model_patch': data[task]['patch'] if arm == 'reference' else ''}, str(d / 'test.log'), True)[task]
            r['resolved'] = rep['resolved'] and rc is not None; (d / 'report.json').write_text(json.dumps(rep, indent=1))
        else:
            for f in (v2 / task / 'tests').iterdir(): p.put(f.read_bytes(), '/tests/' + f.name)
            if arm == 'reference':
                for f in (v2 / task / 'solution').iterdir(): p.put(f.read_bytes(), '/solution/' + f.name)
                rc, log, _ = p.job('bash /solution/solve.sh', 600, 'solve'); r['applied'] = rc == 0; (d / 'solve.log').write_bytes(log)
            rc, log, r['verify_s'] = p.job('bash /tests/test.sh', LIMIT, 'verify'); (d / 'test.log').write_bytes(log)
            r['resolved'] = rc is not None and p.ok('cat /logs/verifier/reward.txt').strip() == '1'
        r['exit'] = rc; r['timed_out'] = rc is None; r['verify_s'] = round(r['verify_s'], 1)
        if arm == 'empty': r['probe'] = probes(p)
    r['pod_s'] = round(pod.seconds, 1); r['cost'] = round(pod.seconds / 3600 * pod.cost, 5)
    res.write_text(json.dumps(r, indent=1)); return r
def main():
    for line in (root / 'FROZEN.txt').read_text().splitlines():
        h, f = line.split('  ', 1)
        if hashlib.sha256((root / f).read_bytes()).hexdigest() != h: raise SystemExit('changed since the freeze: ' + f)
    jobs = [(k, t, a) for k, ts in (('verified', sample['verified_screen']), ('pro', sample['pro_v2'])) for t in ts for a in ('reference', 'empty') if only in f'{t}/{a}']
    with cf.ThreadPoolExecutor(6) as ex:
        fs = {ex.submit(run, *j): j for j in jobs}
        for f in cf.as_completed(fs):
            k, t, a = fs[f]
            try:
                r = f.result(); print(time.strftime('%H:%M:%S'), 'OK ', a, t[:60], 'resolved', r['resolved'], 'timeout', r['timed_out'], f"verify {r['verify_s']}s pod {r['pod_s']}s", 'probe', r.get('probe', {}).get('pass'), 'leak', r.get('leak', {}).get('pass'), flush=True)
            except Exception as e:
                with (out / 'errors.jsonl').open('a') as g: g.write(json.dumps({'at': time.strftime('%F %T'), 'task': t, 'arm': a, 'error': str(e), 'trace': traceback.format_exc()[-1500:]}) + '\n')
                print(time.strftime('%H:%M:%S'), 'ERR', a, t[:60], str(e)[:300], flush=True)
if __name__ == '__main__': out.mkdir(exist_ok=True); main()

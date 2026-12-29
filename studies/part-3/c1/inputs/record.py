"""Usage: record.py [task filter]. One pod per task: run the existing tests on every variant, fetch the records."""
import concurrent.futures as cf, hashlib, json, pathlib, sys, time, traceback, warnings
warnings.simplefilter('ignore'); I = pathlib.Path(__file__).parent; sys.path[:0] = [str(I), str(I.parent.parent / 'runpod')]
from build import variants, PROOFS; from config import TESTS; from pod import Pod, digest
out = I / 'runs'; LIMIT = 1500
def run(task):
    d = out / task; d.mkdir(parents=True, exist_ok=True)
    if (d / 'info.json').exists(): return json.loads((d / 'info.json').read_text())
    v = variants(task); image = digest('swebench/sweb.eval.x86_64.' + task.replace('__', '_1776_').lower() + ':latest')
    info = {'task': task, 'image': image, 'test': TESTS[task], 'runs': {}}
    pod = Pod('p3c1-' + task[:30], image, life=6 * 3600, vcpu=2)
    with pod as p:
        p.put((I / 'p3rec.py').read_bytes(), '/p3/p3rec.py')
        info['head'] = p.ok('cd /testbed && git rev-parse HEAD').strip()
        for name, files in v.items():
            for f, s in files.items(): p.put(s.encode(), f'/tmp/v/{name}/{f}')
        # The files under src must be those of the image.
        src = I.parent / 'src' / task / 'old'
        for f in v['old']:
            if hashlib.sha256((src / f).read_bytes()).hexdigest() != p.ok('sha256sum "$1"', ['/testbed/' + f]).split()[0]: raise SystemExit(f'{task}: {f} differs from the image')
        for name in v:
            rc, log, sec = p.job(f'unset RUNPOD_API_KEY; source /opt/miniconda3/bin/activate testbed; cp -r /tmp/v/{name}/. /testbed/; rm -f /p3/out.json; export PYTHONPATH=/p3 PYTHONHASHSEED=0 PYTHONDONTWRITEBYTECODE=1; {TESTS[task]}', LIMIT, 'v-' + name.replace('.', '-'))
            (d / f'{name}.log').write_bytes(log[-200000:]); info['runs'][name] = {'rc': rc, 's': round(sec)}
            if p.sh('test -s /p3/out.json')['exitCode'] == 0: (d / f'{name}.json').write_bytes(p.get('/p3/out.json'))
            else: info['runs'][name]['missing'] = True
    info['pod_s'] = round(pod.seconds); info['cost'] = round(pod.seconds / 3600 * pod.cost, 4)
    (d / 'info.json').write_text(json.dumps(info, indent=1)); return info
if __name__ == '__main__':
    only = sys.argv[1:]; tasks = [t for t in TESTS if not only or any(o in t for o in only)]
    with cf.ThreadPoolExecutor(6) as ex:
        fs = {ex.submit(run, t): t for t in tasks}
        for f in cf.as_completed(fs):
            try: r = f.result(); print(time.strftime('%T'), 'OK ', fs[f], r['runs'], r['pod_s'], 's $', r['cost'], flush=True)
            except BaseException as e: print(time.strftime('%T'), 'ERR', fs[f], str(e)[:300], traceback.format_exc()[-300:], flush=True)

"""Memory and speed of each model at several context lengths, with a prompt that fills most of the context."""
import json, subprocess, sys, time, urllib.request
def o(p, b=None):
    r = urllib.request.Request('http://127.0.0.1:11434' + p, data=None if b is None else json.dumps(b).encode()); return json.load(urllib.request.urlopen(r, timeout=1500))
import pathlib
src = pathlib.Path(json.__file__).parent.parent
text = ''.join((src / f).read_text() for f in ('argparse.py', 'inspect.py', 'typing.py', 'ast.py', 'subprocess.py', 'tarfile.py', 'pathlib/__init__.py', 'doctest.py', 'zipfile/__init__.py') if (src / f).exists())
swap = lambda: subprocess.run(['sysctl', '-n', 'vm.swapusage'], capture_output=True, text=True).stdout.split()[5]
free = lambda: subprocess.run(['memory_pressure'], capture_output=True, text=True).stdout.strip().split()[-1]
for m in sys.argv[2:]:
    for ctx in map(int, sys.argv[1].split(',')):
        for x in o('/api/ps')['models']: o('/api/generate', {'model': x['name'], 'keep_alive': 0})
        time.sleep(3); s0 = swap()
        try:
            r = o('/api/generate', {'model': m, 'prompt': text[:int(ctx * 2.9)] + '\n\nSummarize this code.', 'stream': False, 'options': {'num_ctx': ctx, 'num_predict': 200, 'seed': 1}})
            p = [x for x in o('/api/ps')['models'] if x['name'] == m][0]
            print(json.dumps({'model': m, 'ctx': ctx, 'got_ctx': p['context_length'], 'size_gb': round(p['size'] / 1e9, 1), 'vram_gb': round(p['size_vram'] / 1e9, 1), 'prompt': r.get('prompt_eval_count'), 'prompt_tps': round(r['prompt_eval_count'] / (r['prompt_eval_duration'] / 1e9)), 'gen_tps': round(r['eval_count'] / (r['eval_duration'] / 1e9), 1), 'free_after': free(), 'swap': [s0, swap()]}), flush=True)
        except Exception as e: print(json.dumps({'model': m, 'ctx': ctx, 'error': str(e)[:200]}), flush=True)

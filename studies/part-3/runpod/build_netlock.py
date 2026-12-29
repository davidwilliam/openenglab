import hashlib, pathlib
from pod import Pod, digest
here = pathlib.Path(__file__).parent
with Pod('p3-build', digest('swebench/sweb.eval.x86_64.django_1776_django-11179:latest'), life=900) as p:
    p.put((here / 'netlock.c').read_bytes(), '/opt/p3/netlock.c'); p.put((here / 'probe.py').read_bytes(), '/opt/p3/probe.py')
    print(p.ok('cd /opt/p3 && gcc --version | head -1 && gcc -O2 -static -s -o netlock netlock.c && ls -l netlock'))
    b = p.get('/opt/p3/netlock'); (here / 'netlock').write_bytes(b); print(len(b), hashlib.sha256(b).hexdigest(), 'ready after', round(p.ready), 's')
    for pre in ('', 'env -u RUNPOD_API_KEY ./netlock '): print(p.ok(f'cd /opt/p3 && {pre}python3 probe.py'))

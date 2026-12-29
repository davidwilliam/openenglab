"""Minimal Runpod client: pods that delete themselves, commands, file transfer."""
import base64, datetime, gzip, hashlib, json, pathlib, re, shlex, time, urllib.error, urllib.request
API = 'https://api.runpod.io/v2'
ENV = pathlib.Path(__file__).resolve().parents[3] / '.env'
def _key():
    for l in ENV.read_text().splitlines():
        if l.startswith('RUNPOD_API_KEY='): return l.split('=', 1)[1].strip().strip('"\'')
    raise SystemExit('RUNPOD_API_KEY missing')
class ApiError(Exception): pass
def call(method, path, body=None, tries=40, retry=(409, 429, 500, 502, 503, 504)):
    for k in range(tries):
        req = urllib.request.Request(API + path, method=method, data=None if body is None else json.dumps(body).encode(),
            headers={'Authorization': 'Bearer ' + _key(), 'Content-Type': 'application/json', 'User-Agent': 'curl/8'})
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                d = r.read(); return json.loads(d, strict=False) if d else None
        except urllib.error.HTTPError as e:
            msg = e.read().decode(errors='replace')[:400]
            if e.code == 400 and 'no longer any instances' in msg: time.sleep(30); continue  # no capacity right now
            if e.code not in retry: raise ApiError(f'{method} {path}: {e.code} {msg}')
            time.sleep(min(int(e.headers.get('Retry-After') or 5), 30))
        except (urllib.error.URLError, TimeoutError, ConnectionError) as e:
            msg = str(e); time.sleep(5)
    raise ApiError(f'{method} {path}: gave up: {msg}')
def digest(image):
    """Return image pinned to its current registry digest."""
    name, tag = image.rsplit(':', 1) if ':' in image.split('/')[-1] else (image, 'latest')
    if name.startswith('ghcr.io/'):
        repo = name[8:]; tok = f'https://ghcr.io/token?scope=repository:{repo}:pull'; reg = 'https://ghcr.io'
    else:
        repo = name; tok = f'https://auth.docker.io/token?service=registry.docker.io&scope=repository:{repo}:pull'; reg = 'https://registry-1.docker.io'
    t = json.load(urllib.request.urlopen(tok, timeout=30)); t = t.get('token') or t['access_token']
    r = urllib.request.Request(f'{reg}/v2/{repo}/manifests/{tag}', method='HEAD', headers={'Authorization': 'Bearer ' + t, 'Accept':
        'application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.docker.distribution.manifest.v2+json, application/vnd.oci.image.manifest.v1+json'})
    return f"{name}@{urllib.request.urlopen(r, timeout=30).headers['Docker-Content-Digest']}"
class Pod:
    """The container is `sleep LIFE`; the pod terminates when it exits, so a crash here cannot leave it running."""
    def __init__(self, name, image, life=4200, vcpu=2, disk=20):
        self.name, self.image, self.life, self.vcpu, self.disk, self.id = name, image, life, vcpu, disk, None
    def __enter__(self):
        stop = (datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(seconds=self.life + 1800)).strftime('%Y-%m-%dT%H:%M:%SZ')
        self.t0 = time.time()
        d = call('POST', '/pods', {'name': self.name, 'image': self.image, 'cpu': {'id': 'cpu3g', 'vcpuCount': self.vcpu}, 'disk': self.disk,
            'entrypoint': ['sleep'], 'cmd': [str(self.life)], 'stopAt': stop, 'restarts': {'policy': 'NEVER', 'terminateOnExit': True}}, tries=30, retry=(429, 503))
        self.id, self.cost = d['id'], d['cost']
        try:
            while True:
                try:
                    if self.sh('true')['exitCode'] == 0: break
                except ApiError:
                    if time.time() - self.t0 > 1500: raise
                if time.time() - self.t0 > 1500: raise ApiError('pod did not start')
                time.sleep(3)
        except BaseException: self.__exit__(); raise
        self.ready = time.time() - self.t0
        return self
    def __exit__(self, *_):
        if self.id: call('DELETE', f'/pods/{self.id}', retry=(429, 500, 502, 503, 504))
        self.seconds = time.time() - self.t0
    def sh(self, cmd, args=(), timeout=25):
        return call('POST', f'/pods/{self.id}/exec', {'command': ['sh', '-c', cmd, '_', *args], 'timeoutSeconds': timeout})
    def ok(self, cmd, args=()):
        r = self.sh(cmd, args)
        if r['exitCode'] != 0: raise ApiError(f"{cmd[:80]}: exit {r['exitCode']} timeout {r['timedOut']} {r['stderr'][:300]}")
        return r['stdout']
    def put(self, data, dst):
        z = base64.b64encode(gzip.compress(data, mtime=0)).decode(); q = shlex.quote(dst)
        self.ok(f'mkdir -p "$(dirname {q})"')
        parts = [z[i:i + 4000] for i in range(0, len(z), 4000)]
        # Each batch is written to its own numbered file, so a repeated call is harmless.
        n = 0
        for n, i in enumerate(range(0, len(parts), 20)): self.ok(f'printf %s "$@" > {q}.part{n:05d}', parts[i:i + 20])
        self.ok(f'cat {q}.part* | base64 -d | gunzip > {q} && rm -f {q}.part*')
        got = self.ok(f'sha256sum {q}').split()[0]
        if got != hashlib.sha256(data).hexdigest(): raise ApiError('checksum mismatch: ' + dst)
    def get(self, src):
        q = shlex.quote(src); n = int(self.ok(f'gzip -nc {q} | base64 -w0 > /tmp/.get; wc -c < /tmp/.get')); out = ''
        while len(out) < n: out += self.ok(f'tail -c +{len(out) + 1} /tmp/.get | head -c 700000')
        return gzip.decompress(base64.b64decode(out))
    def job(self, cmd, limit, tag):
        """Run a long command detached, combined output to a file; return (exit code or None on timeout, output, seconds)."""
        d = f'/tmp/job-{tag}'; t = time.time()
        self.put(cmd.encode(), d + '.sh')
        self.ok(f"[ -e {d}.started ] || {{ : > {d}.started; nohup setsid sh -c 'timeout -k 10 {limit} bash {d}.sh > {d}.log 2>&1 < /dev/null; echo $? > {d}.tmp; mv {d}.tmp {d}.rc' > /dev/null 2>&1 & }}")
        while time.time() - t < limit + 120:
            r = self.sh(f'cat {d}.rc')
            if r['exitCode'] == 0:
                rc = int(r['stdout']); return (None if rc in (124, 137) else rc), self.get(d + '.log'), time.time() - t
            time.sleep(5)
        return None, self.get(d + '.log'), time.time() - t

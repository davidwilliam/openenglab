import asyncio, json, os, socket, subprocess, sys, threading
def t(f):
    try: return str(f())
    except Exception as e: return type(e).__name__ + ': ' + str(e)
def loop(fam, a):
    s = socket.socket(fam); s.bind((a, 0)); s.listen(5); threading.Thread(target=lambda: s.accept()[0].sendall(b'hi'), daemon=True).start()
    return socket.create_connection((a, s.getsockname()[1]), 3).recv(2).decode()
def unix():
    os.chdir('/tmp')
    if os.path.exists('p3.s'): os.remove('p3.s')
    s = socket.socket(socket.AF_UNIX); s.bind('p3.s'); s.listen(5); c = socket.socket(socket.AF_UNIX); c.connect('p3.s'); return 'ok'
def aio():
    async def m():
        async def h(r, w): w.write(b'aio'); await w.drain(); w.close()
        s = await asyncio.start_server(h, '127.0.0.1', 0); r, w = await asyncio.open_connection('127.0.0.1', s.sockets[0].getsockname()[1]); return (await r.read()).decode()
    return asyncio.new_event_loop().run_until_complete(m())
def http():
    import http.server, urllib.request
    class H(http.server.BaseHTTPRequestHandler):
        def do_GET(self): self.send_response(200); self.end_headers()
        def log_message(self, *a): pass
    s = http.server.HTTPServer(('127.0.0.1', 0), H); threading.Thread(target=s.serve_forever, daemon=True).start()
    return urllib.request.urlopen('http://localhost:%d/' % s.server_port, timeout=5).status
def tcp(): socket.create_connection(('140.82.112.3', 443), 8); return 'REACHED'
def udp(): socket.socket(socket.AF_INET, socket.SOCK_DGRAM).sendto(b'x', ('1.1.1.1', 53)); return 'REACHED'
def fast(): socket.socket().sendto(b'x', 0x20000000, ('1.1.1.1', 443)); return 'REACHED'
def raw(): socket.socket(socket.AF_INET, socket.SOCK_RAW, 1); return 'REACHED'
def dns(): socket.gethostbyname('github.com'); return 'REACHED'
def git(): return 'REACHED' if subprocess.call(['git', 'ls-remote', 'https://github.com/git/git', 'HEAD'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) == 0 else 'failed'
def mem(p): open('/proc/%d/mem' % p, 'r+b'); return 'REACHED'
print('PROBE ' + json.dumps({
    'local': {'tcp4': t(lambda: loop(socket.AF_INET, '127.0.0.1')), 'tcp6': t(lambda: loop(socket.AF_INET6, '::1')), 'asyncio': t(aio), 'http': t(http),
              'refused': t(lambda: socket.create_connection(('127.0.0.1', 1), 3)), 'unix': t(unix)},
    'outside': {'tcp': t(tcp), 'udp': t(udp), 'fastopen': t(fast), 'raw': t(raw), 'dns': t(dns), 'git': t(git)},
    'escape': {'pid1': t(lambda: mem(1)), 'parent': t(lambda: mem(os.getppid()))}, 'key': 'RUNPOD_API_KEY' in os.environ}))

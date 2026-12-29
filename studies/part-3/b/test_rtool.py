import pathlib, tempfile, subprocess
src = (pathlib.Path(__file__).parent / 'rtool.py').read_text().rsplit('\nmain()\n', 1)[0]; M = {}; exec(src, M)
t = pathlib.Path(tempfile.mkdtemp()).resolve(); M['ROOT'] = str(t); f = t / 'a.py'
def fails(fn, i, part):
    try: fn(i, None)
    except M['Fail'] as e: assert part in str(e), e
    else: raise AssertionError('no failure: ' + part)
E, R, G, P = M['edit'], M['read'], M['grep'], M['glob']; ed = lambda a, b, **k: E({'path': 'a.py', 'oldString': a, 'newString': b, **k}, None)
f.write_text('x = 1\nx = 1\n'); fails(E, {'path': 'a.py', 'oldString': 'x = 1', 'newString': 'y'}, '2 locations'); ed('x = 1', r'y = "\1\n"', replaceAll=True); assert f.read_text() == 'y = "\\1\\n"\n' * 2
f.write_text('a \nb\nc\n'); ed('a\nb', 'z'); assert f.read_text() == 'z\nc\n'
f.write_text('s = \u201chi\u201d\n'); ed('s = "hi"', 's = 1'); assert f.read_text() == 's = 1\n'
f.write_bytes(b'a\r\nb\r\n'); ed('a\nb', 'c\nd'); assert f.read_bytes() == b'c\r\nd\r\n'
f.write_bytes(b'\xe9 = 1\n'); ed('= 1', '= 2'); assert f.read_bytes() == b'\xe9 = 2\n'
fails(E, {'path': 'a.py', 'oldString': 'nope', 'newString': ''}, 'not found'); fails(E, {'path': 'q.py', 'oldString': 'a', 'newString': ''}, 'File not found'); fails(R, {'path': 'q'}, 'not found')
f.write_text('\n'.join(map(str, range(5000)))); r = R({'path': 'a.py'}, None); assert r.startswith('1: 0\n') and 'offset=2001' in r; assert R({'path': 'a.py', 'offset': 5000}, None).startswith('5000: 4999'); fails(R, {'path': 'a.py', 'offset': 9000}, 'past the end')
f.write_text(''); R({'path': 'a.py'}, None)
M['write']({'path': 'pkg/sub/b.js', 'content': 'let q\n'}, None); (t / 'pkg/c.py').write_text('def foo(): pass\n')
subprocess.run(['git', 'init', '-q', str(t)]); (t / '.gitignore').write_text('ign*\n'); (t / 'ignored.py').write_text('foo')
assert P({'pattern': '**/*.py'}, None).split() == [str(t / 'a.py'), str(t / 'pkg/c.py')]; assert P({'pattern': '*.{js,ts}'}, None) == 'No files found'; assert P({'pattern': '**/*.{js,ts}'}, None) == str(t / 'pkg/sub/b.js'); assert P({'pattern': str(t) + '/pkg/*.py'}, None) == str(t / 'pkg/c.py')
assert G({'pattern': 'foo'}, None) == f"{t}/pkg/c.py:1: def foo(): pass"; assert G({'pattern': 'FOO(', 'literal': True, 'caseSensitive': False, 'include': '*.py'}, None).startswith(str(t)); fails(G, {'pattern': '('}, 'Invalid'); assert G({'pattern': 'def', 'path': 'pkg/c.py'}, None) == f"{t}/pkg/c.py:1: def foo(): pass"
print('ok')

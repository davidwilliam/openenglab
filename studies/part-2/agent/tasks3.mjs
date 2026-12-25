// Study 3 tasks. Each bug is easier to find by running code than by reading it: the code looks
// right, and the failing assertion does not name the cause. `test` is the acceptance test file;
// `fix` lists replacements in src/. File contents are raw strings, so a backslash is literal.
const R = String.raw;
const T = "import test from 'node:test';\nimport assert from 'node:assert/strict';\n";
export const TASKS = {
  // Pilot (exploratory, not part of the study).
  'p3-sum': {
    test: 'tests/sum.test.mjs',
    files: {
      'src/sum.mjs': R`// Sums the values of key=value fields.
export function total(fields) {
  return fields.reduce((a, f) => a + f.split('=')[1], 0);
}
`,
      'tests/sum.test.mjs': T + R`import { total } from '../src/sum.mjs';

test('sums the values', () => assert.equal(total(['a=1', 'b=2']), 3));
`,
    },
    fix: [['src/sum.mjs', "a + f.split('=')[1]", "a + Number(f.split('=')[1])"]],
  },

  ids: {
    test: 'tests/registry.test.mjs',
    files: {
      'src/ids.mjs': R`// An identifier is a lowercase letter followed by lowercase letters, digits or hyphens, and does
// not end with a hyphen.
const ID = /^[a-z][a-z0-9-]*[a-z0-9]$|^[a-z]$/g;

export function isId(s) {
  return ID.test(s);
}
`,
      'src/registry.mjs': R`import { isId } from './ids.mjs';

// Keeps the valid identifiers, in order, without duplicates.
export function register(names) {
  const out = [];
  for (const n of names) if (isId(n) && !out.includes(n)) out.push(n);
  return out;
}
`,
      'tests/registry.test.mjs': T + R`import { register } from '../src/registry.mjs';

test('keeps valid identifiers', () => assert.deepEqual(register(['alpha', 'beta-2', 'gamma']), ['alpha', 'beta-2', 'gamma']));
test('drops invalid identifiers', () => assert.deepEqual(register(['ok', 'Bad', 'end-', '9x', 'x']), ['ok', 'x']));
test('drops duplicates', () => assert.deepEqual(register(['a', 'a', 'b']), ['a', 'b']));
`,
    },
    fix: [['src/ids.mjs', '|^[a-z]$/g;', '|^[a-z]$/;']],
  },

  stats: {
    test: 'tests/stats.test.mjs',
    files: {
      'src/csv.mjs': R`// The cells of one line of comma-separated values, without surrounding spaces.
export const cells = (line) => line.split(',').map((c) => c.trim());
`,
      'src/stats.mjs': R`import { cells } from './csv.mjs';

// Parses a line of comma-separated integers and returns their sum and maximum.
export function summarize(line) {
  const values = cells(line).map(parseInt);
  return { sum: values.reduce((a, b) => a + b, 0), max: Math.max(...values) };
}
`,
      'tests/stats.test.mjs': T + R`import { summarize } from '../src/stats.mjs';

test('one value', () => assert.deepEqual(summarize('42'), { sum: 42, max: 42 }));
test('several values', () => assert.deepEqual(summarize('3, 7, 5'), { sum: 15, max: 7 }));
test('repeated values', () => assert.deepEqual(summarize('10,10,10'), { sum: 30, max: 10 }));
`,
    },
    fix: [['src/stats.mjs', '.map(parseInt)', '.map((c) => parseInt(c, 10))']],
  },

  perms: {
    test: 'tests/access.test.mjs',
    files: {
      'src/perms.mjs': R`export const READ = 1, WRITE = 2, EXEC = 4;

// True when every bit of wanted is set in flags.
export function has(flags, wanted) {
  return flags & wanted == wanted;
}

export const grant = (flags, f) => flags | f;
export const revoke = (flags, f) => flags & ~f;
`,
      'src/access.mjs': R`import { READ, WRITE, EXEC, has } from './perms.mjs';

const NEEDS = { view: READ, edit: READ | WRITE, run: READ | EXEC };

// Whether a user with the given flags may perform the action.
export function may(flags, action) {
  return has(flags, NEEDS[action]);
}
`,
      'tests/access.test.mjs': T + R`import { READ, WRITE, EXEC } from '../src/perms.mjs';
import { may } from '../src/access.mjs';

test('read allows view', () => assert.equal(may(READ, 'view'), true));
test('read alone does not allow edit', () => assert.equal(may(READ, 'edit'), false));
test('read and write allow edit', () => assert.equal(may(READ | WRITE, 'edit'), true));
test('run needs read', () => assert.equal(may(WRITE | EXEC, 'run'), false));
`,
    },
    fix: [['src/perms.mjs', 'return flags & wanted == wanted;', 'return (flags & wanted) === wanted;']],
  },

  unique: {
    test: 'tests/unique.test.mjs',
    files: {
      'src/unique.mjs': R`// Removes repeated values, keeping the first occurrence of each. Values are compared as with ===.
export function unique(values) {
  const seen = {};
  const out = [];
  for (const v of values) {
    if (!seen[v]) { seen[v] = true; out.push(v); }
  }
  return out;
}
`,
      'src/tags.mjs': R`import { unique } from './unique.mjs';

// The tags of a list of posts, each once, in order of first use.
export const tags = (posts) => unique(posts.flatMap((p) => p.tags));
`,
      'tests/unique.test.mjs': T + R`import { unique } from '../src/unique.mjs';
import { tags } from '../src/tags.mjs';

test('numbers', () => assert.deepEqual(unique([1, 2, 1, 3]), [1, 2, 3]));
test('a number and a string are different values', () => assert.deepEqual(unique([1, '1', 2]), [1, '1', 2]));
test('any tag name', () => assert.deepEqual(tags([{ tags: ['js', 'constructor'] }, { tags: ['constructor', 'node'] }]), ['js', 'constructor', 'node']));
`,
    },
    fix: [['src/unique.mjs', 'const seen = {};', 'const seen = new Set();'], ['src/unique.mjs', 'if (!seen[v]) { seen[v] = true; out.push(v); }', 'if (!seen.has(v)) { seen.add(v); out.push(v); }']],
  },

  truncate: {
    test: 'tests/truncate.test.mjs',
    files: {
      'src/truncate.mjs': R`// Shortens text to at most max characters, counting each Unicode code point as one character
// and ending a shortened text with an ellipsis, which counts as one character.
export function truncate(text, max) {
  if (text.length <= max) return text;
  return text.slice(0, max - 1) + '\u2026';
}
`,
      'tests/truncate.test.mjs': T + R`import { truncate } from '../src/truncate.mjs';

test('short text is unchanged', () => assert.equal(truncate('hello', 5), 'hello'));
test('long text gets an ellipsis', () => assert.equal(truncate('hello world', 5), 'hell\u2026'));
test('emoji count as one character', () => assert.equal(truncate('\u{1F600}\u{1F600}\u{1F600}', 3), '\u{1F600}\u{1F600}\u{1F600}'));
test('never splits an emoji', () => assert.equal(truncate('ab\u{1F600}cd', 4), 'ab\u{1F600}\u2026'));
`,
    },
    fix: [['src/truncate.mjs', R`  if (text.length <= max) return text;
  return text.slice(0, max - 1) + '\u2026';`, R`  const chars = Array.from(text);
  if (chars.length <= max) return text;
  return chars.slice(0, max - 1).join('') + '\u2026';`]],
  },

  b64: {
    test: 'tests/b64.test.mjs',
    files: {
      'src/b64.mjs': R`// Encodes a UTF-8 string as base64url: base64 with '-' for '+', '_' for '/', and no '=' padding.
export function encode(text) {
  return Buffer.from(text, 'latin1').toString('base64').replace('+', '-').replace('/', '_').replace(/=+$/, '');
}

export function decode(s) {
  return Buffer.from(s.replace(/-/g, '+').replace(/_/g, '/'), 'base64').toString('utf8');
}
`,
      'src/token.mjs': R`import { encode, decode } from './b64.mjs';

// A token carries a JSON payload in base64url.
export const sign = (payload) => encode(JSON.stringify(payload));
export const read = (token) => JSON.parse(decode(token));
`,
      'tests/b64.test.mjs': T + R`import { encode } from '../src/b64.mjs';
import { sign, read } from '../src/token.mjs';

test('ascii', () => assert.equal(encode('hello'), 'aGVsbG8'));
test('url-safe characters only', () => assert.equal(encode('>>>???>>>???'), 'Pj4-Pz8_Pj4-Pz8_'));
test('round trip with accents', () => assert.deepEqual(read(sign({ name: 'J\u00f6rg', city: 'S\u00e3o Paulo' })), { name: 'J\u00f6rg', city: 'S\u00e3o Paulo' }));
`,
    },
    fix: [['src/b64.mjs', R`Buffer.from(text, 'latin1').toString('base64').replace('+', '-').replace('/', '_')`, R`Buffer.from(text, 'utf8').toString('base64').replace(/\+/g, '-').replace(/\//g, '_')`]],
  },

  merge: {
    test: 'tests/config.test.mjs',
    files: {
      'src/merge.mjs': R`const isObject = (x) => typeof x === 'object';

// Merges plain objects recursively; arrays and other values from b replace those in a.
export function merge(a, b) {
  const out = { ...a };
  for (const [k, v] of Object.entries(b)) out[k] = isObject(v) && isObject(a[k]) ? merge(a[k], v) : v;
  return out;
}
`,
      'src/config.mjs': R`import { merge } from './merge.mjs';

export const defaults = { server: { port: 8080, host: 'localhost' }, plugins: ['log', 'auth'], proxy: { url: 'http://p' } };

// The configuration: the defaults overridden by the user's settings.
export const configure = (user) => merge(defaults, user);
`,
      'tests/config.test.mjs': T + R`import { configure } from '../src/config.mjs';

test('nested values merge', () => assert.deepEqual(configure({ server: { port: 9000 } }).server, { port: 9000, host: 'localhost' }));
test('a list replaces the default list', () => assert.deepEqual(configure({ plugins: ['cache'] }).plugins, ['cache']));
test('null turns a section off', () => assert.equal(configure({ proxy: null }).proxy, null));
`,
    },
    fix: [['src/merge.mjs', "const isObject = (x) => typeof x === 'object';", "const isObject = (x) => x !== null && typeof x === 'object' && !Array.isArray(x);"]],
  },

  ini: {
    test: 'tests/ini.test.mjs',
    files: {
      'src/ini.mjs': R`// Parses INI text: [section] headers, key = value lines, and comments starting with ';' or '#'.
// Section names, keys and values are trimmed. Keys before any section go in the '' section.
export function parse(text) {
  const out = { '': {} };
  let section = '';
  for (const raw of text.split('\n')) {
    const line = raw.trim();
    if (line === '' || line.startsWith(';') || line.startsWith('#')) continue;
    const header = /^\[(.+)\]$/.exec(line);
    if (header) { section = header[1]; out[section] ??= {}; continue; }
    const [key, value] = line.split('=');
    out[section][key.trim()] = value.trim();
  }
  return out;
}
`,
      'tests/ini.test.mjs': T + R`import { parse } from '../src/ini.mjs';

test('sections and keys', () => assert.deepEqual(parse('a = 1\n[db]\nhost = x\n'), { '': { a: '1' }, db: { host: 'x' } }));
test('comments', () => assert.deepEqual(parse('; c\n# d\nk = v\n'), { '': { k: 'v' } }));
test('a value may contain =', () => assert.equal(parse('[auth]\ntoken = YWJjZA==\n').auth.token, 'YWJjZA=='));
test('section names are trimmed', () => assert.deepEqual(parse('[ web ]\nport = 80\n').web, { port: '80' }));
`,
    },
    fix: [['src/ini.mjs', 'section = header[1];', 'section = header[1].trim();'], ['src/ini.mjs', R`    const [key, value] = line.split('=');
    out[section][key.trim()] = value.trim();`, R`    const i = line.indexOf('=');
    out[section][line.slice(0, i).trim()] = line.slice(i + 1).trim();`]],
  },

  save: {
    test: 'tests/save.test.mjs',
    files: {
      'src/store.mjs': R`const delay = (ms) => new Promise((r) => setTimeout(r, ms));

// An in-memory store with an asynchronous put, like a database client.
export class Store {
  constructor() { this.items = []; }
  async put(record) { await delay(5); this.items.push(record); }
}
`,
      'src/save.mjs': R`// Saves every record that has an id, in order, and returns how many were saved.
export async function saveAll(store, records) {
  let saved = 0;
  records.forEach(async (r) => {
    if (r.id === undefined) return;
    await store.put(r);
    saved++;
  });
  return saved;
}
`,
      'tests/save.test.mjs': T + R`import { Store } from '../src/store.mjs';
import { saveAll } from '../src/save.mjs';

test('returns the number saved', async () => assert.equal(await saveAll(new Store(), [{ id: 1 }, {}, { id: 2 }]), 2));
test('every record is stored when it returns', async () => {
  const s = new Store();
  await saveAll(s, [{ id: 1 }, { id: 2 }, { id: 3 }]);
  assert.deepEqual(s.items.map((r) => r.id), [1, 2, 3]);
});
`,
    },
    fix: [['src/save.mjs', R`  records.forEach(async (r) => {
    if (r.id === undefined) return;
    await store.put(r);
    saved++;
  });`, R`  for (const r of records) {
    if (r.id === undefined) continue;
    await store.put(r);
    saved++;
  }`]],
  },

  wrap: {
    test: 'tests/wrap.test.mjs',
    files: {
      'src/wrap.mjs': R`// Wraps text into lines of at most width characters, breaking at single spaces. A word longer
// than width gets a line of its own. There are no empty lines.
export function wrap(text, width) {
  const lines = [];
  let line = '';
  for (const word of text.split(' ')) {
    if (line.length + word.length < width) line += (line ? ' ' : '') + word;
    else { lines.push(line); line = word; }
  }
  lines.push(line);
  return lines;
}
`,
      'tests/wrap.test.mjs': T + R`import { wrap } from '../src/wrap.mjs';

test('breaks at spaces', () => assert.deepEqual(wrap('the quick brown fox', 10), ['the quick', 'brown fox']));
test('a word as wide as the line', () => assert.deepEqual(wrap('hello', 5), ['hello']));
test('a long first word', () => assert.deepEqual(wrap('extraordinary day', 6), ['extraordinary', 'day']));
`,
    },
    fix: [['src/wrap.mjs', "if (line.length + word.length < width) line += (line ? ' ' : '') + word;", "if (line === '' || line.length + 1 + word.length <= width) line += (line ? ' ' : '') + word;"]],
  },
};

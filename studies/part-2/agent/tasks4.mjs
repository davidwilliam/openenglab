// Study 4 tasks. As in study 3, each bug is easier to find by running code than by reading it:
// the code looks right, the bug sits in a helper the failing test does not import, and the
// failing assertion does not name the cause. `test` is the acceptance test file; `fix` lists
// replacements in src/. File contents are raw strings, so a backslash is literal.
const R = String.raw;
const T = "import test from 'node:test';\nimport assert from 'node:assert/strict';\n";
export const TASKS = {
  // Pilot (exploratory, not part of the study).
  'p4-avg': {
    test: 'tests/avg.test.mjs',
    files: {
      'src/avg.mjs': R`// The average of the space-separated numbers of a line.
export function average(line) {
  const values = line.split(' ');
  return values.reduce((a, b) => a + b, 0) / values.length;
}
`,
      'tests/avg.test.mjs': T + R`import { average } from '../src/avg.mjs';

test('averages the values', () => assert.equal(average('2 4'), 3));
`,
    },
    fix: [['src/avg.mjs', 'a + b, 0', 'a + Number(b), 0']],
  },

  top: {
    test: 'tests/top.test.mjs',
    files: {
      'src/scores.mjs': R`// The scores from lowest to highest.
export const ascending = (scores) => [...scores].sort();
`,
      'src/top.mjs': R`import { ascending } from './scores.mjs';

// The n highest scores, highest first.
export function top(scores, n) {
  return ascending(scores).reverse().slice(0, n);
}
`,
      'tests/top.test.mjs': T + R`import { top } from '../src/top.mjs';

test('small scores', () => assert.deepEqual(top([3, 1, 2], 2), [3, 2]));
test('scores of different lengths', () => assert.deepEqual(top([5, 40, 100, 7], 2), [100, 40]));
test('the highest score', () => assert.deepEqual(top([9, 10, 11], 1), [11]));
`,
    },
    fix: [['src/scores.mjs', '.sort();', '.sort((a, b) => a - b);']],
  },

  grid: {
    test: 'tests/board.test.mjs',
    files: {
      'src/matrix.mjs': R`// A matrix of the given size with every cell set to a value.
export function matrix(rows, cols, value) {
  return Array(rows).fill(Array(cols).fill(value));
}
`,
      'src/board.mjs': R`import { matrix } from './matrix.mjs';

// The rows of a board with the given marks, each [row, column, symbol]; empty cells are '.'.
export function board(rows, cols, marks) {
  const b = matrix(rows, cols, '.');
  for (const [r, c, s] of marks) b[r][c] = s;
  return b.map((row) => row.join(''));
}
`,
      'tests/board.test.mjs': T + R`import { board } from '../src/board.mjs';

test('one row', () => assert.deepEqual(board(1, 3, [[0, 1, 'x']]), ['.x.']));
test('two rows', () => assert.deepEqual(board(2, 2, [[0, 0, 'x']]), ['x.', '..']));
test('several marks', () => assert.deepEqual(board(3, 3, [[1, 1, 'o'], [2, 0, 'x']]), ['...', '.o.', 'x..']));
`,
    },
    fix: [['src/matrix.mjs', 'Array(rows).fill(Array(cols).fill(value))', 'Array.from({ length: rows }, () => Array(cols).fill(value))']],
  },

  headers: {
    test: 'tests/headers.test.mjs',
    files: {
      'src/split.mjs': R`// The name and the value of a header line, split at the colon.
export function splitHeader(line) {
  const [name, value] = line.split(':', 2);
  return [name.trim(), value.trim()];
}
`,
      'src/headers.mjs': R`import { splitHeader } from './split.mjs';

// The headers of a list of header lines, with lowercase names.
export function headers(lines) {
  const out = {};
  for (const line of lines) {
    const [name, value] = splitHeader(line);
    out[name.toLowerCase()] = value;
  }
  return out;
}
`,
      'tests/headers.test.mjs': T + R`import { headers } from '../src/headers.mjs';

test('a simple header', () => assert.deepEqual(headers(['Content-Type: text/plain']), { 'content-type': 'text/plain' }));
test('a host with a port', () => assert.deepEqual(headers(['Host: example.com:8080']), { host: 'example.com:8080' }));
test('a location', () => assert.deepEqual(headers(['Location: http://a.test/x', 'X-Id: 7']), { location: 'http://a.test/x', 'x-id': '7' }));
`,
    },
    fix: [['src/split.mjs', "const [name, value] = line.split(':', 2);", "const i = line.indexOf(':');\n  const name = line.slice(0, i), value = line.slice(i + 1);"]],
  },

  missing: {
    test: 'tests/fill.test.mjs',
    files: {
      'src/blank.mjs': R`const BLANK = [null, undefined, NaN, ''];

// Whether a value is missing: null, undefined, NaN or the empty string.
export const isBlank = (v) => BLANK.indexOf(v) !== -1;
`,
      'src/fill.mjs': R`import { isBlank } from './blank.mjs';

// Replaces each missing value with the last value present before it, or with start.
export function fillForward(values, start) {
  let last = start;
  return values.map((v) => (isBlank(v) ? last : (last = v)));
}
`,
      'tests/fill.test.mjs': T + R`import { fillForward } from '../src/fill.mjs';

test('null', () => assert.deepEqual(fillForward([1, null, 3], 0), [1, 1, 3]));
test('NaN', () => assert.deepEqual(fillForward([NaN, 2, NaN], 0), [0, 2, 2]));
test('every kind of missing value', () => assert.deepEqual(fillForward([5, '', undefined, NaN], 0), [5, 5, 5, 5]));
`,
    },
    fix: [['src/blank.mjs', 'BLANK.indexOf(v) !== -1', 'BLANK.includes(v)']],
  },

  calendar: {
    test: 'tests/schedule.test.mjs',
    files: {
      'src/month.mjs': R`// The number of days in a month, with months numbered from 1 (January) to 12.
export function daysIn(year, month) {
  return new Date(year, month - 1, 0).getDate();
}
`,
      'src/schedule.mjs': R`import { daysIn } from './month.mjs';

// The last day of each month of a year, as YYYY-MM-DD.
export function monthEnds(year) {
  return Array.from({ length: 12 }, (_, i) => year + '-' + String(i + 1).padStart(2, '0') + '-' + daysIn(year, i + 1));
}
`,
      'tests/schedule.test.mjs': T + R`import { monthEnds } from '../src/schedule.mjs';

test('January', () => assert.equal(monthEnds(2023)[0], '2023-01-31'));
test('February in a leap year', () => assert.equal(monthEnds(2024)[1], '2024-02-29'));
test('spring', () => assert.deepEqual(monthEnds(2023).slice(2, 6), ['2023-03-31', '2023-04-30', '2023-05-31', '2023-06-30']));
`,
    },
    fix: [['src/month.mjs', 'new Date(year, month - 1, 0)', 'new Date(year, month, 0)']],
  },

  roster: {
    test: 'tests/roster.test.mjs',
    files: {
      'src/order.mjs': R`// Compares two people by age, youngest first.
export const byAge = (a, b) => a.age > b.age;
`,
      'src/roster.mjs': R`import { byAge } from './order.mjs';

// The names of the people, youngest first.
export const roster = (people) => [...people].sort(byAge).map((p) => p.name);
`,
      'tests/roster.test.mjs': T + R`import { roster } from '../src/roster.mjs';

const p = (name, age) => ({ name, age });
test('already in order', () => assert.deepEqual(roster([p('a', 1), p('b', 2), p('c', 3)]), ['a', 'b', 'c']));
test('reversed', () => assert.deepEqual(roster([p('x', 30), p('y', 20), p('z', 10)]), ['z', 'y', 'x']));
test('mixed', () => assert.deepEqual(roster([p('m', 40), p('n', 15), p('o', 33), p('q', 2)]), ['q', 'n', 'o', 'm']));
`,
    },
    fix: [['src/order.mjs', 'a.age > b.age', 'a.age - b.age']],
  },

  edges: {
    test: 'tests/graph.test.mjs',
    files: {
      'src/pairs.mjs': R`// The undirected edge between two nodes, smaller node first.
export const edge = (a, b) => (a < b ? [a, b] : [b, a]);
`,
      'src/graph.mjs': R`import { edge } from './pairs.mjs';

// The number of distinct undirected edges in a list of links.
export function countEdges(links) {
  const seen = new Set();
  for (const [a, b] of links) seen.add(edge(a, b));
  return seen.size;
}
`,
      'tests/graph.test.mjs': T + R`import { countEdges } from '../src/graph.mjs';

test('one link', () => assert.equal(countEdges([[1, 2]]), 1));
test('both directions', () => assert.equal(countEdges([[1, 2], [2, 1]]), 1));
test('repeated links', () => assert.equal(countEdges([[1, 2], [2, 3], [3, 2], [1, 2]]), 2));
`,
    },
    fix: [['src/graph.mjs', 'seen.add(edge(a, b));', "seen.add(edge(a, b).join('-'));"]],
  },

  count: {
    test: 'tests/count.test.mjs',
    files: {
      'src/pattern.mjs': R`// A global regular expression that finds the given text.
export const finder = (text) => new RegExp(text, 'g');
`,
      'src/count.mjs': R`import { finder } from './pattern.mjs';

// The number of times a term occurs in a text.
export const occurrences = (text, term) => (text.match(finder(term)) ?? []).length;
`,
      'tests/count.test.mjs': T + R`import { occurrences } from '../src/count.mjs';

test('a word', () => assert.equal(occurrences('a cat and a cat', 'cat'), 2));
test('a version', () => assert.equal(occurrences('v1.2 v102 v1.2', 'v1.2'), 2));
test('parentheses', () => assert.equal(occurrences('(a) (a) a', '(a)'), 2));
`,
    },
    fix: [['src/pattern.mjs', "new RegExp(text, 'g')", "new RegExp(text.replace(/[.*+?^${}()|[\\]\\\\]/g, '\\\\$&'), 'g')"]],
  },

  columns: {
    test: 'tests/table.test.mjs',
    files: {
      'src/record.mjs': R`// A record of the given fields and values, in the order of the fields.
export function record(names, values) {
  const r = {};
  names.forEach((n, i) => (r[n] = values[i]));
  return r;
}
`,
      'src/table.mjs': R`import { record } from './record.mjs';

// Comma-separated lines: a header with the field names in their given order, then one line per row.
export function csv(names, rows) {
  const records = rows.map((row) => record(names, row));
  const keys = Object.keys(records[0] ?? {});
  return [keys.join(','), ...records.map((r) => keys.map((k) => r[k]).join(','))].join('\n');
}
`,
      'tests/table.test.mjs': T + R`import { csv } from '../src/table.mjs';

test('named fields', () => assert.equal(csv(['name', 'age'], [['a', 3]]), 'name,age\na,3'));
test('years as fields', () => assert.equal(csv(['name', '2024', '2025'], [['a', 1, 2]]), 'name,2024,2025\na,1,2'));
test('numbered fields', () => assert.equal(csv(['id', '10', '9'], [['x', 'p', 'q'], ['y', 'r', 's']]), 'id,10,9\nx,p,q\ny,r,s'));
`,
    },
    fix: [['src/table.mjs', 'const keys = Object.keys(records[0] ?? {});', 'const keys = names;']],
  },

  form: {
    test: 'tests/form.test.mjs',
    files: {
      'src/number.mjs': R`// The number in a field, or null when the field is not a number.
export function parseNumber(s) {
  const n = Number(s);
  return Number.isNaN(n) ? null : n;
}
`,
      'src/form.mjs': R`import { parseNumber } from './number.mjs';

// The quantities of a form; an empty field means no quantity (null).
export const quantities = (fields) => fields.map((f) => parseNumber(f.trim()));
`,
      'tests/form.test.mjs': T + R`import { quantities } from '../src/form.mjs';

test('numbers and text', () => assert.deepEqual(quantities(['3', ' 4 ', 'x']), [3, 4, null]));
test('an empty field', () => assert.deepEqual(quantities(['', '2']), [null, 2]));
test('blank and zero', () => assert.deepEqual(quantities(['  ', '1e3', '0']), [null, 1000, 0]));
`,
    },
    fix: [['src/number.mjs', 'return Number.isNaN(n) ? null : n;', "return s.trim() === '' || Number.isNaN(n) ? null : n;"]],
  },
};

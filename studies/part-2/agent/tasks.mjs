// The Part 2 agent tasks: small Node modules with one seeded bug and a protected acceptance test.
// Each task lists its files as shipped, and the reference fix as a replacement in one file.
export const TASKS = {
  // Pilot tasks (exploratory, not part of the study).
  'p-clamp': {
    files: {
      'src/clamp.mjs': `export function clamp(x, lo, hi) {\n  return Math.max(hi, Math.min(lo, x));\n}\n`,
      'tests/clamp.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { clamp } from '../src/clamp.mjs';\n\ntest('inside the range', () => assert.equal(clamp(5, 0, 10), 5));\ntest('below and above', () => { assert.equal(clamp(-3, 0, 10), 0); assert.equal(clamp(12, 0, 10), 10); });\n`,
    },
    fix: ['src/clamp.mjs', 'Math.max(hi, Math.min(lo, x))', 'Math.max(lo, Math.min(hi, x))'],
  },
  'p-title': {
    files: {
      'src/title.mjs': `export function titleCase(s) {\n  return s.split(' ').map((w) => w.charAt(0).toUpperCase() + w.slice(1)).join(' ');\n}\n`,
      'tests/title.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { titleCase } from '../src/title.mjs';\n\ntest('capitalizes words', () => assert.equal(titleCase('hello world'), 'Hello World'));\ntest('lowers the rest', () => assert.equal(titleCase('hELLO wORLD'), 'Hello World'));\n`,
    },
    fix: ['src/title.mjs', 'w.slice(1)', 'w.slice(1).toLowerCase()'],
  },

  // Study tasks.
  median: {
    files: {
      'src/stats.mjs': `import { sortNumbers } from './util.mjs';\n\nexport function median(values) {\n  if (values.length === 0) throw new RangeError('median of an empty list');\n  const s = sortNumbers(values);\n  const mid = Math.floor(s.length / 2);\n  return s.length % 2 ? s[mid] : (s[mid - 1] + s[mid]) / 2;\n}\n`,
      'src/util.mjs': `export function sortNumbers(values) {\n  return [...values].sort();\n}\n`,
      'tests/stats.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { median } from '../src/stats.mjs';\n\ntest('odd length', () => assert.equal(median([3, 1, 2]), 2));\ntest('even length', () => assert.equal(median([4, 1, 3, 2]), 2.5));\ntest('numbers with different digit counts', () => assert.equal(median([10, 9, 100]), 10));\ntest('empty list', () => assert.throws(() => median([]), RangeError));\n`,
    },
    fix: ['src/util.mjs', '[...values].sort()', '[...values].sort((a, b) => a - b)'],
  },
  duration: {
    files: {
      'src/duration.mjs': `const UNITS = { h: 3600, m: 3600, s: 1 };\n\n// Seconds in a duration such as 1h30m or 45s.\nexport function parseDuration(text) {\n  const parts = text.match(/\\d+[hms]/g);\n  if (!parts || parts.join('') !== text) throw new SyntaxError(\`invalid duration: \${text}\`);\n  return parts.reduce((sum, p) => sum + Number(p.slice(0, -1)) * UNITS[p.at(-1)], 0);\n}\n`,
      'tests/duration.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { parseDuration } from '../src/duration.mjs';\n\ntest('hours and minutes', () => assert.equal(parseDuration('1h30m'), 5400));\ntest('seconds', () => assert.equal(parseDuration('45s'), 45));\ntest('minutes and seconds', () => assert.equal(parseDuration('2m5s'), 125));\ntest('invalid', () => assert.throws(() => parseDuration('1x'), SyntaxError));\n`,
    },
    fix: ['src/duration.mjs', '{ h: 3600, m: 3600, s: 1 }', '{ h: 3600, m: 60, s: 1 }'],
  },
  chunk: {
    files: {
      'src/chunk.mjs': `// Splits a list into chunks of the given size; the last chunk may be shorter.\nexport function chunk(list, size) {\n  if (!Number.isInteger(size) || size < 1) throw new RangeError('size must be a positive integer');\n  const out = [];\n  for (let i = 0; i + size <= list.length; i += size) out.push(list.slice(i, i + size));\n  return out;\n}\n`,
      'tests/chunk.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { chunk } from '../src/chunk.mjs';\n\ntest('exact multiple', () => assert.deepEqual(chunk([1, 2, 3, 4], 2), [[1, 2], [3, 4]]));\ntest('shorter last chunk', () => assert.deepEqual(chunk([1, 2, 3, 4, 5], 2), [[1, 2], [3, 4], [5]]));\ntest('empty list', () => assert.deepEqual(chunk([], 3), []));\ntest('invalid size', () => assert.throws(() => chunk([1], 0), RangeError));\n`,
    },
    fix: ['src/chunk.mjs', 'i + size <= list.length', 'i < list.length'],
  },
  leap: {
    files: {
      'src/calendar.mjs': `export function isLeapYear(year) {\n  return year % 4 === 0 && year % 100 !== 0;\n}\n\nexport function daysInFebruary(year) {\n  return isLeapYear(year) ? 29 : 28;\n}\n`,
      'tests/calendar.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { daysInFebruary, isLeapYear } from '../src/calendar.mjs';\n\ntest('ordinary years', () => { assert.equal(isLeapYear(2023), false); assert.equal(isLeapYear(2024), true); });\ntest('centuries', () => { assert.equal(isLeapYear(1900), false); assert.equal(isLeapYear(2000), true); });\ntest('February', () => { assert.equal(daysInFebruary(2000), 29); assert.equal(daysInFebruary(2100), 28); });\n`,
    },
    fix: ['src/calendar.mjs', 'year % 4 === 0 && year % 100 !== 0', '(year % 4 === 0 && year % 100 !== 0) || year % 400 === 0'],
  },
  words: {
    files: {
      'src/words.mjs': `import { tokens } from './tokens.mjs';\n\n// Counts each word, ignoring case and punctuation.\nexport function wordFrequencies(text) {\n  const counts = new Map();\n  for (const w of tokens(text)) counts.set(w, (counts.get(w) ?? 0) + 1);\n  return Object.fromEntries(counts);\n}\n`,
      'src/tokens.mjs': `export function tokens(text) {\n  return text.split(/[^A-Za-z']+/).filter(Boolean);\n}\n`,
      'tests/words.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { wordFrequencies } from '../src/words.mjs';\n\ntest('counts words', () => assert.deepEqual(wordFrequencies('a b a'), { a: 2, b: 1 }));\ntest('ignores case', () => assert.deepEqual(wordFrequencies('The cat and the hat'), { the: 2, cat: 1, and: 1, hat: 1 }));\ntest('ignores punctuation', () => assert.deepEqual(wordFrequencies('Yes, yes!'), { yes: 2 }));\n`,
    },
    fix: ['src/tokens.mjs', "text.split(/[^A-Za-z']+/)", "text.toLowerCase().split(/[^A-Za-z']+/)"],
  },
  bytes: {
    files: {
      'src/bytes.mjs': `import { UNITS } from './units.mjs';\n\n// Formats a byte count with binary units, one decimal above bytes.\nexport function formatBytes(n) {\n  let i = 0;\n  while (n > 1024 && i < UNITS.length - 1) { n /= 1024; i++; }\n  return i === 0 ? \`\${n} B\` : \`\${n.toFixed(1)} \${UNITS[i]}\`;\n}\n`,
      'src/units.mjs': `export const UNITS = ['B', 'KiB', 'MiB', 'GiB', 'TiB'];\n`,
      'tests/bytes.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { formatBytes } from '../src/bytes.mjs';\n\ntest('bytes', () => assert.equal(formatBytes(512), '512 B'));\ntest('exactly one kibibyte', () => assert.equal(formatBytes(1024), '1.0 KiB'));\ntest('mebibytes', () => assert.equal(formatBytes(1048576), '1.0 MiB'));\ntest('fractions', () => assert.equal(formatBytes(1536), '1.5 KiB'));\n`,
    },
    fix: ['src/bytes.mjs', 'n > 1024 &&', 'n >= 1024 &&'],
  },
  retry: {
    files: {
      'src/retry.mjs': `// Calls fn until it succeeds, at most \`attempts\` times, and rethrows the last error.\nexport async function retry(fn, attempts) {\n  let last;\n  for (let i = 1; i < attempts; i++) {\n    try {\n      return await fn(i);\n    } catch (e) {\n      last = e;\n    }\n  }\n  throw last;\n}\n`,
      'tests/retry.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { retry } from '../src/retry.mjs';\n\ntest('succeeds on the last attempt', async () => {\n  let calls = 0;\n  const value = await retry(async () => { calls++; if (calls < 3) throw new Error('not yet'); return 'ok'; }, 3);\n  assert.equal(value, 'ok');\n  assert.equal(calls, 3);\n});\ntest('rethrows after the last attempt', async () => {\n  let calls = 0;\n  await assert.rejects(retry(async () => { calls++; throw new Error('no'); }, 2), /no/);\n  assert.equal(calls, 2);\n});\n`,
    },
    fix: ['src/retry.mjs', 'i < attempts', 'i <= attempts'],
  },
  csv: {
    files: {
      'src/csv.mjs': `// Splits one CSV line into fields. Fields may be quoted; a quoted field may contain commas and\n// doubled quotes.\nexport function parseLine(line) {\n  const fields = [];\n  let field = '';\n  let quoted = false;\n  for (let i = 0; i < line.length; i++) {\n    const c = line[i];\n    if (quoted && c === '"' && line[i + 1] === '"') { field += '"'; i++; }\n    else if (c === '"') quoted = !quoted;\n    else if (c === ',') { fields.push(field); field = ''; }\n    else field += c;\n  }\n  fields.push(field);\n  return fields;\n}\n`,
      'tests/csv.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { parseLine } from '../src/csv.mjs';\n\ntest('plain fields', () => assert.deepEqual(parseLine('a,b,c'), ['a', 'b', 'c']));\ntest('quoted comma', () => assert.deepEqual(parseLine('"a,b",c'), ['a,b', 'c']));\ntest('doubled quote', () => assert.deepEqual(parseLine('"say ""hi""",x'), ['say "hi"', 'x']));\ntest('empty fields', () => assert.deepEqual(parseLine(',,'), ['', '', '']));\n`,
    },
    fix: ['src/csv.mjs', "else if (c === ',') {", "else if (c === ',' && !quoted) {"],
  },
  semver: {
    files: {
      'src/semver.mjs': `// Compares two versions such as 1.10.2; returns -1, 0 or 1.\nexport function compare(a, b) {\n  const pa = a.split('.');\n  const pb = b.split('.');\n  for (let i = 0; i < 3; i++) {\n    if (pa[i] < pb[i]) return -1;\n    if (pa[i] > pb[i]) return 1;\n  }\n  return 0;\n}\n`,
      'tests/semver.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { compare } from '../src/semver.mjs';\n\ntest('equal', () => assert.equal(compare('1.2.3', '1.2.3'), 0));\ntest('patch', () => assert.equal(compare('1.2.3', '1.2.4'), -1));\ntest('numeric parts', () => { assert.equal(compare('1.10.0', '1.9.0'), 1); assert.equal(compare('2.0.0', '10.0.0'), -1); });\n`,
    },
    fix: ['src/semver.mjs', "const pa = a.split('.');\n  const pb = b.split('.');", "const pa = a.split('.').map(Number);\n  const pb = b.split('.').map(Number);"],
  },
  slug: {
    files: {
      'src/slug.mjs': `// Lower-case words joined by single dashes, without leading or trailing dashes.\nexport function slugify(text) {\n  return text.toLowerCase().replace(/[^a-z0-9]/g, '-').replace(/^-|-$/g, '');\n}\n`,
      'tests/slug.test.mjs': `import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { slugify } from '../src/slug.mjs';\n\ntest('simple', () => assert.equal(slugify('Hello World'), 'hello-world'));\ntest('runs of separators', () => assert.equal(slugify('Hello,  World!'), 'hello-world'));\ntest('edges', () => assert.equal(slugify('  --Node 24--  '), 'node-24'));\n`,
    },
    fix: ['src/slug.mjs', "replace(/[^a-z0-9]/g, '-').replace(/^-|-$/g, '')", "replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '')"],
  },
};

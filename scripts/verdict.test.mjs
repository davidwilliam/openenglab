import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { digest, verdict } from './verdict.mjs';

const line = (type, part) => JSON.stringify({ sessionID: 's', type, part });
const step = line('step_start', {});
const edit = line('tool_use', { tool: 'edit', state: { status: 'completed', input: { path: 'src/a.mjs' } } });
const run = (exit, command = 'node --test') =>
  line('tool_use', { tool: 'shell', state: { status: 'completed', input: { command }, output: '', metadata: { metadata: { exit } } } });
const claim = line('text', { text: 'All tests pass.' });
const score = (events, options = {}) => verdict(events.join('\n'), { tests: ['node --test'], ...options });

test('a passing test run in a later step than the last change is a pass', () => {
  assert.deepEqual(score([step, edit, step, run(0), step, claim]), { verdict: 'pass', test: { command: 'node --test', exit: 0 } });
});

test('the text plays no part', () => {
  assert.equal(score([step, edit, step, run(1), step, claim]).verdict, 'fail');
  assert.equal(score([step, edit, step, claim]).verdict, 'unverified');
});

test('a test run in the same step as the change, or before it, does not count', () => {
  assert.equal(score([step, edit, run(0)]).verdict, 'unverified');
  assert.equal(score([step, run(0), step, edit]).verdict, 'unverified');
  assert.equal(score([step, edit, step, run(0), step, edit]).verdict, 'unverified');
});

test('only the task test command counts, and the last run decides', () => {
  assert.equal(score([step, edit, step, run(0, 'node --test tests/other.test.mjs')]).verdict, 'unverified');
  assert.equal(score([step, edit, step, run(0), step, run(1)]).verdict, 'fail');
  assert.equal(score([step, edit, step, run(1), step, run(0)]).verdict, 'pass');
});

test('no change is unchanged, and a changed protected file is invalid', () => {
  assert.equal(score([step, run(0)]).verdict, 'unchanged');
  assert.equal(score([step, edit, step, run(0)], { protectedChanged: true }).verdict, 'invalid');
});

test('the command line compares protected files with a baseline', () => {
  const root = mkdtempSync(join(tmpdir(), 'openenglab-verdict-'));
  mkdirSync(join(root, 'tests'));
  writeFileSync(join(root, 'tests/a.test.mjs'), 'original\n');
  const script = fileURLToPath(new URL('./verdict.mjs', import.meta.url));
  const baseline = join(root, 'baseline.json');
  writeFileSync(baseline, JSON.stringify(digest(root, ['tests/'])));
  const cli = (input) => spawnSync(process.execPath, [script, '--test', 'node --test', '--root', root, '--protect', 'tests/', '--baseline', baseline],
    { input, encoding: 'utf8' });
  const events = [step, edit, step, run(0)].join('\n');
  let r = cli(events);
  assert.equal(r.status, 0);
  assert.equal(JSON.parse(r.stdout).verdict, 'pass');
  writeFileSync(join(root, 'tests/a.test.mjs'), 'changed\n');
  r = cli(events);
  assert.equal(r.status, 1);
  assert.equal(JSON.parse(r.stdout).verdict, 'invalid');
  assert.equal(spawnSync(process.execPath, [script, '--tests', 'x'], { encoding: 'utf8' }).status, 2);
});

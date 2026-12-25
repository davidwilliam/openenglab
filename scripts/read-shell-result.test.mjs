import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, symlinkSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { readShellResult } from './read-shell-result.mjs';

const command = 'sort versions.tsv';
function sample({ output = 'one\ntwo\n', text = 'No output.', exit = 0, truncated = false, calls = 1 } = {}) {
  const state = { status: 'completed', input: { command }, output, metadata: { metadata: { exit, truncated } } };
  const tool = { type: 'tool_use', part: { tool: 'shell', state } };
  return [
    ...Array(calls).fill(tool),
    { type: 'step_finish', part: { reason: 'tool-calls' } },
    { type: 'text', part: { text } },
    { type: 'step_finish', part: { reason: 'stop' } },
  ].map(event => JSON.stringify({ sessionID: 'example', ...event })).join('\n');
}

test('returns the shell event intact when the reply is wrong', () => {
  assert.deepEqual(readShellResult(command, sample()), {
    command, output: 'one\ntwo\n', exit: 0, replyMatches: false,
  });
});
test('recognizes a verbatim reply including the empty-output convention', () => {
  assert.equal(readShellResult(command, sample({text: '```\none\ntwo\n```'})).replyMatches, true);
  assert.equal(readShellResult(command, sample({text: '```text\none\ntwo\n```'})).replyMatches, true);
  assert.equal(readShellResult(command, sample({text: 'Output:\n```\none\ntwo\n```'})).replyMatches, false);
  assert.equal(readShellResult(command, sample({text: 'one\ntwo'})).replyMatches, true);
  assert.equal(readShellResult(command, sample({output: '(no output, exit code 0)'})).replyMatches, true);
});
test('rejects a different command, an unsuccessful exit and incomplete output', () => {
  assert.throws(() => readShellResult('git diff', sample()), /command/);
  for (const settings of [{exit: 1}, {truncated: true}])
    assert.throws(() => readShellResult(command, sample(settings)), /successful shell/);
});
test('rejects missing or additional calls and tool markup', () => {
  for (const settings of [{calls: 0}, {calls: 2}, {text: 'one\ntwo<tool_call>'}])
    assert.throws(() => readShellResult(command, sample(settings)));
});

test('the command-line reader prints the recorded output and fails on the wrong request', () => {
  const cli = fileURLToPath(new URL('./read-shell-result.mjs', import.meta.url));
  const run = expected => spawnSync(process.execPath, [cli, expected], { input: sample(), encoding: 'utf8' });
  const good = run(command);
  assert.equal(good.status, 0);
  assert.deepEqual(JSON.parse(good.stdout), readShellResult(command, sample()));
  const bad = run('git diff');
  assert.equal(bad.status, 1);
  assert.equal(bad.stdout, '');
  assert.match(bad.stderr, /did not match/);
});

test('the command-line reader also runs when started through a symlink', () => {
  const cli = fileURLToPath(new URL('./read-shell-result.mjs', import.meta.url));
  const dir = mkdtempSync(join(tmpdir(), 'openenglab-link-'));
  try {
    const link = join(dir, 'reader.mjs');
    symlinkSync(cli, link);
    const run = spawnSync(process.execPath, [link, command], { input: sample(), encoding: 'utf8' });
    assert.equal(run.status, 0);
    assert.deepEqual(JSON.parse(run.stdout), readShellResult(command, sample()));
    const empty = spawnSync(process.execPath, [link, command], { input: '', encoding: 'utf8' });
    assert.equal(empty.status, 1);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

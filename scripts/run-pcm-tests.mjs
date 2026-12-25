// A fresh OpenCode session can run only the event checker tests on this copy.
import { spawnSync } from 'node:child_process';
import { cpSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { readShellResult } from './read-shell-result.mjs';

const project = fileURLToPath(new URL('../', import.meta.url));
const command = 'node --test --test-reporter=dot scripts/check-opencode-run.test.mjs';
// Allow time to load the model on a cold start. OPENENGLAB_TIMEOUT_MS overrides the limit.
const timeout = Number(process.env.OPENENGLAB_TIMEOUT_MS) || 300000;
const work = mkdtempSync(join(tmpdir(), 'openenglab-tests-'));
const repo = join(work, 'trial');
console.error('Private trial directory', work);
mkdirSync(repo);
const init = spawnSync('git', ['init', '-q'], { cwd: repo });
if (init.status !== 0) throw Error('Could not initialize the temporary repository.');

for (const name of ['pcm-tools', 'pcm-shell-guidance']) {
  cpSync(join(project, 'plugins', name), join(work, 'openenglab/plugins', name), { recursive: true });
}
for (const name of ['check-opencode-run.mjs', 'check-opencode-run.test.mjs']) {
  cpSync(join(project, 'scripts', name), join(repo, 'scripts', name));
}
cpSync(join(project, 'plugins/pcm-shell-guidance/AGENTS.example.md'), join(repo, 'AGENTS.md'));
const template = join(project, 'plugins/pcm-tools/examples/shell-22.json');
const config = JSON.parse(readFileSync(template, 'utf8'));
config.permissions = [
  { action: '*', resource: '*', effect: 'deny' },
  { action: 'shell', resource: command, effect: 'allow' },
];
config.policies = [
  { action: 'tool.use', resource: '*', effect: 'deny' },
  { action: 'tool.use', resource: 'shell:' + command, effect: 'allow' },
];
writeFileSync(join(repo, 'opencode.json'), JSON.stringify(config, null, 2));
const prompt = ['Use the shell tool to run this exact command once:', '```sh', command, '```'].join('\n');
const run = spawnSync('opencode', [
  'run', '--standalone', '--archived', '--agent', 'build', '--format', 'json',
  '--model', 'ollama/qwen3-coder:30b', '--title', 'PCM shell trial', prompt,
], { cwd: repo, encoding: 'utf8', timeout, maxBuffer: 64 * 1024 * 1024, stdio: ['ignore', 'pipe', 'inherit'] });
writeFileSync(join(work, 'events.jsonl'), run.stdout || '', { mode: 0o600 });
if (run.error) throw run.error;
if (run.status !== 0) throw Error('OpenCode exited unsuccessfully.');
console.log(JSON.stringify(readShellResult(command, run.stdout), null, 2));

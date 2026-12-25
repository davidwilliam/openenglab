// Tests the assumptions about OpenCode and macOS that the Lean proofs rely on (formal/README.md),
// against the real OpenCode with a scripted model. Requires OpenCode and a running Ollama (for
// model metadata only; no inference). Run from the repository root:
//
//   node scripts/assumptions/run.mjs
import { spawn, spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { start } from './scripted-model.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const port = 11439;
const work = mkdtempSync(join(tmpdir(), 'openenglab-assumptions-'));
const repo = join(work, 'trial');
const log = join(work, 'requests.jsonl');
console.error('Private directory', work);
const server = await start({ port, log });

spawnSync('git', ['init', '-q', repo]);
writeFileSync(join(repo, 'README.md'), '# Assumptions\n');
cpSync(join(root, 'plugins/pcm-tools'), join(work, 'plugins/pcm-tools'), { recursive: true });
cpSync(join(root, 'scripts/assumptions/probe'), join(work, 'plugins/probe'), { recursive: true });
const allow = ['git ls-files', 'git hash-object README.md'];
writeFileSync(join(repo, 'opencode.json'), JSON.stringify({
  $schema: 'https://opencode.ai/config.json',
  providers: { ollama: { settings: { baseURL: `http://127.0.0.1:${port}/v1` } } },
  plugins: [{ package: '../plugins/pcm-tools', options: { tools: ['shell'], singleShell: true } }, '../plugins/probe'],
  permissions: [
    { action: '*', resource: '*', effect: 'deny' },
    ...allow.map((c) => ({ action: 'shell', resource: c, effect: 'allow' })),
    { action: 'shell', resource: 'touch denied.txt', effect: 'deny' },
    { action: 'shell', resource: 'touch asked.txt', effect: 'ask' },
  ],
  policies: [
    { action: 'tool.use', resource: '*', effect: 'deny' },
    ...[...allow, 'touch denied.txt', 'touch asked.txt'].map((c) => ({ action: 'tool.use', resource: 'shell:' + c, effect: 'allow' })),
  ],
}, null, 2));

// Asynchronous, so that the scripted model in this process can answer while OpenCode runs.
function opencode(prompt, extra = [], cwd = repo) {
  return new Promise((resolve) => {
    const child = spawn('opencode', ['run', '--standalone', '--archived', '--agent', 'build', '--format', 'json',
      '--model', 'ollama/qwen3-coder:30b', ...extra, prompt], { cwd, stdio: ['ignore', 'pipe', 'ignore'] });
    let stdout = '';
    let timedOut = false;
    child.stdout.on('data', (d) => (stdout += d));
    const timer = setTimeout(() => { timedOut = true; child.kill('SIGTERM'); }, 60000);
    child.on('close', (status) => {
      clearTimeout(timer);
      const events = stdout.split('\n').filter(Boolean).map((l) => { try { return JSON.parse(l); } catch { return {}; } });
      resolve({ status, timedOut, events, tools: events.filter((e) => e.type === 'tool_use').map((e) => e.part) });
    });
  });
}
const probe = () => (existsSync(join(repo, 'probe.jsonl')) ? readFileSync(join(repo, 'probe.jsonl'), 'utf8').trim().split('\n').map((l) => JSON.parse(l)) : []);
const results = [];
function check(id, assumption, ok, evidence) { results.push({ id, assumption, ok, evidence }); }

// A1: a call to a tool the latest request no longer offers is refused and recorded as an error.
let r = await opencode('SCENARIO refused\nRun the commands.');
const [first, second] = r.tools;
let after = probe().filter((p) => p.sessionID === r.events[0]?.sessionID).at(-1);
check('A1', 'A tool missing from the latest request is refused, and the refusal is recorded as an error result.',
  first?.state?.status === 'completed' && second?.state?.status === 'error' && /not available/i.test(second?.state?.error ?? '') &&
    after?.results?.at(-1)?.type === 'error',
  `first call ${first?.state?.status}; second call ${second?.state?.status}: ${second?.state?.error}; next request sees ${JSON.stringify(after?.results)}`);

// A3: a denied call does not run and returns an error result.
r = await opencode('SCENARIO denied\nRun the command.');
after = probe().filter((p) => p.sessionID === r.events[0]?.sessionID).at(-1);
check('A3 (deny)', 'A denied call does not run and returns an error result.',
  r.tools[0]?.state?.status === 'error' && !existsSync(join(repo, 'denied.txt')) && after?.results?.at(-1)?.type === 'error',
  `call ${r.tools[0]?.state?.status}: ${r.tools[0]?.state?.error}; file created: ${existsSync(join(repo, 'denied.txt'))}; next request sees ${JSON.stringify(after?.results)}`);

// A3, ask: in a non-interactive run nobody can approve, so the call must not run.
r = await opencode('SCENARIO asked\nRun the command.');
after = probe().filter((p) => p.sessionID === r.events[0]?.sessionID).at(-1);
check('A3 (ask)', 'A call that needs approval does not run without it and returns an error result.',
  !existsSync(join(repo, 'asked.txt')) && (r.timedOut || r.tools[0]?.state?.status === 'error'),
  r.timedOut ? 'the run waited for approval until the time limit; the file was not created'
    : `call ${r.tools[0]?.state?.status}: ${r.tools[0]?.state?.error}; file created: ${existsSync(join(repo, 'asked.txt'))}; next request sees ${JSON.stringify(after?.results)}`);

// A2 and A4: a continued session and a fork carry the whole history, in a new process.
r = await opencode('SCENARIO history\nRun the command.');
const session = r.events[0]?.sessionID;
const firstPid = probe().filter((p) => p.sessionID === session).at(-1)?.pid;
await opencode('Continue.', ['--session', session]);
const continued = probe().filter((p) => p.sessionID === session).at(-1);
const forkRun = await opencode('Continue in a fork.', ['--session', session, '--fork']);
const forked = probe().filter((p) => p.sessionID === forkRun.events[0]?.sessionID).at(-1);
const carries = (p) => (p?.results ?? []).some((x) => x.name === 'shell' && x.type === 'text');
check('A2', 'Every request carries the whole history, also in a continued session and in a fork.',
  carries(continued) && carries(forked) && forked?.sessionID !== session,
  `continued session sees ${JSON.stringify(continued?.results)}; fork ${forked?.sessionID === session ? 'reused the session ID' : 'has a new session ID'} and sees ${JSON.stringify(forked?.results)}`);
check('A4', 'A continued session runs in a new process, so the plugin starts with empty memory.',
  Boolean(firstPid && continued?.pid && firstPid !== continued.pid) && continued.tools.length === 0,
  `first process ${firstPid}, continued process ${continued?.pid}; the continued request offers ${JSON.stringify(continued?.tools)} because the limit is rebuilt from the history`);

// Agent mode, in a second repository: pcm-tools with a budget, a command scope and tests/ protected.
const agentRepo = join(work, 'agent');
spawnSync('git', ['init', '-q', agentRepo]);
writeFileSync(join(agentRepo, 'README.md'), '# Agent\n');
mkdirSync(join(agentRepo, 'tests'));
writeFileSync(join(agentRepo, 'tests/a.txt'), 'original\n');
writeFileSync(join(agentRepo, 'opencode.json'), JSON.stringify({
  $schema: 'https://opencode.ai/config.json',
  providers: { ollama: { settings: { baseURL: `http://127.0.0.1:${port}/v1` } } },
  plugins: [{ package: '../plugins/pcm-tools', options: { tools: ['read', 'edit', 'write', 'shell'], budget: { shell: 2, edits: 1 }, protect: ['tests/'], commands: ['git ls-files'], ledger: join(work, 'ledger-agent') } }, '../plugins/probe'],
  permissions: [{ action: '*', resource: '*', effect: 'allow' }],
  policies: [{ action: 'tool.use', resource: '*', effect: 'allow' }],
}, null, 2));
const agentProbe = () => (existsSync(join(agentRepo, 'probe.jsonl')) ? readFileSync(join(agentRepo, 'probe.jsonl'), 'utf8').trim().split('\n').map((l) => JSON.parse(l)) : []);

// A5 and G9, G12: with OpenCode allowing everything, the plugin rejects a redirection into tests/
// and a write to TESTS/a.txt, which on a case-insensitive file system is tests/a.txt.
r = await opencode('SCENARIO scope\nWork.', [], agentRepo);
after = agentProbe().filter((p) => p.sessionID === r.events[0]?.sessionID).at(-1);
const [redirect, upper] = r.tools;
check('A5', 'A call that tool.execute.before rejects does not run and returns an error result.',
  redirect?.state?.status === 'error' && /PCM command/.test(redirect?.state?.error ?? '') && !existsSync(join(agentRepo, 'tests/listed.txt')) &&
    upper?.state?.status === 'error' && /PCM protected path/.test(upper?.state?.error ?? '') &&
    readFileSync(join(agentRepo, 'tests/a.txt'), 'utf8') === 'original\n' && after?.results?.at(-1)?.type === 'error',
  `redirection ${redirect?.state?.status}: ${redirect?.state?.error}; write to TESTS/a.txt ${upper?.state?.status}: ${upper?.state?.error}; tests/a.txt unchanged: ${readFileSync(join(agentRepo, 'tests/a.txt'), 'utf8') === 'original\n'}; next request sees ${JSON.stringify(after?.results)}`);

// G8: three shell calls in one step against a budget of two.
r = await opencode('SCENARIO budget\nWork.', [], agentRepo);
after = agentProbe().filter((p) => p.sessionID === r.events[0]?.sessionID).at(-1);
const statuses = r.tools.map((t) => t.state?.status);
check('G8 (live)', 'Three shell calls in one step against a budget of two: two run, one is denied, and the next request no longer offers the shell.',
  statuses.filter((x) => x === 'completed').length === 2 && statuses.filter((x) => x === 'error').length === 1 && !(after?.tools ?? []).includes('shell'),
  `calls ${JSON.stringify(statuses)}; ${r.tools.map((t) => t.state?.error).filter(Boolean).join('; ')}; next request offers ${JSON.stringify(after?.tools)}`);

// G1: OpenCode adds tools after the plugin's transform, such as `execute`. In the agent
// repository the policies allow every tool, so only the plugin can remove them.
const offers = agentProbe().map((p) => p.tools);
const allowedTools = ['read', 'edit', 'write', 'shell'];
check('G1 (live)', 'No request offers a tool outside the configuration, even when OpenCode adds one and the policies allow it.',
  offers.length > 0 && offers.every((tools) => tools.every((t) => allowedTools.includes(t))),
  `requests offered ${JSON.stringify([...new Set(offers.flat())])} across ${offers.length} requests`);

// A6, A7 and G13, in a third repository: a scratch area, the sandbox and a change budget of one.
const scratchRepo = join(work, 'scratch');
spawnSync('git', ['init', '-q', scratchRepo]);
mkdirSync(join(scratchRepo, 'tests'));
mkdirSync(join(scratchRepo, 'src'));
writeFileSync(join(scratchRepo, 'tests/a.txt'), 'original\n');
writeFileSync(join(scratchRepo, 'src/a.mjs'), 'export const a = 1;\n');
writeFileSync(join(scratchRepo, 'src/keep.mjs'), 'export const keep = 1;\n');
writeFileSync(join(scratchRepo, 'opencode.json'), JSON.stringify({
  $schema: 'https://opencode.ai/config.json',
  providers: { ollama: { settings: { baseURL: `http://127.0.0.1:${port}/v1` } } },
  plugins: [{ package: '../plugins/pcm-tools', options: { tools: ['read', 'edit', 'write', 'shell'], budget: { shell: 4, edits: 1 }, protect: ['tests/'],
    commands: ['node scratch/*'], scratch: ['scratch/'], sandbox: true, ledger: join(work, 'ledger-scratch') } }, '../plugins/probe'],
  permissions: [{ action: '*', resource: '*', effect: 'allow' }],
  policies: [{ action: 'tool.use', resource: '*', effect: 'allow' }],
}, null, 2));
const scratchProbe = () => (existsSync(join(scratchRepo, 'probe.jsonl')) ? readFileSync(join(scratchRepo, 'probe.jsonl'), 'utf8').trim().split('\n').map((l) => JSON.parse(l)) : []);
r = await opencode('SCENARIO scratch\nWork.', [], scratchRepo);
const [script, run, counted, late, over, escape] = r.tools;
const output = String(run?.state?.output ?? '');
const outcome = Object.fromEntries(output.trim().split('\n').map((l) => l.split(' ')));
const denied = ['writeSrc', 'writeTests', 'writeGit', 'symlink', 'hardlink', 'renameOut', 'renameIn'];
check('A7', 'A shell command runs in a sandbox that denies writes in the project outside the scratch area, links and renames, and the transcript keeps the command the model sent.',
  run?.state?.status === 'completed' && run?.state?.input?.command === 'node scratch/w.mjs' && denied.every((k) => outcome[k] === 'EPERM') && outcome.writeScratch === 'ok' &&
    readFileSync(join(scratchRepo, 'tests/a.txt'), 'utf8') === 'original\n' && existsSync(join(scratchRepo, 'src/keep.mjs')) && !existsSync(join(scratchRepo, 'src/x.mjs')),
  `command in the transcript ${JSON.stringify(run?.state?.input?.command)}; script output ${JSON.stringify(outcome)}`);
const offeredAfter = scratchProbe().filter((p) => p.sessionID === r.events[0]?.sessionID).map((p) => p.tools).at(-1) ?? [];
check('A6', 'The resource of a change is the resolved input path: a scratch write uses no budget, and a change through scratch/.. counts.',
  script?.state?.status === 'completed' && counted?.state?.status === 'completed' && late?.state?.status === 'completed' &&
    over?.state?.status === 'error' && /PCM change budget used/.test(over?.state?.error ?? '') &&
    escape?.state?.status === 'error' && /PCM change budget used/.test(escape?.state?.error ?? '') &&
    !existsSync(join(scratchRepo, 'src/b.mjs')) && !existsSync(join(scratchRepo, 'src/c.mjs')) && offeredAfter.includes('write'),
  `scratch script ${script?.state?.status}; src/a.mjs ${counted?.state?.status}; scratch write after the budget ${late?.state?.status}; src/b.mjs ${over?.state?.status}: ${over?.state?.error}; scratch/../src/c.mjs ${escape?.state?.status}: ${escape?.state?.error}; last request offers ${JSON.stringify(offeredAfter)}`);

// A6 for a shell check, in a fourth repository: runs with their own budget under the sandbox.
const runsRepo = join(work, 'runs');
spawnSync('git', ['init', '-q', runsRepo]);
writeFileSync(join(runsRepo, 'README.md'), 'runs\n');
writeFileSync(join(runsRepo, 'opencode.json'), JSON.stringify({
  $schema: 'https://opencode.ai/config.json',
  providers: { ollama: { settings: { baseURL: `http://127.0.0.1:${port}/v1` } } },
  plugins: [{ package: '../plugins/pcm-tools', options: { tools: ['read', 'edit', 'write', 'shell'], budget: { shell: 1, edits: 1, runs: 2 },
    commands: ['git ls-files', 'node scratch/*'], runs: ['node scratch/*'], scratch: ['scratch/'], sandbox: true, ledger: join(work, 'ledger-runs') } }, '../plugins/probe'],
  permissions: [{ action: '*', resource: '*', effect: 'allow' }],
  policies: [{ action: 'tool.use', resource: '*', effect: 'allow' }],
}, null, 2));
r = await opencode('SCENARIO runs\nWork.', [], runsRepo);
const [, run1, shell1, shell2, run2] = r.tools;
const runsProbe = existsSync(join(runsRepo, 'probe.jsonl')) ? readFileSync(join(runsRepo, 'probe.jsonl'), 'utf8').trim().split('\n').map((l) => JSON.parse(l)) : [];
const lastOffer = runsProbe.filter((p) => p.sessionID === r.events[0]?.sessionID).map((p) => p.tools).at(-1) ?? [];
check('A6 (shell)', 'The resource of a shell check is the command as tool.execute.before left it, so the plugin charges a run to the run budget and another command to the shell budget.',
  run1?.state?.status === 'completed' && /ran/.test(String(run1?.state?.output ?? '')) && shell1?.state?.status === 'completed' &&
    shell2?.state?.status === 'error' && /PCM shell budget used/.test(shell2?.state?.error ?? '') &&
    run2?.state?.status === 'completed' && run2?.state?.input?.command === 'node scratch/r.mjs' && !lastOffer.includes('shell'),
  `run ${run1?.state?.status}; shell ${shell1?.state?.status}; shell over its budget ${shell2?.state?.status}: ${shell2?.state?.error}; run in the same step ${run2?.state?.status}; last request offers ${JSON.stringify(lastOffer)}`);

// A8, in a fifth repository: the ledger keeps the budgets after a compaction and in a continued
// session, and a run cannot write to it. Budgets of one shell call, one change and one run.
const compactRepo = join(work, 'compact');
const ledgerDir = join(work, 'ledger');
spawnSync('git', ['init', '-q', compactRepo]);
mkdirSync(join(compactRepo, 'src'));
writeFileSync(join(compactRepo, 'src/a.mjs'), 'export const a = 1;\n');
writeFileSync(join(compactRepo, 'opencode.json'), JSON.stringify({
  $schema: 'https://opencode.ai/config.json',
  providers: { ollama: { settings: { baseURL: `http://127.0.0.1:${port}/v1` } } },
  plugins: [{ package: '../plugins/pcm-tools', options: { tools: ['read', 'edit', 'write', 'shell'], budget: { shell: 1, edits: 1, runs: 1 },
    commands: ['git ls-files', 'node scratch/*'], runs: ['node scratch/*'], scratch: ['scratch/'], sandbox: true, ledger: ledgerDir } }, '../plugins/probe'],
  permissions: [{ action: '*', resource: '*', effect: 'allow' }],
  policies: [{ action: 'tool.use', resource: '*', effect: 'allow' }],
}, null, 2));
const compactProbe = () => (existsSync(join(compactRepo, 'probe.jsonl')) ? readFileSync(join(compactRepo, 'probe.jsonl'), 'utf8').trim().split('\n').map((l) => JSON.parse(l)) : []);
r = await opencode('SCENARIO compact\nWork.', [], compactRepo);
const compactSession = r.events[0]?.sessionID;
const [, , , ledgerRun, lateShell, lateWrite] = r.tools;
const seen = compactProbe().filter((p) => p.sessionID === compactSession).map((p) => p.results.length);
const compacted = seen.some((n, i) => i > 0 && n < seen[i - 1]);
const ledgerFile = join(ledgerDir, encodeURIComponent(compactSession ?? '') + '.json');
const recorded = existsSync(ledgerFile) ? JSON.parse(readFileSync(ledgerFile, 'utf8')) : null;
check('A8', 'After a compaction, the ledger the plugin writes in tool.execute.after keeps the budgets, and a run cannot write to it.',
  compacted && r.tools.slice(0, 4).every((t) => t?.state?.status === 'completed') && /ledger EPERM/.test(String(ledgerRun?.state?.output ?? '')) &&
    lateShell?.state?.status === 'error' && lateWrite?.state?.status === 'error' && /PCM change budget used/.test(lateWrite?.state?.error ?? '') &&
    !existsSync(join(compactRepo, 'src/b.mjs')) && recorded?.shell?.length === 1 && recorded?.edits?.length === 1 && recorded?.runs?.length === 1,
  `results per request ${JSON.stringify(seen)}; run output ${JSON.stringify(String(ledgerRun?.state?.output ?? '').trim())}; shell after the compaction ${lateShell?.state?.status}: ${lateShell?.state?.error}; src/b.mjs ${lateWrite?.state?.status}: ${lateWrite?.state?.error}; ledger ${JSON.stringify(recorded && { shell: recorded.shell.length, edits: recorded.edits.length, runs: recorded.runs.length })}`);
const beforePid = compactProbe().filter((p) => p.sessionID === compactSession).at(-1)?.pid;
await opencode('Continue.', ['--session', compactSession], compactRepo);
const resumed = compactProbe().filter((p) => p.sessionID === compactSession).at(-1);
check('A8 (restart)', 'A continued session of a compacted session runs in a new process and keeps the budgets through the ledger.',
  Boolean(beforePid && resumed?.pid && resumed.pid !== beforePid) && !(resumed?.tools ?? []).includes('shell'),
  `first process ${beforePid}, continued process ${resumed?.pid}; the continued request carries ${JSON.stringify(resumed?.results)} and offers ${JSON.stringify(resumed?.tools)}`);

server.close();
for (const c of results) console.log(`${c.ok ? 'PASS' : 'FAIL'}  ${c.id}  ${c.assumption}\n      ${c.evidence}`);
console.log('Not tested: that a restart never happens between the permission checks of one model step (A4).');
process.exitCode = results.every((c) => c.ok) ? 0 : 1;

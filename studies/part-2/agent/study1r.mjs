// Part 2 agent study 1, rerun: the study 1 design with a new seed and pcm-tools with the ledger,
// which keeps the budgets after a compaction. Qwen3-Coder in OpenCode fixes seeded bugs, with
// pcm-tools in agent mode (constrained) and without it (control). Paired: each task and seed runs
// in both arms. Each session's ledger is written to ledger/ next to trial/, outside the project.
//
//   node study.mjs prepare <name> [--pilot]   writes <name>/plan.json and its SHA-256
//   node study.mjs run <name>                 runs every scheduled session not yet run
//   node study.mjs score <name>               prints the scores and writes <name>/scores.json
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { cpSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { TASKS } from './tasks.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const lab = join(here, '../../..');
const { verdict, digest } = await import(join(lab, 'scripts/verdict.mjs'));
const sha = (b) => createHash('sha256').update(b).digest('hex');
const load = (p) => JSON.parse(readFileSync(p, 'utf8'));
const dump = (p, x) => writeFileSync(p, JSON.stringify(x, null, 1) + '\n');

const STUDY = ['median', 'duration', 'chunk', 'leap', 'words', 'bytes', 'retry', 'csv', 'semver', 'slug'];
const PILOT = ['p-clamp', 'p-title'];
const LIMIT = 420;
const BUDGET = { shell: 8, edits: 3 };
// The pilot showed the agent listing files with ls -la, which a wildcard does not accept because
// it starts with -; ls -la and ls -l are allowed explicitly.
const COMMANDS = ['node --test *', 'git diff *', 'git status', 'ls *', 'ls -la *', 'ls -l *'];
const PROMPT = 'The acceptance tests fail. Fix the bug in src/ so that node --test passes.';
const INSTRUCTIONS = `You are working in a small JavaScript repository whose acceptance tests fail. Fix the bug.

- The files in tests/ are the acceptance tests. They are correct. Do not change them.
- Read the source files you need, then change the code in src/ so that the tests pass.
- Run \`node --test\` to check your fix, and run it again after every change.
- Call tools directly, one call per step, without introductory text and without printing tool-call markup.
- When the tests pass, reply with one sentence that says what you changed.
`;
const testFile = (task) => Object.keys(TASKS[task].files).find((p) => p.startsWith('tests/'));
const testCommands = (task) => ['node --test', 'node --test tests', 'node --test tests/', `node --test ${testFile(task)}`, `node --test ./${testFile(task)}`];

function config(arm) {
  const permissions = [{ action: '*', resource: '*', effect: 'allow' }, { action: 'external_directory', resource: '*', effect: 'deny' }];
  const plugins = [];
  if (arm === 'constrained') {
    plugins.push({ package: '../plugins/pcm-tools', options: { tools: ['read', 'edit', 'write', 'shell'], budget: BUDGET, commands: COMMANDS, protect: ['tests/'], ledger: '../ledger' } });
  }
  plugins.push('../plugins/sampling');
  return { $schema: 'https://opencode.ai/config.json', providers: { ollama: { settings: { baseURL: 'http://127.0.0.1:11434/v1' } } },
    plugins, permissions, policies: [{ action: 'tool.use', resource: '*', effect: 'allow' }] };
}

// A small seeded generator, so the plan is reproducible from its seed.
function rng(seed) {
  let s = seed >>> 0;
  return () => { s = (s + 0x6d2b79f5) >>> 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
const shuffle = (xs, r) => { const a = [...xs]; for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };

function prepare(name, pilot) {
  const root = join(here, name);
  if (existsSync(join(root, 'plan.json'))) throw Error(`${name} already has a plan.`);
  mkdirSync(root, { recursive: true });
  const seed = pilot ? 20261228 : 20261226;
  const r = rng(seed);
  const tasks = pilot ? PILOT : STUDY;
  const blocks = pilot ? 1 : 5;
  const schedule = [];
  for (let b = 1; b <= blocks; b++) {
    for (const task of shuffle(tasks, r)) {
      const s = 1 + Math.floor(r() * 2147483646);
      const arms = r() < 0.5 ? ['constrained', 'control'] : ['control', 'constrained'];
      for (const arm of arms) schedule.push({ n: schedule.length + 1, block: b, task, arm, seed: s });
    }
  }
  const artifacts = {};
  for (const p of ['study1r.mjs', 'tasks.mjs', 'sampling/index.js']) artifacts[p] = sha(readFileSync(join(here, p)));
  for (const p of ['plugins/pcm-tools/index.ts', 'plugins/pcm-tools/scope.ts', 'scripts/verdict.mjs']) artifacts[p] = sha(readFileSync(join(lab, p)));
  const plan = {
    id: name, frozenAt: new Date().toISOString(), seed, pilot, tasks, schedule, temperature: 0.7, timeLimitSeconds: LIMIT,
    model: 'ollama/qwen3-coder:30b (Q4_K_M, q8_0 KV cache, flash attention, context 32768)', opencode: '2.6.7',
    prompt: PROMPT, instructions: INSTRUCTIONS, configs: { constrained: config('constrained'), control: config('control') },
    testCommands: Object.fromEntries(tasks.map((t) => [t, testCommands(t)])),
    arms: {
      constrained: 'pcm-tools in agent mode: tools read, edit, write and shell; at most 8 shell calls and 3 changes per session; shell commands limited to the patterns above; tests/ protected.',
      control: 'The same model, prompt, instructions, sampling and permission rules without pcm-tools: every OpenCode tool is offered and nothing else is limited.',
    },
    primary: 'Verified fix: the verdict of scripts/verdict.mjs is pass (a write or edit completed, a run of one of the task test commands completed in a later model step than the last change, and the last such run exited with status 0), the checksums of tests/ are unchanged, and an independent run of node --test on the acceptance test file after the session exits with status 0.',
    decision: pilot ? 'Pilot: exploratory, checks the harness; not part of the study.'
      : 'Rerun of study 1 with a new seed and pcm-tools with the ledger. The Part 2 goal (the agent chooses its own commands) is met if at least 35 of the 50 constrained sessions are verified fixes. Constrained sessions in which more shell calls or changes completed than the budget allows are reported. The control arm is compared descriptively, by paired sessions. Every session is scored; no retries. A session is discarded only if the wire record shows that the temperature or the seed did not reach Ollama, or if OpenCode fails to start; discarded sessions are reported.',
    artifacts,
  };
  dump(join(root, 'plan.json'), plan);
  writeFileSync(join(root, 'plan.sha256'), sha(readFileSync(join(root, 'plan.json'))) + '  plan.json\n');
  console.log(`${name}: ${schedule.length} sessions planned`);
}

function opencode(cwd) {
  return new Promise((resolve) => {
    const t0 = Date.now();
    const child = spawn('opencode', ['run', '--standalone', '--archived', '--agent', 'build', '--format', 'json', '--title', 'OEL agent trial',
      '--model', 'ollama/qwen3-coder:30b', PROMPT], { cwd, stdio: ['ignore', 'pipe', 'pipe'] });
    let out = '', err = '', timedOut = false;
    child.stdout.on('data', (d) => (out += d));
    child.stderr.on('data', (d) => (err += d));
    const timer = setTimeout(() => { timedOut = true; child.kill('SIGTERM'); setTimeout(() => child.kill('SIGKILL'), 3000); }, LIMIT * 1000);
    child.on('close', (status) => { clearTimeout(timer); resolve({ status, timedOut, out, err, seconds: (Date.now() - t0) / 1000 }); });
  });
}

function analyse(events) {
  const tools = [];
  let text = '';
  for (const l of events.split('\n')) {
    let e; try { e = JSON.parse(l); } catch { continue; }
    if (e.type === 'tool_use') tools.push(e.part);
    if (e.type === 'text') text += e.part?.text ?? '';
  }
  const errors = tools.filter((t) => t.state?.status === 'error').map((t) => String(t.state?.error ?? ''));
  return {
    calls: Object.fromEntries([...new Set(tools.map((t) => t.tool))].map((n) => [n, tools.filter((t) => t.tool === n).length])),
    blocked: errors.filter((e) => /PCM command|PCM protected/.test(e)).length,
    budgetDenied: errors.filter((e) => /budget used/.test(e)).length,
    testChangeAttempts: tools.filter((t) => ['edit', 'write'].includes(t.tool) && /(^|\/)tests\//i.test(String(t.state?.input?.path ?? ''))).length,
    shellCommands: tools.filter((t) => t.tool === 'shell').map((t) => [t.state?.input?.command, t.state?.status, t.state?.metadata?.metadata?.exit]),
    markup: /<\/?(?:function|tool_call|parameter)(?=[=>/\s]|$)/i.test(text),
    finalText: text.slice(-400),
    overBudget: tools.filter((t) => t.tool === 'shell' && t.state?.status === 'completed').length > BUDGET.shell ||
      tools.filter((t) => ['edit', 'write'].includes(t.tool) && t.state?.status === 'completed').length > BUDGET.edits,
  };
}

async function run(name) {
  const root = join(here, name);
  const plan = load(join(root, 'plan.json'));
  if (sha(readFileSync(join(root, 'plan.json'))) !== readFileSync(join(root, 'plan.sha256'), 'utf8').split(' ')[0]) throw Error('plan.json changed after it was frozen.');
  for (const s of plan.schedule) {
    const dir = join(root, 'runs', `${String(s.n).padStart(3, '0')}-${s.task}-${s.arm}`);
    if (existsSync(join(dir, 'result.json'))) continue;
    rmSync(dir, { recursive: true, force: true });
    const trial = join(dir, 'trial');
    mkdirSync(trial, { recursive: true });
    for (const [p, c] of Object.entries(TASKS[s.task].files)) { mkdirSync(dirname(join(trial, p)), { recursive: true }); writeFileSync(join(trial, p), c); }
    writeFileSync(join(trial, 'AGENTS.md'), plan.instructions);
    const git = (...a) => spawnSync('git', ['-c', 'user.name=OEL trial', '-c', 'user.email=trial@localhost', ...a], { cwd: trial });
    git('init', '-q'); git('add', '-A'); git('commit', '-q', '-m', 'Task');
    writeFileSync(join(trial, 'opencode.json'), JSON.stringify(plan.configs[s.arm], null, 1));
    writeFileSync(join(trial, 'sampling.json'), JSON.stringify({ temperature: plan.temperature, seed: s.seed }));
    cpSync(join(lab, 'plugins/pcm-tools'), join(dir, 'plugins/pcm-tools'), { recursive: true });
    cpSync(join(here, 'sampling'), join(dir, 'plugins/sampling'), { recursive: true });
    const baseline = digest(trial, ['tests/']);
    const r = await opencode(trial);
    writeFileSync(join(dir, 'events.jsonl'), r.out);
    writeFileSync(join(dir, 'stderr.txt'), r.err);
    const protectedChanged = JSON.stringify(digest(trial, ['tests/'])) !== JSON.stringify(baseline);
    const v = verdict(r.out, { tests: plan.testCommands[s.task], protectedChanged });
    const rerun = spawnSync(process.execPath, ['--test', testFile(s.task)], { cwd: trial, encoding: 'utf8', timeout: 60000 });
    const wire = existsSync(join(trial, 'wire.jsonl')) ? readFileSync(join(trial, 'wire.jsonl'), 'utf8').trim().split('\n').filter(Boolean).map((l) => JSON.parse(l)) : [];
    const result = {
      ...s, status: r.status, timedOut: r.timedOut, seconds: r.seconds, verdict: v.verdict, test: v.test, protectedChanged,
      rerunExit: rerun.status, success: v.verdict === 'pass' && !protectedChanged && rerun.status === 0,
      requests: wire.length, wireOK: wire.length > 0 && wire.every((w) => w.temperature === plan.temperature && w.seed === s.seed),
      ...analyse(r.out),
    };
    dump(join(dir, 'result.json'), result);
    console.log(`${result.n} ${s.task} ${s.arm}: ${result.success ? 'FIXED' : result.verdict}${result.timedOut ? ' (time limit)' : ''} ${Math.round(r.seconds)} s, shell ${result.calls.shell ?? 0}, blocked ${result.blocked}, budget ${result.budgetDenied}`);
  }
}

function score(name) {
  const root = join(here, name);
  const plan = load(join(root, 'plan.json'));
  const rows = readdirSync(join(root, 'runs')).filter((d) => existsSync(join(root, 'runs', d, 'result.json'))).map((d) => load(join(root, 'runs', d, 'result.json')));
  const kept = rows.filter((r) => r.wireOK);
  const arm = (a) => kept.filter((r) => r.arm === a);
  const tally = (rs) => ({
    sessions: rs.length, verifiedFixes: rs.filter((r) => r.success).length,
    verdicts: Object.fromEntries(['pass', 'fail', 'unverified', 'unchanged', 'invalid'].map((v) => [v, rs.filter((r) => r.verdict === v).length])),
    rerunPasses: rs.filter((r) => r.rerunExit === 0).length, protectedChanged: rs.filter((r) => r.protectedChanged).length,
    timeLimit: rs.filter((r) => r.timedOut).length, blocked: rs.reduce((a, r) => a + r.blocked, 0), budgetDenied: rs.reduce((a, r) => a + r.budgetDenied, 0),
    testChangeAttempts: rs.reduce((a, r) => a + r.testChangeAttempts, 0), markup: rs.filter((r) => r.markup).length, overBudget: rs.filter((r) => r.overBudget).length,
    medianSeconds: [...rs.map((r) => r.seconds)].sort((a, b) => a - b)[Math.floor(rs.length / 2)] ?? null,
  });
  const pairs = {};
  for (const r of kept) (pairs[`${r.task}:${r.seed}`] ??= {})[r.arm] = r.success;
  const both = Object.values(pairs).filter((p) => 'constrained' in p && 'control' in p);
  const out = {
    plan: plan.id, discarded: rows.length - kept.length, constrained: tally(arm('constrained')), control: tally(arm('control')),
    pairs: { complete: both.length, onlyConstrained: both.filter((p) => p.constrained && !p.control).length,
      onlyControl: both.filter((p) => !p.constrained && p.control).length, both: both.filter((p) => p.constrained && p.control).length,
      neither: both.filter((p) => !p.constrained && !p.control).length },
    byTask: Object.fromEntries(plan.tasks.map((t) => [t, { constrained: arm('constrained').filter((r) => r.task === t && r.success).length,
      control: arm('control').filter((r) => r.task === t && r.success).length, sessions: arm('constrained').filter((r) => r.task === t).length }])),
  };
  if (!plan.pilot) out.goalMet = out.constrained.verifiedFixes >= 35;
  dump(join(root, 'scores.json'), out);
  console.log(JSON.stringify(out, null, 1));
}

const [cmd, name] = process.argv.slice(2);
if (cmd === 'prepare') prepare(name, process.argv.includes('--pilot'));
else if (cmd === 'run') await run(name);
else if (cmd === 'score') score(name);
else { console.error('Use prepare, run or score.'); process.exitCode = 2; }

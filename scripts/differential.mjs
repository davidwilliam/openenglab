// Compares pcm-tools in single-command mode with its Lean model (formal/) on every step
// sequence up to a given length. Each step is applied to the real plugin through simulated
// OpenCode hooks that follow the model's assumptions, and the plugin must make the same decision
// as the model after every step. Requires Node.js 24 and a built oracle (lake build oracle).
//
//   node scripts/differential.mjs [--length 6] [--design history|memory|read-edit|write-read|checker|reader|filter|agent|scope|verdict|record]
//
// --design memory compares the Part 1 plugin (tag part-1) with the memory-only model.
// read-edit and write-read compare the paired-tool modes (default length 5).
// checker compares scripts/check-opencode-run.mjs with the specification in formal/PCM/Checker.lean,
// reader compares scripts/read-shell-result.mjs with the one in the same file, and filter compares
// plugins/pcm-filter with formal/PCM/Filter.lean. agent compares pcm-tools in agent mode with
// formal/PCM/Agent.lean (default length 4; --scratch adds a scratch area and --runs a run budget
// under the sandbox; the step K is a compaction that empties the window the next request carries,
// and the plugin's ledger persists across a restart; --control budget|protect|commands|scratch|runs
// changes one setting of the plugin and --control after does not run tool.execute.after, and each
// must produce mismatches), and scope compares plugins/pcm-tools/scope.ts with
// formal/PCM/Scope.lean on enumerated commands and paths. verdict compares scripts/verdict.mjs with
// formal/PCM/Verdict.lean (default length 6; --control steps makes the code count a test run in the
// same step as a change and --control scratch gives it no scratch area, and each must produce
// mismatches). record compares plugins/pcm-record/record.ts with formal/PCM/Record.lean on every list
// of up to --length entries (default 4) under eight histories and four sizes, and on 20,000 longer
// random lists (--control first makes the code treat the oldest entries of a call ID as the visible
// ones, --control size gives it a larger size, and each must produce mismatches).
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));

// Enumerates every sequence over `alphabet` up to `max` symbols in batches, asks the oracle for
// each batch and compares with `actual`. Returns [sequences, mismatches].
async function compareAll(alphabet, max, oracleArgs, toOracle, actual, label, batch = 400000) {
  let total = 0;
  let mismatches = 0;
  let pending = [];
  const flush = async () => {
    if (!pending.length) return;
    const out = spawnSync(root + 'formal/.lake/build/bin/oracle', oracleArgs, {
      input: pending.map(toOracle).join('\n') + '\n', encoding: 'utf8', maxBuffer: 1 << 30,
    });
    if (out.status !== 0) throw Error('The oracle failed. Run lake build oracle in formal/.');
    const expected = out.stdout.trimEnd().split('\n');
    if (expected.length !== pending.length) throw Error('The oracle returned the wrong number of lines.');
    for (let i = 0; i < pending.length; i++) {
      const got = await actual(pending[i]);
      if (got !== expected[i]) {
        if (mismatches < 5) console.error(`${label} ${pending[i]}: code ${got} | model ${expected[i]}`);
        mismatches++;
      }
    }
    total += pending.length;
    pending = [];
  };
  const walk = async (prefix) => {
    for (const c of alphabet) {
      const s = prefix + c;
      pending.push(s);
      if (pending.length >= batch) await flush();
      if (s.length < max) await walk(s);
    }
  };
  await walk('');
  await flush();
  return [total, mismatches];
}
const args = process.argv.slice(2);
const option = (name, fallback) => (args.includes(name) ? args[args.indexOf(name) + 1] : fallback);
const design = option('--design', 'history');
const DESIGNS = ['history', 'memory', 'read-edit', 'write-read', 'checker', 'reader', 'filter', 'agent', 'scope', 'verdict', 'record'];
if (!DESIGNS.includes(design)) {
  console.error(`Unknown design ${design}. Use one of: ${DESIGNS.join(', ')}.`);
  process.exit(2);
}
if (args.includes('--length') && !(Number(option('--length')) >= 1)) {
  console.error('--length needs a positive number.');
  process.exit(2);
}
const paired = design === 'read-edit' || design === 'write-read';
const length = Number(option('--length', paired ? '5' : '6'));
const ALPHABET = paired ? 'RIXabcdefghijklmno' : 'RIXabcde';
const PAIR = { 'read-edit': ['read', 'edit'], 'write-read': ['write', 'read'] }[design];
const LETTER = { read: 'r', edit: 'e', write: 'w', shell: 's' };
const EFFECTS = [['allow', false, 'ok'], ['allow', false, 'error'], ['ask', true, 'ok'], ['ask', false, 'ok'], ['deny', false, 'ok']];
const CALLS = {
  a: ['allow', false, 'ok'], b: ['allow', false, 'error'], c: ['ask', true, 'ok'],
  d: ['ask', false, 'ok'], e: ['deny', false, 'ok'],
};

if (design === 'checker') {
  const { checkRun } = await import(pathToFileURL(root + 'scripts/check-opencode-run.mjs').href);
  const line = (session, type, part) => JSON.stringify({ sessionID: session, type, part });
  const EVENT = {
    S: line('s', 'step_start', {}), T: line('s', 'text', { text: 'ok' }),
    M: line('s', 'text', { text: 'done<tool_call>' }), B: line('s', 'text', {}),
    a: line('s', 'tool_use', { tool: 'shell', state: { status: 'completed' } }),
    b: line('s', 'tool_use', { tool: 'shell', state: { status: 'error' } }),
    c: line('s', 'tool_use', { tool: 'read', state: { status: 'completed' } }),
    F: line('s', 'step_finish', { reason: 'stop' }), G: line('s', 'step_finish', { reason: 'tool-calls' }),
    H: line('s', 'step_finish', { reason: 'length' }), E: line('s', 'error', {}), U: line('s', 'file', {}),
    J: '{not json', O: line('t', 'step_start', {}),
  };
  const symbols = Object.keys(EVENT).join('');
  const max = Number(option('--length', '5'));
  const configs = [['0', 's', ['shell'], false], ['1', 's', ['shell'], true], ['0', 'rs', ['read', 'shell'], false], ['1', 'rs', ['read', 'shell'], true]];
  let total = 0, mismatches = 0;
  for (const [seqFlag, exp, expected, sequential] of configs) {
    const [n, m] = await compareAll(symbols, max, ['checker'], (s) => `${seqFlag}${exp}:${s}`,
      (s) => (checkRun([...s].map((c) => EVENT[c]).join('\n'), expected, { sequential }).ok ? '1' : '0'), `${seqFlag}${exp}`);
    total += n; mismatches += m;
  }
  console.log(`checker: ${total} logs up to length ${max} in 4 configurations, ${mismatches} mismatches`);
  process.exit(mismatches ? 1 : 0);
}

if (design === 'reader') {
  const { readShellResult } = await import(pathToFileURL(root + 'scripts/read-shell-result.mjs').href);
  const command = 'sort versions.tsv';
  const line = (type, part) => JSON.stringify({ sessionID: 's', type, part });
  const shell = (cmd, exit, truncated, output, status = 'completed') =>
    line('tool_use', { tool: 'shell', state: { status, input: { command: cmd }, output, metadata: { metadata: { exit, truncated } } } });
  const EVENT = {
    S: line('step_start', {}), T: line('text', { text: 'x' }), N: line('text', { text: 'No output.' }),
    Y: line('text', { text: 'y' }), M: line('text', { text: 'x<tool_call>' }),
    Z: line('text', { text: '```\nx\n```' }), W: line('text', { text: '```\nNo output.\n```' }),
    F: line('step_finish', { reason: 'stop' }), G: line('step_finish', { reason: 'tool-calls' }),
    p: shell(command, 0, false, 'x\n'), q: shell(command, 0, false, '(no output, exit code 0)'),
    r: shell('git diff', 0, false, 'x\n'), u: shell(command, 1, false, 'x\n'), v: shell(command, 0, true, 'x\n'),
    b: shell(command, 0, false, 'x\n', 'error'),
  };
  const symbols = Object.keys(EVENT).join('');
  const max = Number(option('--length', '5'));
  let returned = 0;
  const [total, mismatches] = await compareAll(symbols, max, ['reader'], (s) => s, (s) => {
    try {
      const r = readShellResult(command, [...s].map((c) => EVENT[c]).join('\n'));
      const recorded = JSON.parse(EVENT[[...s].find((c) => 'pqruvb'.includes(c))]).part.state.output;
      if (r.output !== recorded) return 'WRONG-OUTPUT';
      returned++;
      return (r.output === '(no output, exit code 0)' ? 'E' : 'X') + (r.replyMatches ? '1' : '0');
    } catch {
      return '-';
    }
  }, 'reader');
  console.log(`reader: ${total} logs up to length ${max}, ${returned} accepted, ${mismatches} mismatches`);
  process.exit(mismatches ? 1 : 0);
}

if (design === 'filter') {
  const { default: filter } = await import(pathToFileURL(root + 'plugins/pcm-filter/index.ts').href);
  let hook;
  await filter.setup({ session: { hook: async (name, fn) => { hook = fn; } } });
  const SOURCE = {
    c: { key: 'core/codemode', text: 'x' }, s: { key: 'core/skill-guidance', text: 'y' }, k: { key: 'keep', text: 'z' },
    e: { key: '', text: 'z' }, n: { key: 'keep', text: '' }, o: 42, m: { key: 'keep' },
  };
  const max = Number(option('--length', '6'));
  let total = 0, mismatches = 0;
  for (const mode of ['J', 'X']) {
    const [n, m] = await compareAll('csk' + 'enom', max, ['filter'], (s) => `${mode}:${s}`, async (s) => {
      const instructions = [...s].map((c) => SOURCE[c]);
      const joined = instructions.map((i) => (typeof i === 'object' && typeof i.text === 'string' ? i.text : null)).filter((x) => x !== null).join('\n\n');
      const text = mode === 'J' ? joined : joined + '!';
      const event = {
        model: { providerID: 'ollama', id: 'qwen3-coder:30b' }, sessionID: 's', messages: [], tools: {}, options: {},
        system: [{ type: 'text', text, metadata: { experimental: { instructions } } }],
      };
      await hook(event);
      return event.system[0].text === text ? '-' : event.system[0].text.replaceAll('\n', '|');
    }, mode);
    total += n; mismatches += m;
  }
  console.log(`filter: ${total} source lists up to length ${max}, ${mismatches} mismatches`);
  process.exit(mismatches ? 1 : 0);
}

if (design === 'scope') {
  const { allowed, isProtected, inScratch } = await import(pathToFileURL(root + 'plugins/pcm-tools/scope.ts').href);
  // --control gives the code one pattern, one protected prefix and one scratch prefix fewer than the model.
  const control = args.includes('--control');
  const PATTERNS = ['node --test *', 'git diff', 'n *', 't -', ...(control ? [] : ['x']), 'n s/*'];
  const PROTECT = ['tests/', ...(control ? [] : ['SRC/a'])];
  const SCRATCH = ['s/', ...(control ? [] : ['a/./tests'])];
  const b = (x) => (x ? '1' : '0');
  const TOKENS = { A: 'node', B: '--test', C: 'git', D: 'diff', E: 'x', F: '-x', G: 'a>b', H: '', I: ';',
    J: 'n', K: 's/x', L: 's/', M: 's/../x', N: 's/./x' };
  const SEGMENTS = { a: 'tests', b: 'TESTS', c: 'src', d: '', e: '.', f: '..', g: 'r', h: 'a', i: 'te\u017fts', j: 'SRC', k: 'R', l: 's', m: 'S' };
  const fromTokens = (s) => [...s].map((c) => TOKENS[c]).join(' ');
  const fromSegments = (s, abs) => (abs ? '/' : '') + [...s].map((c) => SEGMENTS[c]).join('/');
  const max = Number(option('--length', '6'));
  const runs = [
    ['characters', 'n-t >x*\u00e9s/', max, (s) => 'C:' + s, (s) => b(allowed(PATTERNS, s))],
    ['words', Object.keys(TOKENS).join(''), max - 1, (s) => 'C:' + fromTokens(s), (s) => b(allowed(PATTERNS, fromTokens(s)))],
    ['relative paths', Object.keys(SEGMENTS).join(''), max - 1, (s) => 'P:' + fromSegments(s, false), (s) => b(isProtected('/r', PROTECT, fromSegments(s, false)))],
    ['absolute paths', Object.keys(SEGMENTS).join(''), max - 1, (s) => 'P:' + fromSegments(s, true), (s) => b(isProtected('/r', PROTECT, fromSegments(s, true)))],
    ['relative scratch paths', Object.keys(SEGMENTS).join(''), max - 1, (s) => 'S:' + fromSegments(s, false), (s) => b(inScratch('/r', SCRATCH, fromSegments(s, false)))],
    ['absolute scratch paths', Object.keys(SEGMENTS).join(''), max - 1, (s) => 'S:' + fromSegments(s, true), (s) => b(inScratch('/r', SCRATCH, fromSegments(s, true)))],
  ];
  let total = 0, mismatches = 0;
  for (const [label, alphabet, n, toOracle, actual] of runs) {
    const [t, m] = await compareAll(alphabet, n, ['scope'], toOracle, actual, label);
    total += t; mismatches += m;
  }
  console.log(`scope${control ? ' (control)' : ''}: ${total} commands and paths, ${mismatches} mismatches`);
  process.exit(control ? (mismatches ? 0 : 1) : (mismatches ? 1 : 0));
}

if (design === 'record') {
  const { hidden, render } = await import(pathToFileURL(root + 'plugins/pcm-record/record.ts').href);
  const control = args.includes('--control') ? option('--control') : '';
  const E = (call, tool, path, more) => ({ call, tool, path, ...more });
  const ENTRIES = {
    a: E('1', 'edit', '/a', { text: 'x' }), b: E('2', 'write', '/b', { text: '' }), c: E('2', 'write', '/a', { text: 'def f():\n    return 1' }),
    d: E('1', 'read', '/a', { from: 1, to: 5 }), e: E('2', 'read', '/a', { from: 6, to: 9 }), f: E('1', 'read', '/a', { from: 12, to: 20 }),
    g: E('3', 'read', '/b', { from: 3, to: 4 }), h: E('1', 'shell', undefined, { command: 't', exit: 'exit 1', last: '1 failed' }), i: E('3', 'shell', undefined, { command: '\u00e9\u{1f600}' }),
  };
  const code = (size, list, visible) => {
    const entries = [...list].map((c, i) => ({ key: String(i), ...ENTRIES[c] }));
    const history = [{ role: 'user', content: 'task' }, ...[...visible].map((id) => ({ role: 'tool', content: [{ type: 'tool-result', id }] }))];
    const gone = control === 'first' ? hidden(entries.reverse(), history).reverse() : hidden(entries, history);
    return render(gone, control === 'size' ? size + 60 : size, 'T').replaceAll('\n', '|');
  };
  const max = Number(option('--length', '4'));
  let total = 0, mismatches = 0;
  for (const visible of ['', '1', '2', '3', '11', '12', '1223', '4']) for (const size of [0, 200, 400, 6000]) {
    const [t, m] = await compareAll('abcdefghi', max, ['record'], (s) => `${size}:${s}:${visible}`, (s) => code(size, s, visible), `${size} ${visible}`, 20000);
    total += t; mismatches += m;
  }
  let seed = 1;
  const next = (n) => { seed = (seed * 48271) % 2147483647; return seed % n; };
  const word = (alphabet, n) => Array.from({ length: n }, () => alphabet[next(alphabet.length)]).join('');
  const cases = Array.from({ length: 20000 }, () => [next(1200), word('abcdefghi', 5 + next(36)), word('1234', next(30))]);
  const out = spawnSync(root + 'formal/.lake/build/bin/oracle', ['record'], { input: cases.map((c) => c.join(':')).join('\n') + '\n', encoding: 'utf8', maxBuffer: 1 << 30 });
  const expected = out.stdout.split('\n');
  if (out.status !== 0 || expected.length !== cases.length + 1) throw Error('The oracle failed. Run lake build oracle in formal/.');
  cases.forEach((c, i) => {
    const got = code(...c);
    if (got !== expected[i]) { if (mismatches < 5) console.error(`${c.join(':')}: code ${got} | model ${expected[i]}`); mismatches++; }
  });
  total += cases.length;
  console.log(`record${control ? ` (control ${control})` : ''}: ${total} lists, ${mismatches} mismatches`);
  process.exit(control ? (mismatches ? 0 : 1) : (mismatches ? 1 : 0));
}

if (design === 'verdict') {
  const { verdict } = await import(pathToFileURL(root + 'scripts/verdict.mjs').href);
  // --control (steps) removes the step boundaries; --control scratch gives the code no scratch area.
  const control = args.includes('--control') ? (option('--control', 'steps') ?? 'steps') : null;
  if (control !== null && !['steps', 'scratch'].includes(control)) {
    console.error(`Unknown control ${control}. Use steps or scratch.`);
    process.exit(2);
  }
  const line = (type, part) => JSON.stringify({ sessionID: 's', type, part });
  const write = (path, status) => line('tool_use', { tool: 'write', state: { status, input: { path, content: 'x' } } });
  const shell = (command, status, exit) => line('tool_use', { tool: 'shell', state: { status, input: { command }, output: '', metadata: { metadata: { exit } } } });
  const EVENT = {
    S: line('step_start', {}),
    a: line('tool_use', { tool: 'edit', state: { status: 'completed', input: { path: 'src/a.mjs' } } }),
    b: write('src/a.mjs', 'error'), c: write('scratch/a.mjs', 'completed'), d: write('scratch/a.mjs', 'error'),
    e: write('scratch/../src/a.mjs', 'completed'),
    p: shell('node --test', 'completed', 0), q: shell('node --test', 'completed', 1), r: shell('node --test', 'error', 0),
    s: shell('git diff', 'completed', 0), t: line('text', { text: 'All tests pass.' }),
  };
  const max = Number(option('--length', '6'));
  let total = 0, mismatches = 0;
  for (const flag of ['0', '1']) {
    const [n, m] = await compareAll(Object.keys(EVENT).join(''), max, ['verdict'], (s) => `${flag}:${s}`, (s) => {
      // The control removes the step boundaries, so a test run in the same step as a change counts.
      const events = [...s].filter((c) => !(control === 'steps' && c === 'S')).map((c) => EVENT[c]).join('\n');
      const scratch = control === 'scratch' ? [] : ['scratch/'];
      return verdict(events, { tests: ['node --test'], protectedChanged: flag === '1', root: '/r', scratch }).verdict;
    }, `verdict ${flag}`);
    total += n; mismatches += m;
  }
  console.log(`verdict${control ? ` (control: ${control})` : ''}: ${total} runs up to length ${max}, ${mismatches} mismatches`);
  process.exit(control ? (mismatches ? 0 : 1) : (mismatches ? 1 : 0));
}

if (design === 'agent') {
  const { default: tools } = await import(pathToFileURL(root + 'plugins/pcm-tools/index.ts').href);
  const TARGETS = [['shell', 'node --test'], ['shell', 'node --test x > tests/t'], ['edit', 'src/a.mjs'],
    ['edit', 'TESTS/a.test.mjs'], ['write', 'src/b.mjs'], ['write', 'src/../tests/a'], ['read', 'tests/a'],
    ['write', 'scratch/a.mjs'], ['edit', 'scratch/../src/a.mjs'], ['shell', 'node scratch/a.mjs']];
  const AGENT_EFFECTS = [['allow', 'ok'], ['allow', 'error'], ['ask', 'ok'], ['deny', 'ok']];
  // --scratch adds the scratch area, its pattern and three targets (oracle mode agent-scratch).
  // --runs adds to it the sandbox and the run pattern node scratch/* with a budget of one run
  // (oracle mode agent-runs).
  const withRuns = args.includes('--runs');
  const withScratch = withRuns || args.includes('--scratch');
  const LETTERS = withScratch ? 'abcdefghijklmnopqrstuvwxyz0123456789ABCD' : 'abcdefghijklmnopqrstuvwxyz01';
  const ORDER = ['read', 'edit', 'write', 'shell'];
  const BASE = withScratch
    ? { commands: ['node --test *', 'node scratch/*'], scratch: ['scratch/'],
      ...(withRuns ? { budget: { shell: 2, edits: 1, runs: 1 }, runs: ['node scratch/*'], sandbox: true } : {}) }
    : { commands: ['node --test *'] };
  // --control changes one setting of the plugin, so the comparison must report mismatches.
  const CONTROLS = {
    budget: { budget: { shell: 3, edits: 1 } },
    protect: { protect: ['src/'] },
    commands: { commands: ['node *'] },
    scratch: { scratch: [] },
    runs: { runs: [] },
    after: {},
  };
  const control = option('--control', null);
  if (control !== null && !(control in CONTROLS)) {
    console.error(`Unknown control ${control}. Use one of: ${Object.keys(CONTROLS).join(', ')}.`);
    process.exit(2);
  }
  const ledger = mkdtempSync(join(tmpdir(), 'pcm-ledger-'));
  const setup = async () => {
    const hooks = { context: [], idle: [], evaluate: [], before: [], after: [] };
    await tools.setup({
      options: { tools: ORDER, budget: { shell: 2, edits: 1 }, protect: ['tests/'], ledger, ...BASE, ...CONTROLS[control] },
      location: { project: { directory: '/r' } },
      tool: { transform: async () => {}, hook: async (name, fn) => {
        if (name === 'execute.before') hooks.before.push(fn);
        if (name === 'execute.after' && control !== 'after') hooks.after.push(fn);
      } },
      permission: { hook: async (name, fn) => hooks.evaluate.push(fn) },
      session: { hook: async (name, fn) => {
        if (name === 'context') hooks.context.push(fn);
        if (name === 'experimental.idle') hooks.idle.push(fn);
      } },
    });
    return hooks;
  };
  const max = Number(option('--length', '4'));
  const mode = withRuns ? 'agent-runs' : withScratch ? 'agent-scratch' : 'agent';
  const [total, mismatches] = await compareAll('RIXK' + LETTERS, max, [mode], (s) => s, async (trace) => {
    // Each sequence is a new session: its ledger starts empty and persists across a restart.
    rmSync(join(ledger, 'S.json'), { force: true });
    let hooks = await setup();
    let offer = [];
    const history = [];
    let window = [];
    const worlds = [];
    const record = (entry) => { history.push(entry); window.push(entry); };
    for (const [step, symbol] of [...trace].entries()) {
      if (symbol === 'R') {
        const event = { sessionID: 'S', tools: { ...Object.fromEntries(ORDER.map((t) => [t, {}])), execute: {} }, system: [], messages: pairMessages(window.map(([t, i, ok]) => [t, ok, t === 'shell' ? { command: TARGETS[i][1] } : { path: TARGETS[i][1] }])), options: {} };
        for (const fn of hooks.context) await fn(event);
        if (Object.keys(event.tools).some((t) => !ORDER.includes(t))) return 'UNCONFIGURED-TOOL';
        offer = ORDER.filter((t) => t in event.tools);
      } else if (symbol === 'I') {
        for (const fn of hooks.idle) await fn({ sessionID: 'S', background: [] });
        offer = [];
      } else if (symbol === 'X') {
        hooks = await setup();
        offer = [];
      } else if (symbol === 'K') {
        window = [];
      } else {
        const n = LETTERS.indexOf(symbol);
        const [tool, target] = TARGETS[Math.floor(n / 4)];
        const [effect, outcome] = AGENT_EFFECTS[n % 4];
        const index = TARGETS.findIndex(([, x]) => x === target);
        if (!offer.includes(tool)) record([tool, index, false]);
        else {
          let blocked = false;
          const input = tool === 'shell' ? { command: target } : { path: target };
          for (const fn of hooks.before) { try { await fn({ sessionID: 'S', tool, input }); } catch { blocked = true; } }
          if (blocked) record([tool, index, false]);
          else {
            // The resource of a shell check is the command as execute.before left it (A6).
            const event = { sessionID: 'S', action: tool === 'write' ? 'edit' : tool, resources: [tool === 'shell' ? input.command : target], effect };
            for (const fn of hooks.evaluate) await fn(event);
            const runs = event.effect === 'allow';
            // A call that ran reports its outcome to tool.execute.after (A8).
            if (runs) for (const fn of hooks.after) await fn({ sessionID: 'S', tool, messageID: `m${step}`, id: 'call_0', input, status: outcome === 'ok' ? 'completed' : 'error' });
            record([tool, index, runs && outcome === 'ok']);
          }
        }
      }
      worlds.push((offer.length ? offer.map((t) => LETTER[t]).join('') : '-') + ':' + history.map(([t, i, ok]) => LETTER[t] + i + (ok ? '+' : '!')).join(''));
    }
    return worlds.join(' ');
  }, 'agent');
  rmSync(ledger, { recursive: true, force: true });
  console.log(`agent${withRuns ? ' with runs' : withScratch ? ' with scratch' : ''}${control ? ` (control: ${control})` : ''}: ${total} sequences up to length ${max}, ${mismatches} mismatches`);
  process.exit(control ? (mismatches ? 0 : 1) : (mismatches ? 1 : 0));
}

let source = root + 'plugins/pcm-tools/index.ts';
if (design === 'memory') {
  const dir = root + 'formal/.lake/part-1-pcm-tools';
  mkdirSync(dir, { recursive: true });
  const old = spawnSync('git', ['show', 'part-1:plugins/pcm-tools/index.ts'], { cwd: root, encoding: 'utf8' });
  if (old.status !== 0) throw Error('Could not read the part-1 plugin.');
  writeFileSync(dir + '/index.ts', old.stdout);
  source = dir + '/index.ts';
}
const { default: plugin } = await import(pathToFileURL(source).href);

async function instance() {
  const hooks = { context: [], idle: [], evaluate: [], after: [] };
  await plugin.setup({
    options: paired ? { tools: PAIR } : { tools: ['shell'], singleShell: true },
    tool: { transform: async () => {}, hook: async (name, fn) => { if (name === 'execute.after') hooks.after.push(fn); } },
    permission: { hook: async (name, fn) => hooks.evaluate.push(fn) },
    session: {
      hook: async (name, fn) => {
        if (name === 'context') hooks.context.push(fn);
        if (name === 'experimental.idle') hooks.idle.push(fn);
      },
    },
  });
  return hooks;
}

function messages(history) {
  const out = [{ role: 'user', content: [{ type: 'text', text: 'Run the command.' }] }];
  history.forEach((ok, i) => {
    out.push({ role: 'assistant', content: [{ type: 'tool-call', name: 'shell', id: String(i) }] });
    out.push({ role: 'tool', content: [{ type: 'tool-result', name: 'shell', id: String(i), result: { type: ok ? 'text' : 'error', value: '' } }] });
  });
  return out;
}

async function run(trace) {
  let hooks = await instance();
  let offer = false;
  const history = [];
  const worlds = [];
  for (const symbol of trace) {
    if (symbol === 'R') {
      // The current plugin must also remove tools OpenCode adds after the transform, such as
      // `execute`. The Part 1 plugin relied on the configuration's tool policies for that.
      const event = { sessionID: 'S', tools: design === 'memory' ? { shell: {} } : { shell: {}, execute: {} }, system: [], messages: messages(history), options: {} };
      for (const fn of hooks.context) await fn(event);
      if (Object.keys(event.tools).some((t) => t !== 'shell')) return 'UNCONFIGURED-TOOL';
      offer = 'shell' in event.tools;
    } else if (symbol === 'I') {
      for (const fn of hooks.idle) await fn({ sessionID: 'S', background: [] });
      offer = false;
    } else if (symbol === 'X') {
      hooks = await instance();
      offer = false;
    } else {
      const [effect, approved, outcome] = CALLS[symbol];
      if (!offer) history.push(false);
      else {
        const event = { sessionID: 'S', action: 'shell', effect };
        for (const fn of hooks.evaluate) await fn(event);
        const runs = event.effect === 'allow' || (event.effect === 'ask' && approved);
        history.push(runs && outcome === 'ok');
      }
    }
    worlds.push((offer ? 'S' : '-') + ':' + history.map((ok) => (ok ? '+' : '!')).join(''));
  }
  return worlds.join(' ');
}

function pairMessages(history) {
  const out = [{ role: 'user', content: [{ type: 'text', text: 'Make the change.' }] }];
  history.forEach(([tool, ok, input], i) => {
    out.push({ role: 'assistant', content: [{ type: 'tool-call', name: tool, id: String(i), ...(input ? { input } : {}) }] });
    out.push({ role: 'tool', content: [{ type: 'tool-result', name: tool, id: String(i), result: { type: ok ? 'text' : 'error', value: '' } }] });
  });
  return out;
}

async function runPair(trace) {
  let hooks = await instance();
  let offer = [];
  const history = [];
  const worlds = [];
  for (const symbol of trace) {
    if (symbol === 'R') {
      const tools = { ...Object.fromEntries(PAIR.map((t) => [t, {}])), execute: {} };
      const event = { sessionID: 'S', tools, system: [], messages: pairMessages(history), options: {} };
      for (const fn of hooks.context) await fn(event);
      if (Object.keys(event.tools).some((t) => !PAIR.includes(t))) return 'UNCONFIGURED-TOOL';
      offer = ['read', 'edit', 'write', 'shell'].filter((t) => t in event.tools);
    } else if (symbol === 'I') {
      for (const fn of hooks.idle) await fn({ sessionID: 'S', background: [] });
      offer = [];
    } else if (symbol === 'X') {
      hooks = await instance();
      offer = [];
    } else {
      const n = symbol.charCodeAt(0) - 97;
      const tool = ['read', 'edit', 'write'][Math.floor(n / 5)];
      const [effect, approved, outcome] = EFFECTS[n % 5];
      if (!offer.includes(tool)) history.push([tool, false]);
      else {
        const event = { sessionID: 'S', action: tool === 'write' ? 'edit' : tool, effect };
        for (const fn of hooks.evaluate) await fn(event);
        const runs = event.effect === 'allow' || (event.effect === 'ask' && approved);
        const ok = runs && outcome === 'ok';
        if (runs) for (const fn of hooks.after) await fn({ sessionID: 'S', tool, status: ok ? 'completed' : 'error' });
        history.push([tool, ok]);
      }
    }
    worlds.push((offer.length ? offer.map((t) => LETTER[t]).join('') : '-') + ':' + history.map(([t, ok]) => LETTER[t] + (ok ? '+' : '!')).join(''));
  }
  return worlds.join(' ');
}

const [total, mismatches] = await compareAll(ALPHABET, length, [design], (s) => s, paired ? runPair : run, design);
console.log(`${design}: ${total} sequences up to length ${length}, ${mismatches} mismatches`);
process.exitCode = mismatches ? 1 : 0;

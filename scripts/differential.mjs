// Compares pcm-tools in single-command mode with its Lean model (formal/) on every step
// sequence up to a given length. Each step is applied to the real plugin through simulated
// OpenCode hooks that follow the model's assumptions, and the plugin must make the same decision
// as the model after every step. Requires Node.js 24 and a built oracle (lake build oracle).
//
//   node scripts/differential.mjs [--length 6] [--design history|memory|read-edit|write-read]
//
// --design memory compares the Part 1 plugin (tag part-1) with the memory-only model.
// read-edit and write-read compare the paired-tool modes (default length 5).
import { spawnSync } from 'node:child_process';
import { mkdirSync, writeFileSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const args = process.argv.slice(2);
const option = (name, fallback) => (args.includes(name) ? args[args.indexOf(name) + 1] : fallback);
const design = option('--design', 'history');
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
      const event = { sessionID: 'S', tools: { shell: {} }, system: [], messages: messages(history), options: {} };
      for (const fn of hooks.context) await fn(event);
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
  history.forEach(([tool, ok], i) => {
    out.push({ role: 'assistant', content: [{ type: 'tool-call', name: tool, id: String(i) }] });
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
      const tools = Object.fromEntries(PAIR.map((t) => [t, {}]));
      const event = { sessionID: 'S', tools, system: [], messages: pairMessages(history), options: {} };
      for (const fn of hooks.context) await fn(event);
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

const traces = [];
let frontier = [''];
for (let n = 1; n <= length; n++) {
  frontier = frontier.flatMap((t) => [...ALPHABET].map((c) => t + c));
  for (const t of frontier) traces.push(t);
}
const oracle = spawnSync(root + 'formal/.lake/build/bin/oracle', [design], {
  input: traces.join('\n') + '\n', encoding: 'utf8', maxBuffer: 1 << 30,
});
if (oracle.status !== 0) throw Error('The oracle failed. Run lake build oracle in formal/.');
const expected = oracle.stdout.trimEnd().split('\n');
if (expected.length !== traces.length) throw Error('The oracle returned the wrong number of lines.');

let mismatches = 0;
for (let i = 0; i < traces.length; i++) {
  const actual = await (paired ? runPair : run)(traces[i]);
  if (actual !== expected[i]) {
    if (mismatches < 5) console.error(`${traces[i]}: plugin ${actual} | model ${expected[i]}`);
    mismatches++;
  }
}
console.log(`${design}: ${traces.length} sequences up to length ${length}, ${mismatches} mismatches`);
process.exitCode = mismatches ? 1 : 0;

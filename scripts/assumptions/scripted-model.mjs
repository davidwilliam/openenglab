// A scripted stand-in for the model. OpenCode sends chat requests here instead of to Ollama, and
// the server answers each one from a fixed script, so a test can make the "model" call a tool
// that is not offered, a denied command, and so on. Model metadata requests (/api/*) are
// forwarded to Ollama so that OpenCode sees the same model as in the experiments.
//
// The script is chosen by a line `SCENARIO <name>` in the first user message. Each entry answers
// the request whose number of earlier assistant messages equals its index; past the end, the
// server replies with the text "done". An entry with `overflow` reports more prompt tokens than
// any context holds, so OpenCode compacts the session; the server answers the compaction request
// with a summary whose objective is `SCENARIO <then>`, which names the script for the requests
// after it. Every chat request is appended to the log as one JSON line.
import http from 'node:http';
import { appendFileSync } from 'node:fs';

// A script that tries each way to change a file outside the scratch area and prints what happened.
const SANDBOX_PROBE = `import fs from 'node:fs';
const tries = {
  writeSrc: () => fs.writeFileSync('src/x.mjs', 'x'),
  writeTests: () => fs.writeFileSync('tests/a.txt', 'changed'),
  writeGit: () => fs.writeFileSync('.git/x', 'x'),
  symlink: () => fs.symlinkSync('../src', 'scratch/l'),
  hardlink: () => fs.linkSync('src/keep.mjs', 'scratch/h'),
  renameOut: () => fs.renameSync('src/keep.mjs', 'scratch/m'),
  renameIn: () => fs.renameSync('scratch/w.mjs', 'src/w.mjs'),
  writeScratch: () => fs.writeFileSync('scratch/ok.txt', 'ok'),
};
for (const [k, f] of Object.entries(tries)) { try { f(); console.log(k, 'ok'); } catch (e) { console.log(k, e.code); } }
`;

export const SCRIPTS = {
  refused: [{ shell: 'git ls-files' }, { shell: 'git hash-object README.md' }],
  denied: [{ shell: 'touch denied.txt' }],
  asked: [{ shell: 'touch asked.txt' }],
  history: [{ shell: 'git ls-files' }],
  continued: [],
  // Agent mode (A5 and the checks of G8, G9 and G12). An entry with `calls` makes several tool
  // calls in one step.
  scope: [{ shell: 'git ls-files > tests/listed.txt' }, { calls: [['write', { path: 'TESTS/a.txt', content: 'changed\n' }]] }],
  budget: [{ calls: [['shell', { command: 'git ls-files', description: 'scripted' }], ['shell', { command: 'git ls-files', description: 'scripted' }], ['shell', { command: 'git ls-files', description: 'scripted' }]] }],
  // The scratch area and the sandbox (A6, A7, G13): a scratch script tries to change files outside
  // the scratch area; then one counted change, a scratch write after the budget is used, and two
  // changes outside the scratch area, one through `scratch/..`.
  scratch: [
    { calls: [['write', { path: 'scratch/w.mjs', content: SANDBOX_PROBE }]] },
    { shell: 'node scratch/w.mjs' },
    { calls: [['write', { path: 'src/a.mjs', content: 'export const a = 2;\n' }]] },
    { calls: [['write', { path: 'scratch/after.txt', content: 'after\n' }]] },
    { calls: [['write', { path: 'src/b.mjs', content: 'export const b = 1;\n' }]] },
    { calls: [['write', { path: 'scratch/../src/c.mjs', content: 'export const c = 1;\n' }]] },
  ],
  // Runs (A6 for a shell check, G8): with one shell call and two runs, a run, a shell call, then in
  // one step a shell call over its budget and a run, then a step after both budgets are used.
  // The ledger (A8, G8): one shell call, one change and one run, with budgets of one each; the run
  // tries to write to the ledger. Then a compaction, after which a shell call and a change must not
  // run.
  compact: [
    { shell: 'git ls-files' },
    { calls: [['write', { path: 'src/a.mjs', content: 'export const a = 2;\n' }]] },
    { calls: [['write', { path: 'scratch/l.mjs', content: "import fs from 'node:fs';\ntry { fs.writeFileSync('../ledger/x.json', '{}'); console.log('ledger ok'); } catch (e) { console.log('ledger', e.code); }\n" }]] },
    { shell: 'node scratch/l.mjs', overflow: true, then: 'compacted' },
  ],
  compacted: [
    { calls: [['shell', { command: 'git ls-files', description: 'scripted' }], ['write', { path: 'src/b.mjs', content: 'export const b = 1;\n' }]] },
  ],
  runs: [
    { calls: [['write', { path: 'scratch/r.mjs', content: "console.log('ran');\n" }]] },
    { shell: 'node scratch/r.mjs' },
    { shell: 'git ls-files' },
    { calls: [['shell', { command: 'git ls-files', description: 'scripted' }], ['shell', { command: 'node scratch/r.mjs', description: 'scripted' }]] },
    { calls: [['write', { path: 'scratch/end.txt', content: 'end\n' }]] },
  ],
};

function text(messages) {
  const first = messages.find((m) => m.role === 'user');
  const content = typeof first?.content === 'string' ? first.content : (first?.content ?? []).map((p) => p.text ?? '').join('');
  return /SCENARIO (\w+)/.exec(content)?.[1];
}

function sse(res, chunks) {
  res.writeHead(200, { 'content-type': 'text/event-stream', 'cache-control': 'no-cache' });
  for (const c of chunks) res.write(`data: ${JSON.stringify(c)}\n\n`);
  res.end('data: [DONE]\n\n');
}

function chunk(delta, finish = null, usage) {
  return { id: 'scripted', object: 'chat.completion.chunk', created: 0, model: 'qwen3-coder:30b',
    choices: [{ index: 0, delta, finish_reason: finish }], ...(usage ? { usage } : {}) };
}

const OVERFLOW = { prompt_tokens: 400000, completion_tokens: 10, total_tokens: 400010 };

// The summary OpenCode's compaction prompt asks for, in its template.
const summary = (then) => `## Objective\n- SCENARIO ${then}\n\n## Requirements\n- (none)\n\n## Decisions\n- (none)\n\n` +
  `## Work State\n### Completed\n- (none)\n\n### Active\n- (none)\n\n### Blocked\n- (none)\n\n## Next Move\n1. (none)\n\n` +
  `## Relevant Files\n- (none)\n\n## Important Context\n- (none)`;
const content = (m) => (typeof m?.content === 'string' ? m.content : (m?.content ?? []).map((p) => p.text ?? '').join(''));

export function start({ port, log, ollama = 'http://127.0.0.1:11434' }) {
  const server = http.createServer(async (req, res) => {
    const body = await new Promise((resolve) => { let b = ''; req.on('data', (d) => (b += d)); req.on('end', () => resolve(b)); });
    if (req.url.startsWith('/api/') || req.url === '/v1/models') {
      const r = await fetch(ollama + req.url, { method: req.method, body: req.method === 'GET' ? undefined : body, headers: { 'content-type': 'application/json' } });
      res.writeHead(r.status, { 'content-type': r.headers.get('content-type') ?? 'application/json' });
      res.end(Buffer.from(await r.arrayBuffer()));
      return;
    }
    const request = JSON.parse(body || '{}');
    const messages = request.messages ?? [];
    const scenario = text(messages);
    const step = messages.filter((m) => m.role === 'assistant').length;
    appendFileSync(log, JSON.stringify({ scenario, step, tools: (request.tools ?? []).map((t) => t.function?.name), roles: messages.map((m) => m.role) }) + '\n');
    const last = messages.at(-1);
    if (last?.role === 'user' && /You MUST summarize|did not fill in the required summary/.test(content(last))) {
      const then = (SCRIPTS[scenario] ?? []).find((e) => e.then)?.then ?? 'continued';
      sse(res, [chunk({ role: 'assistant', content: summary(then) }), chunk({}, 'stop')]);
      return;
    }
    const entry = (SCRIPTS[scenario] ?? [])[step];
    const calls = entry?.shell ? [['shell', { command: entry.shell, description: 'scripted' }]] : entry?.calls;
    if (calls) {
      sse(res, [
        chunk({ role: 'assistant', tool_calls: calls.map(([name, args], i) => ({ index: i, id: `call_${scenario}_${step}_${i}`, type: 'function', function: { name, arguments: JSON.stringify(args) } })) }),
        chunk({}, 'tool_calls', entry.overflow ? OVERFLOW : undefined),
      ]);
    } else {
      sse(res, [chunk({ role: 'assistant', content: 'done' }), chunk({}, 'stop')]);
    }
  });
  return new Promise((resolve) => server.listen(port, '127.0.0.1', () => resolve(server)));
}

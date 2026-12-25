// A scripted stand-in for the model. OpenCode sends chat requests here instead of to Ollama, and
// the server answers each one from a fixed script, so a test can make the "model" call a tool
// that is not offered, a denied command, and so on. Model metadata requests (/api/*) are
// forwarded to Ollama so that OpenCode sees the same model as in the experiments.
//
// The script is chosen by a line `SCENARIO <name>` in the first user message. Each entry answers
// the request whose number of earlier assistant messages equals its index; past the end, the
// server replies with the text "done". Every chat request is appended to the log as one JSON line.
import http from 'node:http';
import { appendFileSync } from 'node:fs';

export const SCRIPTS = {
  refused: [{ shell: 'git ls-files' }, { shell: 'git hash-object README.md' }],
  denied: [{ shell: 'touch denied.txt' }],
  asked: [{ shell: 'touch asked.txt' }],
  history: [{ shell: 'git ls-files' }],
  continued: [],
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

function chunk(delta, finish = null) {
  return { id: 'scripted', object: 'chat.completion.chunk', created: 0, model: 'qwen3-coder:30b',
    choices: [{ index: 0, delta, finish_reason: finish }] };
}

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
    const entry = (SCRIPTS[scenario] ?? [])[step];
    if (entry?.shell) {
      sse(res, [
        chunk({ role: 'assistant', tool_calls: [{ index: 0, id: `call_${step}`, type: 'function', function: { name: 'shell', arguments: JSON.stringify({ command: entry.shell, description: 'scripted' }) } }] }),
        chunk({}, 'tool_calls'),
      ]);
    } else {
      sse(res, [chunk({ role: 'assistant', content: 'done' }), chunk({}, 'stop')]);
    }
  });
  return new Promise((resolve) => server.listen(port, '127.0.0.1', () => resolve(server)));
}

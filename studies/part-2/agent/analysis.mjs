// Descriptive analysis of the agent study, beyond the frozen scorer in study.mjs: calls refused
// after a budget was used up, failed changes, and markup in the first reply.
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
const root = join(new URL('.', import.meta.url).pathname, process.argv[2] ?? 'study', 'runs');
const out = { constrained: {}, control: {} };
for (const d of readdirSync(root).sort()) {
  const r = JSON.parse(readFileSync(join(root, d, 'result.json'), 'utf8'));
  const tools = readFileSync(join(root, d, 'events.jsonl'), 'utf8').split('\n').flatMap((l) => { try { const e = JSON.parse(l); return e.type === 'tool_use' ? [e.part] : []; } catch { return []; } });
  const a = out[r.arm];
  const add = (k, n = 1) => (a[k] = (a[k] ?? 0) + n);
  add('sessions');
  add('refusedAfterBudget', tools.filter((t) => /not available for this request/.test(String(t.state?.error ?? ''))).length);
  add('failedChanges', tools.filter((t) => ['edit', 'write'].includes(t.tool) && t.state?.status === 'error' && !/not available|PCM/.test(String(t.state?.error ?? ''))).length);
  add('sessionsWithAFailedChange', tools.some((t) => ['edit', 'write'].includes(t.tool) && t.state?.status === 'error' && !/not available|PCM/.test(String(t.state?.error ?? ''))) ? 1 : 0);
  add('noToolCall', tools.length === 0 ? 1 : 0);
  add('sessionsWithBlockedCalls', r.blocked > 0 ? 1 : 0);
  add('shellCalls', tools.filter((t) => t.tool === 'shell').length);
  if (!r.success) (a.failures ??= []).push(`${d}: ${r.verdict}`);
}
console.log(JSON.stringify(out, null, 1));

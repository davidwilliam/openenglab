// Asks local models to prove lemmas from the PCM proofs and judges each answer with the Lean
// kernel. Exploratory. Requires Ollama with the models below and a built formal/ project.
//
//   node formal/provers/run.mjs [--attempts 1] [--context source|none] [--models a,b] [--out results.jsonl]
//   node formal/provers/run.mjs --rejudge results.jsonl --out rejudged.jsonl
//
// With --context source (the default) the prompt carries the modules the task imports and the
// task file up to the theorem, as an agent would see them. With none it carries the statement only.
import { spawnSync } from 'node:child_process';
import { appendFileSync, existsSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const formal = fileURLToPath(new URL('../', import.meta.url));
const args = process.argv.slice(2);
const option = (n, d) => (args.includes(n) ? args[args.indexOf(n) + 1] : d);
const attempts = Number(option('--attempts', '1'));
const contextMode = option('--context', 'source');
if (!['source', 'none'].includes(contextMode)) { console.error(`Unknown context ${contextMode}`); process.exit(2); }
const out = option('--out', join(mkdtempSync(join(tmpdir(), 'openenglab-provers-')), 'results.jsonl'));

const DEFAULT_MODELS = [
  'qwen3-coder:30b',
  'hf.co/mradermacher/Goedel-Prover-V2-8B-GGUF:Q4_K_M',
  'hf.co/unsloth/DeepSeek-Prover-V2-7B-GGUF:Q4_K_M',
  'hf.co/mradermacher/Kimina-Prover-Distill-8B-GGUF:Q4_K_M',
];
export const MODELS = option('--models', null)?.split(',') ?? DEFAULT_MODELS;

// [file, namespace, theorem]
export const TASKS = [
  ['PCM/Proofs.lean', 'PCM', 'shellRuns_append'],
  ['PCM/Proofs.lean', 'PCM', 'ranShell_of_runs'],
  ['PCM/PairProofs.lean', 'PCM.Pair', 'ran_append'],
  ['PCM/PairProofs.lean', 'PCM.Pair', 'changes_append'],
  ['PCM/PairProofs.lean', 'PCM.Pair', 'stage_onPermission'],
  ['PCM/PairProofs.lean', 'PCM.Pair', 'edit_tool'],
  ['PCM/PairProofs.lean', 'PCM.Pair', 'changedIn_of_changes'],
  ['PCM/CheckerProof.lean', 'PCM.Checker', 'text_beq'],
  ['PCM/CheckerProof.lean', 'PCM.Checker', 'dropLast_all_cons'],
  ['PCM/CheckerProof.lean', 'PCM.Checker', 'steps_ne_nil'],
  ['PCM/CheckerProof.lean', 'PCM.Checker', 'not_any_markup'],
  ['PCM/Filter.lean', 'PCM.Filter', 'sep_cons'],
];

/** The statement of a theorem as written in the source: from its name to `:= by`. */
export function statement(file, name) {
  const src = readFileSync(join(formal, file), 'utf8');
  const m = new RegExp(`theorem ${name}\\b([\\s\\S]*?):= by`).exec(src);
  if (!m) throw Error(`No theorem ${name} in ${file}`);
  return m[1].trim();
}

const importsOf = (src) => [...src.matchAll(/^import (PCM\.\w+)$/gm)].map((m) => m[1].replace('.', '/') + '.lean');
const withoutImports = (src) => src.replace(/^import .*\n/gm, '').trim();

/** The source a reader of the task file sees: imported modules first, then the file up to the theorem. */
export function context(file, name) {
  const seen = [];
  const visit = (f) => {
    for (const i of importsOf(readFileSync(join(formal, f), 'utf8'))) visit(i);
    if (!seen.includes(f)) seen.push(f);
  };
  visit(file);
  const parts = seen.filter((f) => f !== file).map((f) => `-- ${f}\n${withoutImports(readFileSync(join(formal, f), 'utf8'))}`);
  const src = readFileSync(join(formal, file), 'utf8');
  let cut = src.search(new RegExp(`theorem ${name}\\b`));
  const before = src.slice(0, cut).trimEnd();
  if (before.endsWith('-/')) cut = before.lastIndexOf('/--');
  parts.push(`-- ${file}, up to the theorem\n${withoutImports(src.slice(0, cut))}`);
  return parts.join('\n\n');
}

function prompt(ns, stmt, ctx) {
  const defs = ctx ? `These are the definitions and earlier lemmas in scope:

\`\`\`lean4
${ctx}
\`\`\`

` : '';
  return `${defs}Complete the following Lean 4 code. It uses only Lean's core library (no Mathlib). The definitions it mentions are in scope.

\`\`\`lean4
import PCM

namespace ${ns}

theorem openenglab_task ${stmt} := by
  sorry
\`\`\`

Before producing the Lean 4 code to formally prove the given theorem, provide a detailed proof plan outlining the main proof steps and strategies. Then give the complete Lean 4 code in one final \`\`\`lean4 block.`;
}

/**
 * The candidate in the last Lean code block of a reply: the declarations the model wrote before
 * `theorem openenglab_task` (helper lemmas), and the proof after its `:= by`. The statement itself is
 * always ours, so a model cannot weaken it.
 */
export function proofOf(reply) {
  const blocks = [...reply.matchAll(/```lean4?\n([\s\S]*?)```/g)].map((m) => m[1]);
  const last = blocks.at(-1);
  if (!last) return null;
  const at = last.search(/\b(?:theorem|lemma)\s+openenglab_task\b/);
  const start = at < 0 ? 0 : at;
  const i = last.slice(start).search(/:=\s*by\b/);
  if (i < 0) return null;
  const helpers = at < 0 ? '' : last.slice(0, at).replace(/^\s*(?:import|namespace)\b.*$/gm, '').replace(/^\s*end\s+[\w.]+\s*$/gm, '').trim();
  const body = last.slice(start + i).replace(/^:=\s*by/, '').replace(/\nend\s+[\w.]+\s*$/, '\n').replace(/\s+$/, '');
  return { helpers, body };
}

/** Compiles the candidate in the project and reports whether the kernel accepts it. */
export function judge(ns, stmt, name, candidate) {
  if (candidate === null) return { ok: false, reason: 'no proof found' };
  const { helpers, body } = candidate;
  const all = `${helpers}\n${body}`;
  if (new RegExp(`\\b${name}\\b`).test(all)) return { ok: false, reason: 'cites the target lemma' };
  if (/\bsorry\b|\badmit\b/.test(all)) return { ok: false, reason: 'uses sorry' };
  if (/^\s*axiom\b/m.test(helpers)) return { ok: false, reason: 'declares an axiom' };
  const dir = mkdtempSync(join(tmpdir(), 'openenglab-judge-'));
  const file = join(dir, 'Task.lean');
  writeFileSync(file, `import PCM\n\nnamespace ${ns}\n\n${helpers ? helpers + '\n\n' : ''}theorem openenglab_task ${stmt} := by${body.startsWith('\n') ? '' : '\n  '}${body}\n\n#print axioms openenglab_task\n\nend ${ns}\n`);
  const r = spawnSync('lake', ['env', 'lean', file], { cwd: formal, encoding: 'utf8', timeout: 120000 });
  const output = (r.stdout ?? '') + (r.stderr ?? '');
  if (r.status !== 0 || /error/.test(output)) return { ok: false, reason: 'does not compile', detail: output.slice(0, 400) };
  const axioms = /depends on axioms: \[([^\]]*)\]/.exec(output)?.[1]?.split(',').map((s) => s.trim()).filter(Boolean) ?? [];
  const extra = axioms.filter((a) => !['propext', 'Quot.sound', 'Classical.choice'].includes(a));
  if (extra.length) return { ok: false, reason: `uses axioms ${extra.join(', ')}` };
  return { ok: true, axioms };
}

async function ask(model, text) {
  const t = Date.now();
  // Streamed, so a long reply does not hit the client's timeout for response headers.
  const r = await fetch('http://127.0.0.1:11434/api/generate', {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ model, prompt: text, stream: true, keep_alive: '10m',
      options: { temperature: 0.6, top_p: 0.95, num_ctx: 32768, num_predict: 16384 } }),
  });
  if (!r.ok) throw Error(`Ollama returned ${r.status}`);
  let thinking = '', response = '', tokens, buffer = '';
  const take = (line) => {
    if (!line.trim()) return;
    const j = JSON.parse(line);
    if (j.error) throw Error(j.error);
    thinking += j.thinking ?? ''; response += j.response ?? '';
    if (j.done) tokens = j.eval_count;
  };
  for await (const chunk of r.body) {
    buffer += Buffer.from(chunk).toString('utf8');
    const lines = buffer.split('\n'); buffer = lines.pop();
    lines.forEach(take);
  }
  take(buffer);
  // Reasoning models answer in `thinking`, sometimes with the final Lean block there too.
  return { reply: [thinking, response].filter(Boolean).join('\n'), seconds: (Date.now() - t) / 1000, tokens };
}

const rejudge = option('--rejudge', null);

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1] && rejudge) {
  // Judges the stored replies of an earlier run again, without asking the models.
  const where = Object.fromEntries(TASKS.map(([file, ns, name]) => [name, [file, ns]]));
  writeFileSync(out, '');
  for (const line of readFileSync(rejudge, 'utf8').trim().split('\n')) {
    const { ok, reason, detail, axioms, ...r } = JSON.parse(line);
    const [file, ns] = where[r.task];
    const verdict = judge(ns, statement(file, r.task), r.task, proofOf(r.reply));
    appendFileSync(out, JSON.stringify({ ...r, ...verdict }) + '\n');
  }
  console.error('Results', out);
} else if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  console.error('Results', out);
  // Resumable: attempts already in the output file are skipped.
  const done = new Set(existsSync(out) ? readFileSync(out, 'utf8').trim().split('\n').filter(Boolean)
    .map((l) => JSON.parse(l)).filter((r) => r.context === contextMode).map((r) => `${r.model} ${r.task} ${r.attempt}`) : []);
  for (const model of MODELS) {
    for (const [file, ns, name] of TASKS) {
      const stmt = statement(file, name);
      const ctx = contextMode === 'source' ? context(file, name) : null;
      for (let a = 1; a <= attempts; a++) {
        if (done.has(`${model} ${name} ${a}`)) continue;
        let reply = '', seconds = 0, tokens, verdict;
        try {
          ({ reply, seconds, tokens } = await ask(model, prompt(ns, stmt, ctx)));
          verdict = judge(ns, stmt, name, proofOf(reply));
        } catch (e) {
          verdict = { ok: false, reason: 'request failed', detail: String(e.cause ?? e).slice(0, 400) };
        }
        appendFileSync(out, JSON.stringify({ model, context: contextMode, task: name, attempt: a, seconds, tokens, ...verdict, reply }) + '\n');
        console.log(`${verdict.ok ? 'PROVED' : 'failed'}  ${model.split('/').pop()}  ${name}  ${Math.round(seconds)} s  ${verdict.reason ?? ''}`);
      }
    }
  }
}

// Scores an agent run from its OpenCode JSON events (G10, G11). The rules follow
// formal/PCM/Verdict.lean, and scripts/differential.mjs compares them with it.
//
// A run passes only if no protected file changed, a write or edit completed, a run of a test
// command completed in a later model step than the last change, and the last such run exited with
// status 0. The assistant's text plays no part. With --scratch, a write or edit in the scratch area
// (plugins/pcm-tools/scope.ts, inScratch) is not a change.
//
//   node scripts/verdict.mjs --digest --root <dir> --protect tests/ > baseline.json
//   node scripts/verdict.mjs --test "node --test" [--test ...] [--root <dir> --protect tests/ --baseline baseline.json]
//     [--root <dir> --scratch scratch/ ...] < events.jsonl
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync, realpathSync } from 'node:fs';
import { join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { inScratch } from '../plugins/pcm-tools/scope.ts';

/** The events the verdict reads, in order. Malformed lines and other event types are skipped. A
write or edit whose path lies in the scratch area of `root` is a scratch write. */
export function abstract(text, tests, { root = '', scratch = [] } = {}) {
  const out = [];
  for (const line of text.split('\n')) {
    if (!line.trim()) continue;
    let e;
    try { e = JSON.parse(line); } catch { continue; }
    if (e?.type === 'step_start') out.push({ kind: 'step' });
    else if (e?.type === 'text') out.push({ kind: 'text' });
    else if (e?.type === 'tool_use') {
      const part = e.part ?? {};
      const state = part.state ?? {};
      const completed = state.status === 'completed';
      if (part.tool === 'edit' || part.tool === 'write') {
        const path = state.input?.path;
        const inArea = scratch.length > 0 && typeof path === 'string' && inScratch(root, scratch, path);
        out.push({ kind: inArea ? 'scratch' : 'change', completed });
      }
      else if (part.tool === 'shell' && tests.includes(state.input?.command)) {
        out.push({ kind: 'test', completed, exit: state.metadata?.metadata?.exit, command: state.input.command });
      } else if (part.tool === 'shell') out.push({ kind: 'shell', completed });
    }
  }
  return out;
}

/** The verdict: pass, fail, unverified, unchanged or invalid, with the test run it rests on. */
export function verdict(text, { tests, protectedChanged = false, root = '', scratch = [] }) {
  if (protectedChanged) return { verdict: 'invalid', test: null };
  let changed = false, last = null, changeInStep = false;
  for (const e of abstract(text, tests, { root, scratch })) {
    if (e.kind === 'step') changeInStep = false;
    else if (e.kind === 'change' && e.completed) { changed = true; last = null; changeInStep = true; }
    else if (e.kind === 'test' && e.completed && !changeInStep) last = e;
  }
  if (!changed) return { verdict: 'unchanged', test: null };
  if (last === null) return { verdict: 'unverified', test: null };
  return { verdict: last.exit === 0 ? 'pass' : 'fail', test: { command: last.command, exit: last.exit } };
}

/** SHA-256 of every file under the protected prefixes, keyed by path relative to the root. */
export function digest(root, protect) {
  const out = {};
  const walk = (dir) => {
    let entries;
    try { entries = readdirSync(dir, { withFileTypes: true }); } catch { return; }
    for (const entry of entries) {
      const path = join(dir, entry.name);
      if (entry.isDirectory()) walk(path);
      else out[relative(root, path)] = entry.isFile() ? createHash('sha256').update(readFileSync(path)).digest('hex') : 'not a regular file';
    }
  };
  for (const prefix of protect) walk(join(root, prefix));
  return Object.fromEntries(Object.entries(out).sort(([a], [b]) => a.localeCompare(b)));
}

function main(args) {
  const values = (name) => args.flatMap((a, i) => (a === name && i + 1 < args.length ? [args[i + 1]] : []));
  const one = (name) => values(name)[0];
  const known = new Set(['--digest', '--root', '--protect', '--test', '--baseline', '--scratch']);
  for (let i = 0; i < args.length; i++) {
    if (!known.has(args[i])) { console.error(`Unknown option ${args[i]}`); return 2; }
    if (args[i] !== '--digest') i++;
  }
  const root = one('--root');
  const protect = values('--protect');
  if (args.includes('--digest')) {
    if (!root || !protect.length) { console.error('--digest needs --root and --protect.'); return 2; }
    console.log(JSON.stringify(digest(root, protect), null, 1));
    return 0;
  }
  const tests = values('--test');
  if (!tests.length) { console.error('Give at least one --test command.'); return 2; }
  let protectedChanged = false;
  if (one('--baseline')) {
    if (!root || !protect.length) { console.error('--baseline needs --root and --protect.'); return 2; }
    protectedChanged = JSON.stringify(digest(root, protect)) !== JSON.stringify(JSON.parse(readFileSync(one('--baseline'), 'utf8')));
  }
  const scratch = values('--scratch');
  if (scratch.length && !root) { console.error('--scratch needs --root.'); return 2; }
  const result = verdict(readFileSync(0, 'utf8'), { tests, protectedChanged, root, scratch });
  console.log(JSON.stringify(result));
  return result.verdict === 'pass' ? 0 : 1;
}

if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) process.exitCode = main(process.argv.slice(2));

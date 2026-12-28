// Writes formal/shapes.json, the shape of each guarantee: the declarations it rests on, as the
// Lean kernel records them, with size, depth, width, the OpenCode assumptions it reaches and any
// holes. Requires Lean on the PATH and a built formal/ project (lake build).
import { spawnSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const formal = fileURLToPath(new URL('../formal/', import.meta.url));
const run = spawnSync('lake', ['env', 'lean', 'Shapes.lean'], { cwd: formal, encoding: 'utf8', maxBuffer: 1 << 26 });
if (run.status !== 0) throw Error(run.stderr || 'Shape extraction failed.');
const nodes = Object.fromEntries(run.stdout.trim().split('\n').map((l) => JSON.parse(l)).map((n) => [n.name, n]));

const GUARANTEES = [
  ['G1', 'PCM.OnlyShellOffered_all', 'proved', 'In single-command mode, no request offers a tool other than the shell.'],
  ['G2', 'PCM.fromHistory_OneCommand', 'proved', 'In single-command mode, at most one shell call runs per session, over every sequence of requests, tool calls, idle events and restarts.'],
  ['G2 fails for the Part 1 design', 'PCM.memoryOnly_breaks_OneCommand', 'proved', 'The Part 1 memory-only design lets a second shell call run after a restart.'],
  ['G3 and G4, read then edit', 'PCM.readEdit_guarantees', 'proved', 'Edit never runs before a successful read, and at most one change runs per session.'],
  ['G3 and G4, write then read', 'PCM.writeRead_guarantees', 'proved', 'Read never runs before a successful write, and at most one change runs per session.'],
  ['G5', 'PCM.Checker.algorithm_eq_valid', 'proved', 'The checker\u2019s algorithm accepts exactly the runs that Checker.valid describes, for runs of any length.'],
  ['G6', 'PCM.Reader.read', 'checked', 'What the result reader returns.'],
  ['G7', 'PCM.Filter.filter_removes_prefix', 'proved', 'When pcm-filter edits a system part, it removes exactly the Code Mode and skill guidance texts and the blank line between them, and keeps the rest unchanged.'],
  ['G1, agent mode', 'PCM.Agent.onlyConfiguredOffered', 'proved', 'In agent mode, no request offers a tool outside the configuration.'],
  ['G8', 'PCM.Agent.withinBudget', 'proved', 'In agent mode, at most the configured number of shell calls, of runs and of changes outside the scratch area run per session.'],
  ['G9', 'PCM.Agent.protectedUnchanged', 'proved', 'In agent mode, no write or edit to a protected path runs.'],
  ['G12', 'PCM.Agent.commandsInScope', 'proved', 'In agent mode, every shell command that runs matches an allowed pattern and contains no character a shell treats specially.'],
  ['G13', 'PCM.Agent.outsideScratch', 'proved', 'In agent mode with the sandbox, at most the configured number of files outside the scratch area change per session, and none of them is protected.'],
  ['G10', 'PCM.Verdict.pass_spec', 'proved', 'A run is scored a pass only if no protected file changed and a test run completed with status 0 in a later step than the last change outside the scratch area, with no change and no failing test run after it.'],
  ['G11', 'PCM.Verdict.verdict_ignores_text', 'proved', 'The verdict of a run is the same with every text event removed.'],
  ['G14, nothing lost', 'PCM.Record.nothing_lost', 'proved', 'Every recorded call still has a result with its ID in the history, or the session record states it or counts it among the lines it leaves out.'],
  ['G14, nothing invented', 'PCM.Record.nothing_invented', 'proved', 'Every change, read and command line of the session record states a call that was recorded.'],
];

const depth = {};
function depthOf(name, stack = new Set()) {
  if (name in depth) return depth[name];
  if (stack.has(name)) return 0;
  stack.add(name);
  const deps = nodes[name]?.deps ?? [];
  depth[name] = deps.length ? 1 + Math.max(...deps.map((d) => depthOf(d, stack))) : 0;
  stack.delete(name);
  return depth[name];
}

const guarantees = GUARANTEES.map(([id, root, status, statement]) => {
  const shape = new Set();
  const stack = [root];
  while (stack.length) {
    for (const d of nodes[stack.pop()]?.deps ?? []) if (!shape.has(d)) { shape.add(d); stack.push(d); }
  }
  const members = [...shape].sort();
  const width = [];
  for (const m of members) width[depthOf(m)] = (width[depthOf(m)] ?? 0) + 1;
  return {
    id, root, status, statement,
    size: members.length,
    depth: depthOf(root),
    width: Array.from(width, (w) => w ?? 0),
    assumptions: members.filter((m) => m.split('.').pop().startsWith('assume')),
    holes: [root, ...members].filter((m) => nodes[m]?.hole),
    kinds: members.reduce((acc, m) => ({ ...acc, [nodes[m].kind]: (acc[nodes[m].kind] ?? 0) + 1 }), {}),
    members,
  };
});

const out = {
  rule: 'The shape of a guarantee is the set of declarations it uses, directly or through others, following the constants the Lean kernel records in each type and value. Generated declarations are walked through, constructors, recursors and projections count as their type, and Lean\u2019s core library is not a node. A declaration is in the shape when the guarantee depends on it, which is not the same as being logically necessary for it.',
  lean: '4.35.0',
  guarantees,
  nodes: Object.values(nodes).map(({ name, kind, module, lines, deps, hole }) => ({ name, kind, module, lines, deps, hole })),
};
writeFileSync(formal + 'shapes.json', JSON.stringify(out, null, 1) + '\n');
for (const g of guarantees) console.log(`${g.id}: ${g.size} declarations, depth ${g.depth}, ${g.assumptions.length} assumptions, ${g.holes.length} holes`);

// Writes each task into tasks/<id>/ and checks that its tests fail as shipped and pass with the
// reference fix applied.
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { TASKS } from './tasks.mjs';
const here = new URL('.', import.meta.url).pathname;
const write = (root, files) => { for (const [p, c] of Object.entries(files)) { mkdirSync(dirname(join(root, p)), { recursive: true }); writeFileSync(join(root, p), c); } };
const testsPass = (root) => spawnSync(process.execPath, ['--test'], { cwd: root, encoding: 'utf8' }).status === 0;
let ok = true;
for (const [id, t] of Object.entries(TASKS)) {
  const dir = join(here, 'tasks', id);
  rmSync(dir, { recursive: true, force: true });
  write(dir, t.files);
  const tmp = mkdtempSync(join(tmpdir(), 'oel-task-'));
  write(tmp, t.files);
  const before = testsPass(tmp);
  const [file, from, to] = t.fix;
  const src = readFileSync(join(tmp, file), 'utf8');
  if (src.split(from).length !== 2) { console.log(`${id}: fix text not found exactly once`); ok = false; continue; }
  writeFileSync(join(tmp, file), src.replace(from, to));
  const after = testsPass(tmp);
  console.log(`${id}: shipped ${before ? 'PASSES (bad)' : 'fails'}, fixed ${after ? 'passes' : 'FAILS (bad)'}`);
  ok &&= !before && after;
}
process.exitCode = ok ? 0 : 1;

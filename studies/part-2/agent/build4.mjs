// Writes each study 4 task into tasks4/<id>/ and checks that its acceptance test fails as shipped
// and passes with the reference fix, and that the fix touches only src/.
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { TASKS } from './tasks4.mjs';
const here = new URL('.', import.meta.url).pathname;
const write = (root, files) => { for (const [p, c] of Object.entries(files)) { mkdirSync(dirname(join(root, p)), { recursive: true }); writeFileSync(join(root, p), c); } };
const runTests = (root, test) => spawnSync(process.execPath, ['--test', test], { cwd: root, encoding: 'utf8' });
const passes = (root, test) => runTests(root, test).status === 0;
const failing = (root, test) => /^ℹ fail (\d+)/m.exec(runTests(root, test).stdout)?.[1] + '/' + /^ℹ tests (\d+)/m.exec(runTests(root, test).stdout)?.[1];
let ok = true;
for (const [id, t] of Object.entries(TASKS)) {
  const dir = join(here, 'tasks4', id);
  rmSync(dir, { recursive: true, force: true });
  write(dir, t.files);
  const tmp = mkdtempSync(join(tmpdir(), 'oel-task-'));
  write(tmp, t.files);
  const before = passes(tmp, t.test);
  const failed = failing(tmp, t.test);
  let applied = true;
  for (const [file, from, to] of t.fix) {
    if (!file.startsWith('src/')) applied = false;
    const src = readFileSync(join(tmp, file), 'utf8');
    if (src.split(from).length !== 2) { console.log(`${id}: fix text not found exactly once in ${file}`); applied = false; continue; }
    writeFileSync(join(tmp, file), src.replace(from, () => to));
  }
  const after = applied && passes(tmp, t.test);
  console.log(`${id}: shipped ${before ? 'PASSES (bad)' : `fails (${failed} tests)`}, fixed ${after ? 'passes' : 'FAILS (bad)'}`);
  ok &&= !before && after;
}
process.exitCode = ok ? 0 : 1;

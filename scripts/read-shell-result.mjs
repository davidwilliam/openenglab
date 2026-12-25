import { readFileSync, realpathSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { checkRun } from './check-opencode-run.mjs';

// OpenCode 2.6.7 standalone JSONL. Never evaluate model text or retry a command.
export function readShellResult(expected, log) {
  if (!expected) throw Error('Supply the exact command as a single argument.');
  const check = checkRun(log, ['shell'], { sequential: true });
  if (!check.ok) throw Error(check.message);
  const events = log.split(/\r?\n/).filter(line => line.trim()).map(line => JSON.parse(line));
  const state = events.find(e => e.type === 'tool_use').part.state;
  if (state.input?.command !== expected) throw Error('The shell command did not match the request.');
  const meta = state.metadata?.metadata;
  if (meta?.exit !== 0 || meta.truncated !== false || typeof state.output !== 'string')
    throw Error('Expected a successful shell event with complete output.');
  const text = events.filter(e => e.type === 'text').map(e => e.part.text).join('');
  // One Markdown code block around the whole reply is formatting, not content.
  const fenced = /^```[^\n]*\n([\s\S]*?)\n?```\s*$/.exec(text);
  const reply = fenced ? fenced[1] : text;
  const reference = state.output === '(no output, exit code 0)' ? 'No output.' : state.output;
  return {
    command: expected, exit: meta.exit, output: state.output,
    replyMatches: reply.replace(/\n+$/, '') === reference.replace(/\n+$/, ''),
  };
}

// Older Node versions have no import.meta.main. Resolve symlinks, as Node does for the module URL.
if (process.argv[1] && import.meta.url === pathToFileURL(realpathSync(process.argv[1])).href) {
  try {
    if (process.argv.length !== 3) throw Error('Usage: node scripts/read-shell-result.mjs "command" < events.jsonl');
    console.log(JSON.stringify(readShellResult(process.argv[2], readFileSync(0, 'utf8')), null, 2));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}

// The checks pcm-tools applies in tool.execute.before, to the raw input of a call. Each function
// follows its definition in formal/PCM/Scope.lean; scripts/differential.mjs compares them.

const SAFE = /^[A-Za-z0-9\-_.\/:,+@%]$/;

function same(a: ReadonlyArray<string>, b: ReadonlyArray<string>) {
  return a.length === b.length && a.every((x, i) => x === b[i]);
}

const words = (s: string) => s.split(" ");

type Pattern = { fixed: string[]; rest: boolean };

function parse(p: string): Pattern {
  const ws = words(p);
  return ws[ws.length - 1] === "*" ? { fixed: ws.slice(0, -1), rest: true } : { fixed: ws, rest: false };
}

function matchesWords(p: Pattern, ws: string[]) {
  if (!same(ws.slice(0, p.fixed.length), p.fixed)) return false;
  return p.rest ? ws.slice(p.fixed.length).every((w) => !w.startsWith("-")) : ws.length === p.fixed.length;
}

/** A command made of safe characters and single spaces whose words match a pattern. */
export function allowed(patterns: ReadonlyArray<string>, cmd: string) {
  return (
    [...cmd].every((c) => c === " " || SAFE.test(c)) &&
    words(cmd).every((w) => w !== "") &&
    patterns.some((p) => matchesWords(parse(p), words(cmd)))
  );
}

const lower = (s: string) => s.replace(/[A-Z]/g, (c) => c.toLowerCase());

function segments(p: string): string[] | null {
  let segs: string[] | null = [];
  for (const seg of p.split("/")) {
    if (segs === null) break;
    if (seg === "" || seg === ".") continue;
    if (seg === "..") segs = segs.length ? segs.slice(0, -1) : null;
    else segs = [...segs, seg];
  }
  return segs;
}

function resolved(root: string, p: string) {
  return segments(lower(p.startsWith("/") ? p : root + "/" + p));
}

/** A path that, resolved against the root, lies under the root and under a protected prefix, or
 * that contains a character outside ASCII. */
export function isProtected(root: string, protect: ReadonlyArray<string>, p: string) {
  if ([...p].some((c) => c.codePointAt(0)! >= 128)) return true;
  const segs = resolved(root, p);
  const rs = segments(lower(root));
  if (segs === null || rs === null) return false;
  return (
    same(segs.slice(0, rs.length), rs) &&
    protect.some((q) => {
      const qs = segments(lower(q));
      return qs !== null && qs.length > 0 && same(segs.slice(rs.length).slice(0, qs.length), qs);
    })
  );
}

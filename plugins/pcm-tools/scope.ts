// The checks pcm-tools applies in tool.execute.before, to the raw input of a call. Each function
// follows its definition in formal/PCM/Scope.lean; scripts/differential.mjs compares them.

const SAFE = /^[A-Za-z0-9\-_.\/:,+@%]$/;

function same(a: ReadonlyArray<string>, b: ReadonlyArray<string>) {
  return a.length === b.length && a.every((x, i) => x === b[i]);
}

const words = (s: string) => s.split(" ");

type Pattern = { fixed: string[]; rest: boolean; last: string | null };

function parse(p: string): Pattern {
  const ws = words(p);
  const w = ws[ws.length - 1];
  if (w === "*") return { fixed: ws.slice(0, -1), rest: true, last: null };
  if (w.endsWith("*")) return { fixed: ws.slice(0, -1), rest: false, last: [...w].slice(0, -1).join("") };
  return { fixed: ws, rest: false, last: null };
}

// A word that extends the prefix q and has no `..` segment.
const extendsPrefix = (q: string, w: string) =>
  w.startsWith(q) && [...q].length < [...w].length && w.split("/").every((s) => s !== "..");

function matchesWords(p: Pattern, ws: string[]) {
  if (!same(ws.slice(0, p.fixed.length), p.fixed)) return false;
  const after = ws.slice(p.fixed.length);
  if (p.last !== null) return after.length === 1 && extendsPrefix(p.last, after[0]);
  return p.rest ? after.every((w) => !w.startsWith("-")) : ws.length === p.fixed.length;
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

/** A path of ASCII characters that, resolved against the root without lower-casing, lies strictly
 * below the root and a scratch prefix. */
export function inScratch(root: string, scratch: ReadonlyArray<string>, p: string) {
  if ([...p].some((c) => c.codePointAt(0)! >= 128)) return false;
  const segs = segments(p.startsWith("/") ? p : root + "/" + p);
  const rs = segments(root);
  if (segs === null || rs === null) return false;
  if (!same(segs.slice(0, rs.length), rs)) return false;
  const below = segs.slice(rs.length);
  return scratch.some((q) => {
    const qs = segments(q);
    return qs !== null && qs.length > 0 && qs.length < below.length && same(below.slice(0, qs.length), qs);
  });
}

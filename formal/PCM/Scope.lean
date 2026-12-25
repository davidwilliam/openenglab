/-!
# Command scope and protected paths

The checks `pcm-tools` applies in `tool.execute.before`, to the raw input of a call, before
OpenCode parses or evaluates it. They do not rely on OpenCode's permission patterns, which match a
redirection as part of a command and compare paths case-sensitively.

A command is allowed when it consists only of safe characters and single spaces, and its words
match a pattern. A pattern is a list of words, optionally ending in `*`, which stands for any number
of further words that do not start with `-`, so a wildcard cannot add options such as
`--test-reporter-destination`.

A path is protected when, resolved against the project root, normalized and lower-cased, it lies
under the root and under a protected prefix. A path with a character outside ASCII counts as protected, since the file
system may fold its case or normalize it to a protected name.
-/
namespace PCM.Scope

/-- Characters a command may contain besides single spaces. -/
def safeChar (c : Char) : Bool :=
  ('a' ≤ c && c ≤ 'z') || ('A' ≤ c && c ≤ 'Z') || ('0' ≤ c && c ≤ '9') || "-_./:,+@%".contains c

def words (s : String) : List String := s.splitOn " "

structure Pattern where
  fixed : List String
  rest : Bool
  deriving DecidableEq, Repr

def parse (p : String) : Pattern :=
  let ws := words p
  if ws.getLast? == some "*" then ⟨ws.dropLast, true⟩ else ⟨ws, false⟩

def matchesWords (p : Pattern) (ws : List String) : Bool :=
  ws.take p.fixed.length == p.fixed &&
    (if p.rest then (ws.drop p.fixed.length).all fun w => !w.startsWith "-"
     else ws.length == p.fixed.length)

/-- G12's check on a command. -/
def allowed (patterns : List String) (cmd : String) : Bool :=
  cmd.toList.all (fun c => c == ' ' || safeChar c) &&
    (words cmd).all (fun w => !w.isEmpty) &&
    patterns.any fun p => matchesWords (parse p) (words cmd)

/-- ASCII lower case. -/
def lower (s : String) : String := s.map fun c => if 'A' ≤ c && c ≤ 'Z' then Char.ofNat (c.toNat + 32) else c

/-- The segments of a relative path after removing empty and `.` segments and resolving `..`;
`none` when it leaves the root. -/
def segments (p : String) : Option (List String) :=
  (p.splitOn "/").foldl (fun acc seg => acc.bind fun segs =>
    if seg == "" || seg == "." then some segs
    else if seg == ".." then (if segs.isEmpty then none else some segs.dropLast)
    else some (segs ++ [seg])) (some [])

/-- The segments of a path resolved against the root, lower-cased; `none` when `..` leaves `/`. -/
def resolved (root p : String) : Option (List String) :=
  segments (lower (if p.startsWith "/" then p else root ++ "/" ++ p))

/-- G9's check on a path. -/
def isProtected (root : String) (protect : List String) (p : String) : Bool :=
  !p.toList.all (fun c => c.toNat < 128) ||
  match resolved root p, segments (lower root) with
  | some segs, some rs =>
      segs.take rs.length == rs && protect.any fun q =>
        match segments (lower q) with
        | some qs => !qs.isEmpty && (segs.drop rs.length).take qs.length == qs
        | none => false
  | _, _ => false

/-! ## What the checks guarantee -/

/-- An allowed command contains no character a shell treats specially: no redirection, pipe,
separator, substitution, quote, glob, escape or newline. -/
theorem allowed_safe {ps : List String} {cmd : String} (h : allowed ps cmd = true) :
    ∀ c ∈ cmd.toList, c = ' ' ∨ safeChar c = true := by
  intro c hc
  simp only [allowed, Bool.and_eq_true, List.all_eq_true] at h
  have := h.1.1 c hc
  simp only [Bool.or_eq_true, beq_iff_eq] at this
  exact this

/-- An allowed command starts with the fixed words of one of the patterns. -/
theorem allowed_pattern {ps : List String} {cmd : String} (h : allowed ps cmd = true) :
    ∃ p ∈ ps, (words cmd).take (parse p).fixed.length = (parse p).fixed := by
  simp only [allowed, Bool.and_eq_true, List.any_eq_true] at h
  obtain ⟨p, hp, hm⟩ := h.2
  simp only [matchesWords, Bool.and_eq_true, beq_iff_eq] at hm
  exact ⟨p, hp, hm.1⟩

end PCM.Scope

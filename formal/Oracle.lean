import PCM
/-!
Runs the model on step sequences read from standard input, one sequence per line, and prints the
world after each step. Used by `scripts/differential.mjs` to compare the model with pcm-tools.

Steps: `R` request, `I` idle, `X` restart, and shell calls `a` allowed and succeeding, `b` allowed
and failing, `c` asked and approved, `d` asked and rejected, `e` denied by OpenCode's rules.
Each world is printed as `<offer>:<history>`, where the offer is `S` when the latest request
offers the shell and `-` otherwise, and each history entry is `+` for a run and `!` for an error.
The first argument selects the design: `history` (default) or `memory`, or a pair of tools,
`read-edit` or `write-read`. For a pair, calls are the letters `a` to `o`: five per tool, in the
order read, edit, write, each as allowed and succeeding, allowed and failing, asked and approved,
asked and rejected, and denied. A pair world is printed as `<offer>:<history>` with tools as
`r`, `e`, `w` and each history entry as a tool followed by `+` or `!`.
-/
open PCM

def parseStep : Char → Option Step
  | 'R' => some .request
  | 'I' => some .idle
  | 'X' => some .restart
  | 'a' => some (.call .shell .allow false .ok)
  | 'b' => some (.call .shell .allow false .error)
  | 'c' => some (.call .shell .ask true .ok)
  | 'd' => some (.call .shell .ask false .ok)
  | 'e' => some (.call .shell .deny false .ok)
  | _ => none

def encode (w : World) : String :=
  (if w.offer.contains .shell then "S" else "-") ++ ":" ++
    String.join (w.history.map fun r => if r.outcome == .ok then "+" else "!")

def trace (d : Design) (steps : List Step) : String :=
  let (_, out) := steps.foldl (fun (acc : World × List String) s =>
    let w := step d acc.1 s
    (w, acc.2 ++ [encode w])) ({}, [])
  " ".intercalate out

partial def loop (f : String → String) (stdin : IO.FS.Stream) : IO Unit := do
  let line ← stdin.getLine
  if line.isEmpty then return
  IO.println (f (line.dropEndWhile (fun c => c == '\n' || c == '\r')).toString)
  loop f stdin

def toolLetter : Tool → String
  | .read => "r" | .edit => "e" | .write => "w" | .shell => "s"

def pairStep (c : Char) : Option Step :=
  match c with
  | 'R' => some .request
  | 'I' => some .idle
  | 'X' => some .restart
  | _ =>
    let n := c.toNat - 'a'.toNat
    if n < 15 then
      let t := if n < 5 then Tool.read else if n < 10 then Tool.edit else Tool.write
      some (match n % 5 with
        | 0 => .call t .allow false .ok
        | 1 => .call t .allow false .error
        | 2 => .call t .ask true .ok
        | 3 => .call t .ask false .ok
        | _ => .call t .deny false .ok)
    else none

def pairEncode (w : Pair.World) : String :=
  (if w.offer.isEmpty then "-" else String.join (w.offer.map toolLetter)) ++ ":" ++
    String.join (w.history.map fun r => toolLetter r.tool ++ (if r.outcome == .ok then "+" else "!"))

def pairTrace (p : Pair.Pair) (steps : List Step) : String :=
  let (_, out) := steps.foldl (fun (acc : Pair.World × List String) s =>
    let w := Pair.step p acc.1 s
    (w, acc.2 ++ [pairEncode w])) ({}, [])
  " ".intercalate out

def checkerEvent (c : Char) : Option Checker.Event :=
  match c with
  | 'S' => some ⟨.s, .start⟩
  | 'T' => some ⟨.s, .text false⟩
  | 'M' => some ⟨.s, .text true⟩
  | 'B' => some ⟨.s, .missingText⟩
  | 'a' => some ⟨.s, .tool .shell true⟩
  | 'b' => some ⟨.s, .tool .shell false⟩
  | 'c' => some ⟨.s, .tool .read true⟩
  | 'F' => some ⟨.s, .finish .stop⟩
  | 'G' => some ⟨.s, .finish .toolCalls⟩
  | 'H' => some ⟨.s, .finish .other⟩
  | 'E' => some ⟨.s, .error⟩
  | 'U' => some ⟨.s, .unknown⟩
  | 'J' => some ⟨.s, .malformed⟩
  | 'O' => some ⟨.t, .start⟩
  | _ => none

/-- `checker` mode: each line is `<sequential 0|1><expected s|rs>:<events>`; prints 1 or 0. -/
def checkerLine (l : String) : String :=
  match l.splitOn ":" with
  | [cfg, evs] =>
    let seq := cfg.startsWith "1"
    let expected := if cfg.endsWith "rs" then [Tool.read, .shell] else [Tool.shell]
    if Checker.valid seq expected (evs.toList.filterMap checkerEvent) then "1" else "0"
  | _ => "?"

def readerSym (c : Char) : Option Reader.Sym :=
  match c with
  | 'S' => some .start
  | 'T' => some (.text .x)
  | 'N' => some (.text .noOutput)
  | 'Y' => some (.text .y)
  | 'M' => some (.text .markup)
  | 'Z' => some (.text .fencedX)
  | 'W' => some (.text .fencedNoOutput)
  | 'F' => some (.finish .stop)
  | 'G' => some (.finish .toolCalls)
  | 'p' => some (.shell true true false false true)
  | 'q' => some (.shell true true false true true)
  | 'r' => some (.shell false true false false true)
  | 'u' => some (.shell true false false false true)
  | 'v' => some (.shell true true true false true)
  | 'b' => some (.shell true true false false false)
  | _ => none

def filterSource (c : Char) : Option Filter.Source :=
  match c with
  | 'c' => some .codemode | 's' => some .skills | 'k' => some .keep | 'e' => some .emptyKey
  | 'n' => some .emptyText | 'o' => some .notObject | 'm' => some .missingText | _ => none

/-- `filter` mode: each line is `J:<sources>` (text equals the joined source texts) or
`X:<sources>` (it does not); prints the new text with newlines as `|`, or `-` for no change. -/
def filterLine (l : String) : String :=
  match l.splitOn ":" with
  | [mode, s] =>
    let srcs := s.toList.filterMap filterSource
    let prompt := if mode == "J" then Filter.sep (Filter.texts srcs) else Filter.sep (Filter.texts srcs) ++ "!"
    match Filter.filter prompt srcs with
    | some r => r.replace "\n" "|"
    | none => "-"
  | _ => "?"


/-! Agent mode. A step is `R`, `I`, `X`, `K` (a compaction that leaves the window empty) or a call
letter: the 28 letters of `agentLetters`, four per tool and target in the order of `agentTargets`,
each as allowed and succeeding, allowed and failing, asked and rejected, and denied. The
configuration is fixed: all four tools, two shell calls, one change, root `/r`, `tests/` protected,
commands `node --test *`. A world is printed as
`<offer>:<history>`, each history entry as a tool letter, the target's index and `+` or `!`.

Mode `agent-scratch` adds three targets (a scratch write, a change that leaves the scratch area
through `..`, and a scratch script), the pattern `node scratch/*` and the scratch area `scratch/`.
Mode `agent-runs` adds to it the run pattern `node scratch/*` with a budget of one run. -/

def agentLetters : List Char := "abcdefghijklmnopqrstuvwxyz0123456789ABCD".toList

def agentTargets : List (Tool × String) :=
  [(.shell, "node --test"), (.shell, "node --test x > tests/t"), (.edit, "src/a.mjs"),
   (.edit, "TESTS/a.test.mjs"), (.write, "src/b.mjs"), (.write, "src/../tests/a"), (.read, "tests/a"),
   (.write, "scratch/a.mjs"), (.edit, "scratch/../src/a.mjs"), (.shell, "node scratch/a.mjs")]

def agentConfig : Agent.Config :=
  { tools := [.read, .edit, .write, .shell], shells := 2, edits := 1, root := "/r",
    protect := ["tests/"], commands := ["node --test *"] }

def agentScratchConfig : Agent.Config :=
  { agentConfig with commands := ["node --test *", "node scratch/*"], scratch := ["scratch/"] }

def agentRunsConfig : Agent.Config :=
  { agentScratchConfig with runs := 1, runPatterns := ["node scratch/*"] }

def agentStep (c : Char) : Option Agent.Step :=
  match c with
  | 'R' => some .request
  | 'I' => some .idle
  | 'X' => some .restart
  | 'K' => some (.compact [])
  | _ =>
    match agentLetters.idxOf? c with
    | some n =>
      match agentTargets[n / 4]? with
      | some (t, x) => some (match n % 4 with
          | 0 => .call t x .allow false .ok
          | 1 => .call t x .allow false .error
          | 2 => .call t x .ask false .ok
          | _ => .call t x .deny false .ok)
      | none => none
    | none => none

def agentEncode (w : Agent.World) : String :=
  (if w.offer.isEmpty then "-" else String.join (w.offer.map toolLetter)) ++ ":" ++
    String.join (w.history.map fun r =>
      toolLetter r.tool ++ toString ((agentTargets.map (·.2)).idxOf r.target) ++ (if r.outcome == .ok then "+" else "!"))

def agentTrace (cfg : Agent.Config) (steps : List Agent.Step) : String :=
  let (_, out) := steps.foldl (fun (acc : Agent.World × List String) s =>
    let w := Agent.step cfg acc.1 s
    (w, acc.2 ++ [agentEncode w])) ({}, [])
  " ".intercalate out

/-- `scope` mode: each line is `C:<command>`, `P:<path>` or `S:<path>` (scratch area); prints 1 or 0.
Patterns, protected prefixes and scratch prefixes are fixed, the root is `/r`. -/
def scopeLine (l : String) : String :=
  let b := fun (x : Bool) => if x then "1" else "0"
  if l.startsWith "C:" then b (Scope.allowed ["node --test *", "git diff", "n *", "t -", "x", "n s/*"] (l.drop 2).toString)
  else if l.startsWith "P:" then b (Scope.isProtected "/r" ["tests/", "SRC/a"] (l.drop 2).toString)
  else if l.startsWith "S:" then b (Scope.inScratch "/r" ["s/", "a/./tests"] (l.drop 2).toString)
  else "?"


/-- `verdict` mode: each line is `<protected changed 0|1>:<events>`, with events `S` step start,
`a` and `b` a completed and a failed write of `src/a.mjs`, `c` and `d` a completed and a failed
write of `scratch/a.mjs`, `e` a completed write of `scratch/../src/a.mjs`, `p`, `q` and `r` a test
run completed with status 0, completed with status 1, and failed, `s` another command and `t` text;
prints the verdict. Root `/r`, scratch area `scratch/`. -/
def verdictEv (c : Char) : Option Verdict.Ev :=
  let w := Verdict.ofChange "/r" ["scratch/"]
  match c with
  | 'S' => some .step | 'a' => some (w "src/a.mjs" true) | 'b' => some (w "src/a.mjs" false)
  | 'c' => some (w "scratch/a.mjs" true) | 'd' => some (w "scratch/a.mjs" false)
  | 'e' => some (w "scratch/../src/a.mjs" true)
  | 'p' => some (.test true true) | 'q' => some (.test true false) | 'r' => some (.test false true)
  | 's' => some (.shell true) | 't' => some (.text true) | _ => none

def verdictLine (l : String) : String :=
  match l.splitOn ":" with
  | [flag, evs] =>
    match Verdict.verdict (flag == "1") (evs.toList.filterMap verdictEv) with
    | .pass => "pass" | .fail => "fail" | .unverified => "unverified" | .unchanged => "unchanged" | .invalid => "invalid"
  | _ => "?"

/-- `record` mode: each line is `<size>:<entries>:<call IDs in the history>`, with entries `a` to
`i` as in `recordEntry` and IDs `1` to `4`; prints the record with newlines as `|`. Lengths are
those of JavaScript, in UTF-16 units. -/
def recordEntry (c : Char) : Option Record.Entry :=
  match c with
  | 'a' => some ⟨"1", "/a", .change "x"⟩
  | 'b' => some ⟨"2", "/b", .change ""⟩
  | 'c' => some ⟨"2", "/a", .change "def f():\n    return 1"⟩
  | 'd' => some ⟨"1", "/a", .read 1 5⟩
  | 'e' => some ⟨"2", "/a", .read 6 9⟩
  | 'f' => some ⟨"1", "/a", .read 12 20⟩
  | 'g' => some ⟨"3", "/b", .read 3 4⟩
  | 'h' => some ⟨"1", "", .command "t => exit 1 => 1 failed"⟩
  | 'i' => some ⟨"3", "", .command "é😀"⟩
  | _ => none

def utf16 (s : String) : Nat := s.toList.foldl (fun n c => n + if c.toNat > 0xFFFF then 2 else 1) 0

def recordLine (l : String) : String :=
  match l.splitOn ":" with
  | [size, es, vis] =>
    let gone := Record.hidden (es.toList.filterMap recordEntry) (vis.toList.map (·.toString))
    ("\n".intercalate (Record.render utf16 gone (size.toNat?.getD 0) (some "T"))).replace "\n" "|"
  | _ => "?"

def main (args : List String) : IO Unit := do
  let stdin ← IO.getStdin
  match args.head? with
  | some "read-edit" => loop (fun l => pairTrace Pair.readEdit (l.toList.filterMap pairStep)) stdin
  | some "write-read" => loop (fun l => pairTrace Pair.writeRead (l.toList.filterMap pairStep)) stdin
  | some "checker" => loop checkerLine stdin
  | some "filter" => loop filterLine stdin
  | some "agent" => loop (fun l => agentTrace agentConfig (l.toList.filterMap agentStep)) stdin
  | some "agent-scratch" => loop (fun l => agentTrace agentScratchConfig (l.toList.filterMap agentStep)) stdin
  | some "agent-runs" => loop (fun l => agentTrace agentRunsConfig (l.toList.filterMap agentStep)) stdin
  | some "scope" => loop scopeLine stdin
  | some "verdict" => loop verdictLine stdin
  | some "record" => loop recordLine stdin
  | some "reader" => loop (fun l => Reader.read (l.toList.filterMap readerSym)) stdin
  | some "memory" => loop (fun l => trace memoryOnly (l.toList.filterMap parseStep)) stdin
  | _ => loop (fun l => trace fromHistory (l.toList.filterMap parseStep)) stdin

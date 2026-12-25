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
  IO.println (f line.trimAscii.toString)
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

def main (args : List String) : IO Unit := do
  let stdin ← IO.getStdin
  match args.head? with
  | some "read-edit" => loop (fun l => pairTrace Pair.readEdit (l.toList.filterMap pairStep)) stdin
  | some "write-read" => loop (fun l => pairTrace Pair.writeRead (l.toList.filterMap pairStep)) stdin
  | some "checker" => loop checkerLine stdin
  | some "filter" => loop filterLine stdin
  | some "reader" => loop (fun l => Reader.read (l.toList.filterMap readerSym)) stdin
  | some "memory" => loop (fun l => trace memoryOnly (l.toList.filterMap parseStep)) stdin
  | _ => loop (fun l => trace fromHistory (l.toList.filterMap parseStep)) stdin

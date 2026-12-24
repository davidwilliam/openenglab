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

def main (args : List String) : IO Unit := do
  let stdin ← IO.getStdin
  match args.head? with
  | some "read-edit" => loop (fun l => pairTrace Pair.readEdit (l.toList.filterMap pairStep)) stdin
  | some "write-read" => loop (fun l => pairTrace Pair.writeRead (l.toList.filterMap pairStep)) stdin
  | some "memory" => loop (fun l => trace memoryOnly (l.toList.filterMap parseStep)) stdin
  | _ => loop (fun l => trace fromHistory (l.toList.filterMap parseStep)) stdin

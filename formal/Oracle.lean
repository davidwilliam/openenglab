import PCM
/-!
Runs the model on step sequences read from standard input, one sequence per line, and prints the
world after each step. Used by `scripts/differential.mjs` to compare the model with pcm-tools.

Steps: `R` request, `I` idle, `X` restart, and shell calls `a` allowed and succeeding, `b` allowed
and failing, `c` asked and approved, `d` asked and rejected, `e` denied by OpenCode's rules.
Each world is printed as `<offer>:<history>`, where the offer is `S` when the latest request
offers the shell and `-` otherwise, and each history entry is `+` for a run and `!` for an error.
The first argument selects the design: `history` (default) or `memory`.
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

partial def loop (d : Design) (stdin : IO.FS.Stream) : IO Unit := do
  let line ← stdin.getLine
  if line.isEmpty then return
  IO.println (trace d (line.trimAscii.toString.toList.filterMap parseStep))
  loop d stdin

def main (args : List String) : IO Unit := do
  let d := if args.head? == some "memory" then memoryOnly else fromHistory
  loop d (← IO.getStdin)

import PCM.Model
/-!
# What the event checker accepts

An abstraction of an OpenCode JSONL run: each line becomes one event with a session and a kind.
Text is abstracted to whether it contains tool-call markup, so a tag split across two text events
is outside the model. `valid` states, clause by clause, which runs `scripts/check-opencode-run.mjs`
must accept.
-/
namespace PCM.Checker

inductive Sess | s | t
  deriving DecidableEq, Repr

inductive Reason | stop | toolCalls | other
  deriving DecidableEq, Repr

inductive Kind
  | start
  | text (markup : Bool)
  | missingText
  | tool (name : Tool) (completed : Bool)
  | finish (reason : Reason)
  | error
  | unknown
  | malformed
  deriving DecidableEq, Repr

structure Event where
  session : Sess := .s
  kind : Kind := .start
  deriving DecidableEq, Repr, Inhabited

def isTool : Kind → Bool | .tool .. => true | _ => false
def isFinish : Kind → Bool | .finish _ => true | _ => false
def toolName : Kind → Option Tool | .tool n _ => some n | _ => none

/-- G5. The runs the checker accepts. -/
def valid (sequential : Bool) (expected : List Tool) (evs : List Event) : Bool :=
  let n := evs.length
  let k := fun i => (evs[i]!).kind
  -- 1. The last event is a normal stop.
  (evs.getLast?.map (·.kind) == some (.finish .stop)) &&
  -- 2. Every event belongs to the session of the first one.
  evs.all (fun e => some e.session == evs.head?.map (·.session)) &&
  -- 3. No error event, unknown event type, text event without text or malformed line.
  evs.all (fun e => e.kind != .error && e.kind != .unknown && e.kind != .missingText && e.kind != .malformed) &&
  -- 4. No assistant text contains tool-call markup.
  evs.all (fun e => e.kind != .text true) &&
  -- 5. Every tool call completed.
  evs.all (fun e => match e.kind with | .tool _ c => c | _ => true) &&
  -- 6. The tools are exactly the expected ones, in order.
  (evs.filterMap (toolName ·.kind) == expected) &&
  -- 7. Every step except the last finishes because of tool calls.
  (List.range n).all (fun i => i + 1 == n || match k i with | .finish r => r == .toolCalls | _ => true) &&
  -- 8. In sequential mode, any two tool calls have a step finish between them.
  (!sequential || (List.range n).all fun j => (List.range j).all fun i =>
    !(isTool (k i) && isTool (k j)) || (List.range n).any fun m => i < m && m < j && isFinish (k m))

example : valid true [.shell] [⟨.s, .start⟩, ⟨.s, .tool .shell true⟩, ⟨.s, .finish .toolCalls⟩,
  ⟨.s, .text false⟩, ⟨.s, .finish .stop⟩] = true := by decide
example : valid true [.shell, .shell] [⟨.s, .tool .shell true⟩, ⟨.s, .tool .shell true⟩,
  ⟨.s, .finish .stop⟩] = false := by decide
example : valid false [.shell] [⟨.s, .tool .shell true⟩, ⟨.s, .text true⟩, ⟨.s, .finish .stop⟩] = false := by decide

end PCM.Checker

/-!
# What the result reader returns (G6)

Runs for `scripts/read-shell-result.mjs`: shell events vary in command, exit status, truncation,
empty output and status; text events are `x`, `No output.`, `y` or text with markup.
-/
namespace PCM.Reader

/-- `fencedX` and `fencedNoOutput` are `x` and `No output.` inside one Markdown code block. -/
inductive Text | x | noOutput | y | markup | fencedX | fencedNoOutput
  deriving DecidableEq, Repr

inductive Sym
  | start
  | text (t : Text)
  | shell (requested exit0 truncated empty completed : Bool)
  | finish (reason : Checker.Reason)
  deriving DecidableEq, Repr

def kind : Sym → Checker.Kind
  | .start => .start
  | .text t => .text (t == .markup)
  | .shell _ _ _ _ c => .tool .shell c
  | .finish r => .finish r

/-- `-` when the reader rejects the run; otherwise `E` or `X` for empty or non-empty recorded
output, followed by `1` when the reply matches it and `0` when it does not. -/
def read (evs : List Sym) : String :=
  if !Checker.valid true [.shell] (evs.map fun e => ⟨.s, kind e⟩) then "-" else
  let texts := evs.filterMap fun | .text t => some t | _ => none
  match evs.find? (fun | .shell .. => true | _ => false) with
  | some (.shell requested exit0 truncated empty _) =>
      if requested && exit0 && !truncated then
        let expected := if empty then [Text.noOutput] else [Text.x]
        let fenced := if empty then [Text.fencedNoOutput] else [Text.fencedX]
        (if empty then "E" else "X") ++ (if texts == expected || texts == fenced then "1" else "0")
      else "-"
  | _ => "-"

end PCM.Reader

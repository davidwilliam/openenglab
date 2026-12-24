import PCM.Model
/-!
# A model of pcm-tools with a pair of tools

Configured with `read` and `edit`, the plugin offers `read` first and `edit` only after a
successful read. Configured with `write` and `read`, it offers `write` first and `read` after a
successful write. `write` and `edit` share OpenCode's `edit` permission, and the plugin allows one
change per session. The world follows the same assumptions as single-command mode.
-/
namespace PCM.Pair

/-- OpenCode's permission action for a tool: `write` and `edit` share `edit`. -/
def action : Tool → Tool
  | .write => .edit
  | t => t

inductive Stage | start | waiting | next | done
  deriving DecidableEq, Repr

structure State where
  stage : Stage := .start
  changed : Bool := false
  deriving DecidableEq, Repr

/-- A configured pair. -/
structure Pair where
  first : Tool
  second : Tool

def readEdit : Pair := ⟨.read, .edit⟩
def writeRead : Pair := ⟨.write, .read⟩

def ran (h : History) (t : Tool) : Bool := h.any fun r => r.tool == t && r.outcome == .ok

/-- True when a successful `b` follows a successful `a` in the history. -/
def ranAfter (h : History) (a b : Tool) : Bool :=
  (h.foldl (fun (acc : Bool × Bool) r =>
    if r.outcome != .ok then acc
    else if r.tool == a then (true, acc.2)
    else if r.tool == b && acc.1 then (acc.1, true) else acc) (false, false)).2

def changedIn (h : History) : Bool := ran h .edit || ran h .write

/-- The tool the plugin expects next. -/
def expected (p : Pair) (s : State) : Option Tool :=
  match s.stage with
  | .start => some p.first
  | .next => some p.second
  | _ => none

/-- The context hook: rebuild from the history, advance, and offer only the expected tool. -/
def onRequest (p : Pair) (s : State) (h : History) : State :=
  let s := { s with changed := s.changed || changedIn h }
  let s := if s.stage == .start && ran h p.first then { s with stage := .waiting } else s
  let s := if s.stage == .waiting then { s with stage := .next } else s
  if s.stage == .next && ranAfter h p.first p.second then { s with stage := .done } else s

def offered (p : Pair) (s : State) : List Tool := (expected p s).toList

/-- The permission hooks, in the plugin's order: tool order first, then the single change. -/
def onPermission (p : Pair) (s : State) (t : Tool) (e : Effect) : State × Effect :=
  if e == .deny then (s, .deny) else
  let e := if (action t == .read || action t == .edit) &&
      some (action t) != (expected p s).map action then Effect.deny else e
  if e == .deny then (s, .deny) else
  if action t == .edit then (if s.changed then (s, .deny) else ({ s with changed := true }, e))
  else (s, e)

/-- The hook after a tool runs. -/
def afterRun (p : Pair) (s : State) (t : Tool) (o : Outcome) : State :=
  if o != .ok then s
  else if s.stage == .start && t == p.first then { s with stage := .waiting }
  else if s.stage == .next && t == p.second then { s with stage := .done }
  else s

/-- A4 for this model: a restart clears the plugin's memory between model steps. -/
@[simp] def assumeRestart : State := {}

structure World where
  history : History := []
  state : State := {}
  offer : List Tool := []
  deriving DecidableEq, Repr

def step (p : Pair) (w : World) : Step → World
  | .request =>
      let s := onRequest p w.state (assumeFullHistory w.history)
      { w with state := s, offer := offered p s }
  | .call t e approved o =>
      if t ∉ w.offer then { w with history := assumeRefused w.history t } else
      let (s, e') := onPermission p w.state t e
      let runs := e' == .allow || (e' == .ask && approved)
      let o := assumeDeniedIsError runs o
      let s := if runs then afterRun p s t o else s
      { w with state := s, history := w.history ++ [⟨t, o⟩] }
  | .idle => { w with state := {}, offer := [] }
  | .restart => { w with state := assumeRestart, offer := [] }

def run (p : Pair) (steps : List Step) : World := steps.foldl (step p) {}

/-- Changes that ran: successful `write` or `edit` results. -/
def changes (h : History) : Nat := h.countP fun r => (r.tool == .write || r.tool == .edit) && r.outcome == .ok

/-- Every successful `b`, at any position `n`, has a successful `a` among the first `n` results. -/
def Ordered (h : History) (a b : Tool) : Prop :=
  ∀ n (hn : n < h.length), h[n].tool = b → h[n].outcome = .ok → ran (h.take n) a = true

end PCM.Pair

import PCM.Model
import PCM.Scope
/-!
# A model of pcm-tools for an agent

Configured with several tools and a budget, the plugin offers the configured tools while their
budget lasts: at most `shells` shell calls and `edits` changes (write or edit) that run per
session. A permission check that is not denied reserves a unit, so the calls of one step cannot
exceed the budget together, and every request resets the counts to the calls that ran, so a failed
call gives its unit back. Before a call is evaluated, `tool.execute.before` rejects a
shell command outside the allowed patterns and a change to a protected path (`Scope`).

Calls carry their target: the command of a shell call, the path of a read, write or edit.
-/
namespace PCM.Agent

structure Config where
  tools : List Tool
  shells : Nat
  edits : Nat
  root : String
  protect : List String
  commands : List String

structure Result where
  tool : Tool
  target : String
  outcome : Outcome
  deriving DecidableEq, Repr

abbrev History := List Result

inductive Step
  | request
  | call (tool : Tool) (target : String) (effect : Effect) (approved : Bool) (outcome : Outcome)
  | idle
  | restart
  deriving DecidableEq, Repr

structure State where
  shells : Nat := 0
  edits : Nat := 0
  deriving DecidableEq, Repr

def isChange (t : Tool) : Bool := t == .write || t == .edit

def shellRuns (h : History) : Nat := h.countP fun r => r.tool == .shell && r.outcome == .ok
def changes (h : History) : Nat := h.countP fun r => isChange r.tool && r.outcome == .ok

/-- The context hook: the counts become the calls that ran, as the history shows them. No call is
running while a request is assembled, so a unit a failed call reserved is released here. -/
def onRequest (_ : State) (h : History) : State :=
  { shells := shellRuns h, edits := changes h }

/-- The configured tools whose budget is not used up. -/
def offered (c : Config) (s : State) : List Tool :=
  c.tools.filter fun t => !(t == .shell && c.shells ≤ s.shells) && !(isChange t && c.edits ≤ s.edits)

/-- `tool.execute.before`: rejects a command outside the patterns and a change to a protected path. -/
def blocks (c : Config) (t : Tool) (target : String) : Bool :=
  (t == .shell && !Scope.allowed c.commands target) || (isChange t && Scope.isProtected c.root c.protect target)

/-- The permission hook: a check that is not denied uses one unit of the tool's budget. -/
def onPermission (c : Config) (s : State) (t : Tool) (e : Effect) : State × Effect :=
  if e == .deny then (s, .deny)
  else if t == .shell then (if c.shells ≤ s.shells then (s, .deny) else ({ s with shells := s.shells + 1 }, e))
  else if isChange t then (if c.edits ≤ s.edits then (s, .deny) else ({ s with edits := s.edits + 1 }, e))
  else (s, e)

/-! ## Assumptions about OpenCode

A1 to A4 as in `PCM.Model`, for this model's history and state, and one more. -/

@[simp] def assumeRefused (h : History) (t : Tool) (x : String) : History := h ++ [⟨t, x, .error⟩]
@[simp] def assumeFullHistory (h : History) : History := h
@[simp] def assumeDeniedIsError (runs : Bool) (o : Outcome) : Outcome := if runs then o else .error
@[simp] def assumeRestart : State := {}

/-- A5. A call that `tool.execute.before` rejects does not run, is not evaluated and returns an
error result; a call it accepts runs, if at all, with the input the hook saw. -/
@[simp] def assumeBlocked (h : History) (t : Tool) (x : String) : History := h ++ [⟨t, x, .error⟩]

structure World where
  history : History := []
  state : State := {}
  offer : List Tool := []

def step (c : Config) (w : World) : Step → World
  | .request =>
      let s := onRequest w.state (assumeFullHistory w.history)
      { w with state := s, offer := offered c s }
  | .call t x e approved o =>
      if t ∉ w.offer then { w with history := assumeRefused w.history t x } else
      if blocks c t x then { w with history := assumeBlocked w.history t x } else
      let (s, e') := onPermission c w.state t e
      let runs := e' == .allow || (e' == .ask && approved)
      { w with state := s, history := w.history ++ [⟨t, x, assumeDeniedIsError runs o⟩] }
  | .idle => { w with state := {}, offer := [] }
  | .restart => { w with state := assumeRestart, offer := [] }

def run (c : Config) (steps : List Step) : World := steps.foldl (step c) {}

/-! ## Guarantees -/

/-- G8. At most `shells` shell calls and `edits` changes run per session. -/
def WithinBudget (c : Config) : Prop :=
  ∀ steps, shellRuns (run c steps).history ≤ c.shells ∧ changes (run c steps).history ≤ c.edits

/-- G9. No change to a protected path runs. -/
def ProtectedUnchanged (c : Config) : Prop :=
  ∀ steps, ∀ r ∈ (run c steps).history, isChange r.tool = true → r.outcome = .ok →
    Scope.isProtected c.root c.protect r.target = false

/-- G12. Every shell command that runs is allowed. -/
def CommandsInScope (c : Config) : Prop :=
  ∀ steps, ∀ r ∈ (run c steps).history, r.tool = .shell → r.outcome = .ok →
    Scope.allowed c.commands r.target = true

/-- G1 for this mode: no request offers a tool outside the configuration. -/
def OnlyConfiguredOffered (c : Config) : Prop := ∀ steps, ∀ t ∈ (run c steps).offer, t ∈ c.tools

end PCM.Agent

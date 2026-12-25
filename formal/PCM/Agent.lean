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

The calls that ran are counted from two records: the window, the results a request carries, and
the ledger, the results the plugin records when a call completes and keeps across restarts. A
compaction replaces the earlier messages of the window with a summary, so the window can omit calls
that ran; the count is the larger of the two, and the proofs use only the ledger (A8).

Calls carry their target: the command of a shell call, the path of a read, write or edit.

A configuration may name a scratch area. A change to a path in it (`Scope.inScratch`) does not use
the change budget, and while a scratch area is configured, write and edit stay offered after the
budget is used, so the agent can still write scratch files; a change outside the area is then
denied at the permission check. Each shell command runs in an operating-system sandbox that allows
writes in the project only under the scratch area (assumption A7), so code the agent runs cannot
change other files.

A configuration may also name run patterns: a shell command they allow (a run, such as a scratch
script) uses a separate budget of `runs` calls instead of the shell budget, and shell stays offered
while either budget lasts; a command of the other budget is then denied at the permission check.
-/
namespace PCM.Agent

structure Config where
  tools : List Tool
  shells : Nat
  edits : Nat
  root : String
  protect : List String
  commands : List String
  scratch : List String := []
  runs : Nat := 0
  runPatterns : List String := []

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
  /-- A compaction: the window becomes `window`, whatever it holds. -/
  | compact (window : History)
  deriving DecidableEq, Repr

structure State where
  shells : Nat := 0
  runs : Nat := 0
  edits : Nat := 0
  deriving DecidableEq, Repr

def isChange (t : Tool) : Bool := t == .write || t == .edit

/-- A change that uses the budget: one outside the scratch area. -/
def counted (c : Config) (t : Tool) (x : String) : Bool := isChange t && !Scope.inScratch c.root c.scratch x

/-- The budgets: shell calls, runs and changes outside the scratch area. -/
inductive Kind | shell | run | change
  deriving DecidableEq, Repr

/-- The budget a call uses, if any. -/
def kind (c : Config) (t : Tool) (x : String) : Option Kind :=
  if t == .shell then some (if Scope.allowed c.runPatterns x then .run else .shell)
  else if counted c t x then some .change else none

def limit (c : Config) : Kind → Nat
  | .shell => c.shells
  | .run => c.runs
  | .change => c.edits

def State.get (s : State) : Kind → Nat
  | .shell => s.shells
  | .run => s.runs
  | .change => s.edits

def State.bump (s : State) : Kind → State
  | .shell => { s with shells := s.shells + 1 }
  | .run => { s with runs := s.runs + 1 }
  | .change => { s with edits := s.edits + 1 }

/-- The calls of a budget that ran. -/
def uses (c : Config) (k : Kind) (h : History) : Nat :=
  h.countP fun r => kind c r.tool r.target == some k && r.outcome == .ok

def shellRuns (c : Config) (h : History) : Nat := uses c .shell h
def scratchRuns (c : Config) (h : History) : Nat := uses c .run h
def changes (c : Config) (h : History) : Nat := uses c .change h

/-- The context hook: the counts become the calls that ran, the larger of what the window and the
ledger show. No call is running while a request is assembled, so a unit a failed call reserved is
released here. -/
def onRequest (c : Config) (_ : State) (window ledger : History) : State :=
  { shells := max (shellRuns c window) (shellRuns c ledger),
    runs := max (scratchRuns c window) (scratchRuns c ledger),
    edits := max (changes c window) (changes c ledger) }

/-- The configured tools whose budget is not used up: shell while the shell or the run budget
lasts, and with a scratch area, write and edit stay. -/
def offered (c : Config) (s : State) : List Tool :=
  c.tools.filter fun t => !(t == .shell && c.shells ≤ s.shells && c.runs ≤ s.runs) &&
    !(isChange t && c.edits ≤ s.edits && c.scratch.isEmpty)

/-- `tool.execute.before`: rejects a command outside the patterns and a change to a protected path. -/
def blocks (c : Config) (t : Tool) (target : String) : Bool :=
  (t == .shell && !Scope.allowed c.commands target) || (isChange t && Scope.isProtected c.root c.protect target)

/-- The permission hook: a check that is not denied uses one unit of the call's budget. The hook
sees the resource of the check: the path OpenCode resolved from the input, or the command
(assumption A6). -/
def onPermission (c : Config) (s : State) (t : Tool) (x : String) (e : Effect) : State × Effect :=
  if e == .deny then (s, .deny) else
  match kind c t x with
  | none => (s, e)
  | some k => if limit c k ≤ s.get k then (s, .deny) else (s.bump k, e)

/-! ## Assumptions about OpenCode

A1, A3 and A4 as in `PCM.Model`, for this model's history and state, and more. This model does not
use A2: the window a request carries may hold anything after a compaction. -/

@[simp] def assumeRefused (h : History) (t : Tool) (x : String) : History := h ++ [⟨t, x, .error⟩]
@[simp] def assumeDeniedIsError (runs : Bool) (o : Outcome) : Outcome := if runs then o else .error
@[simp] def assumeRestart : State := {}

/-- A5. A call that `tool.execute.before` rejects does not run, is not evaluated and returns an
error result; a call it accepts runs, if at all, with the input the hook saw. -/
@[simp] def assumeBlocked (h : History) (t : Tool) (x : String) : History := h ++ [⟨t, x, .error⟩]

/-- A6. The resource of the permission check of a change is the input path resolved against the
project, so it lies in the scratch area exactly when the input path does. The resource of a shell
check is the command as `tool.execute.before` left it, from which the plugin recovers the command
the model sent. -/
@[simp] def assumeResource (x : String) : String := x

/-- A7. A shell command runs in a sandbox that denies writes in the project outside the scratch
area, including links and renames: the files outside the scratch area a shell run changes are none. -/
@[simp] def assumeSandboxed (_ : Result) : List String := []

/-- A8. `tool.execute.after` runs for every call that was evaluated, with its outcome, before the
next request is assembled, and the ledger the plugin writes there survives restarts and
compactions and is out of reach of the agent's tools and of sandboxed commands: each such call is
recorded in the ledger. -/
@[simp] def assumeRecorded (l : History) (r : Result) : History := l ++ [r]

/-- The world: every result of the session, the window the next request carries, the plugin's
ledger and memory, and the tools of the latest request. -/
structure World where
  history : History := []
  window : History := []
  ledger : History := []
  state : State := {}
  offer : List Tool := []

def step (c : Config) (w : World) : Step → World
  | .request =>
      let s := onRequest c w.state w.window w.ledger
      { w with state := s, offer := offered c s }
  | .call t x e approved o =>
      if t ∉ w.offer then { w with history := assumeRefused w.history t x, window := assumeRefused w.window t x } else
      if blocks c t x then { w with history := assumeBlocked w.history t x, window := assumeBlocked w.window t x } else
      let (s, e') := onPermission c w.state t (assumeResource x) e
      let runs := e' == .allow || (e' == .ask && approved)
      let r : Result := ⟨t, x, assumeDeniedIsError runs o⟩
      { w with state := s, history := w.history ++ [r], window := w.window ++ [r], ledger := assumeRecorded w.ledger r }
  | .idle => { w with state := {}, offer := [] }
  | .restart => { w with state := assumeRestart, offer := [] }
  | .compact window => { w with window := window }

def run (c : Config) (steps : List Step) : World := steps.foldl (step c) {}

/-! ## Guarantees -/

/-- G8. At most `shells` shell calls other than runs, `runs` runs and `edits` changes outside the
scratch area run per session. -/
def WithinBudget (c : Config) : Prop :=
  ∀ steps, shellRuns c (run c steps).history ≤ c.shells ∧ scratchRuns c (run c steps).history ≤ c.runs ∧
    changes c (run c steps).history ≤ c.edits

/-- G9. No change to a protected path runs. -/
def ProtectedUnchanged (c : Config) : Prop :=
  ∀ steps, ∀ r ∈ (run c steps).history, isChange r.tool = true → r.outcome = .ok →
    Scope.isProtected c.root c.protect r.target = false

/-- G12. Every shell command that runs is allowed. -/
def CommandsInScope (c : Config) : Prop :=
  ∀ steps, ∀ r ∈ (run c steps).history, r.tool = .shell → r.outcome = .ok →
    Scope.allowed c.commands r.target = true

/-- The files outside the scratch area a result changes: the target of a counted change that ran,
and for a shell run what the sandbox lets it change (A7). -/
def changedOutside (c : Config) (r : Result) : List String :=
  if counted c r.tool r.target && r.outcome == .ok then [r.target]
  else if r.tool == .shell then assumeSandboxed r else []

/-- G13. In a session, at most `edits` files outside the scratch area change, counted with
repetition, and none of them is protected. -/
def OutsideScratch (c : Config) : Prop :=
  ∀ steps, ((run c steps).history.flatMap (changedOutside c)).length ≤ c.edits ∧
    ∀ p ∈ (run c steps).history.flatMap (changedOutside c), Scope.isProtected c.root c.protect p = false

/-- G1 for this mode: no request offers a tool outside the configuration. -/
def OnlyConfiguredOffered (c : Config) : Prop := ∀ steps, ∀ t ∈ (run c steps).offer, t ∈ c.tools

end PCM.Agent

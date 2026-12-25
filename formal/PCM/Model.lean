/-!
# A model of pcm-tools in single-command mode

The plugin sees one session. Its decisions are pure functions of its in-memory state and of
what OpenCode hands it. The world below states how OpenCode behaves around those decisions;
those behaviours are the assumptions every guarantee rests on (see `Spec.lean`).
-/
namespace PCM

inductive Tool | read | write | edit | shell
  deriving DecidableEq, Repr

inductive Outcome | ok | error
  deriving DecidableEq, Repr

/-- A tool result as it appears in the history carried by a model request. -/
structure Result where
  tool : Tool
  outcome : Outcome
  deriving DecidableEq, Repr

abbrev History := List Result

/-- The effect OpenCode's own permission rules assign before plugins run. -/
inductive Effect | allow | ask | deny
  deriving DecidableEq, Repr

/-- What can happen in a session, in order. -/
inductive Step
  /-- OpenCode assembles a model request carrying the whole history. -/
  | request
  /-- The model calls a tool. `effect` is OpenCode's rule, `approved` the user's answer when
      the effect is `ask`, and `outcome` what the tool returns if it runs. -/
  | call (tool : Tool) (effect : Effect) (approved : Bool) (outcome : Outcome)
  /-- The session goes idle; the plugin may forget it. -/
  | idle
  /-- The plugin is reloaded: a new process, a continued session or a fork. -/
  | restart
  deriving DecidableEq, Repr

/-- The plugin's per-session memory in single-command mode. -/
structure State where
  used : Bool := false
  deriving DecidableEq, Repr

/-- A design of the plugin: how it filters a request, decides a shell permission and handles
an idle session. -/
structure Design where
  onRequest : State → History → State
  onPermission : State → Tool → Effect → State × Effect
  onIdle : State → State

/-- True when the history shows a shell call that ran (a result without an error). -/
def ranShell (h : History) : Bool :=
  h.any fun r => r.tool == .shell && r.outcome == .ok

/-- The first permission check that is not denied uses the slot; later ones are denied. -/
def decide (s : State) : Tool → Effect → State × Effect
  | .shell, .deny => (s, .deny)
  | .shell, e => if s.used then (s, .deny) else ({ used := true }, e)
  | _, e => (s, e)

/-- Before the history-based fix: memory only. -/
def memoryOnly : Design where
  onRequest s _ := s
  onPermission := decide
  onIdle s := s

/-- After the fix: memory, rebuilt from the history on every request. -/
def fromHistory : Design where
  onRequest s h := { used := s.used || ranShell h }
  onPermission := decide
  onIdle _ := {}

/-- The tools a request offers: the shell unless the slot is used. -/
def offered (s : State) : List Tool := if s.used then [] else [.shell]

/-! ## Assumptions about OpenCode

Each assumption is a named definition so that every guarantee's shape shows which ones it uses. -/

/-- A1. A tool missing from the latest request is refused, and the refusal is recorded as an
error result. -/
@[simp] def assumeRefused (h : History) (t : Tool) : History := h ++ [⟨t, .error⟩]

/-- A2. Every request carries the whole history, which only grows, also after a restart or in a
fork. It fails after a compaction, which replaces the earlier messages with a summary, so the
guarantees of this model and of the pair model hold for sessions without one. The agent model does
not use it. -/
@[simp] def assumeFullHistory (h : History) : History := h

/-- A3. A denied call, or an ask the user rejects, does not run and returns an error result. -/
@[simp] def assumeDeniedIsError (runs : Bool) (o : Outcome) : Outcome := if runs then o else .error

/-- A4. A restart clears the plugin's memory and happens between model steps, never between the
permission checks of one step. -/
@[simp] def assumeRestart : State := {}

/-- The world: the history, the plugin's memory and the tools of the latest request. -/
structure World where
  history : History := []
  state : State := {}
  offer : List Tool := []
  deriving DecidableEq, Repr

/-- How OpenCode runs one step around the plugin's decisions. -/
def step (d : Design) (w : World) : Step → World
  | .request =>
      let s := d.onRequest w.state (assumeFullHistory w.history)
      { w with state := s, offer := offered s }
  | .call t e approved o =>
      if t ∉ w.offer then { w with history := assumeRefused w.history t } else
      let (s, e') := d.onPermission w.state t e
      let runs := e' == .allow || (e' == .ask && approved)
      { w with state := s, history := w.history ++ [⟨t, assumeDeniedIsError runs o⟩] }
  | .idle => { w with state := d.onIdle w.state, offer := [] }
  | .restart => { w with state := assumeRestart, offer := [] }

def run (d : Design) (steps : List Step) : World := steps.foldl (step d) {}

/-- Shell calls that ran. -/
def shellRuns (h : History) : Nat := h.countP fun r => r.tool == .shell && r.outcome == .ok

end PCM

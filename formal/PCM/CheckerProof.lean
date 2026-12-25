import PCM.Checker
/-!
# The checker's algorithm meets its specification

`algorithm` mirrors `checkRun` in `scripts/check-opencode-run.mjs`: one pass over the events that
stops at the first failure, tracking whether the current step has already had a tool call, then
the markup and tool-sequence checks. `algorithm_eq_valid` proves it agrees with `valid` on every
run, of any length.
-/
namespace PCM.Checker

/-- One pass over the events, as in the script. `none` is a failure; otherwise the pass returns
whether any text had markup and the tool names in order. `seen` records a tool call in the current
step; a step finish resets it. -/
def pass (sequential : Bool) (first : Sess) (seen : Bool) : List Event → Option (Bool × List Tool)
  | [] => some (false, [])
  | e :: rest =>
    if e.session != first then none else
    match e.kind with
    | .error | .unknown | .malformed | .missingText => none
    | .text m => (pass sequential first seen rest).map fun r => (m || r.1, r.2)
    | .tool t c =>
        if sequential && seen then none else
        if !c then none else (pass sequential first true rest).map fun r => (r.1, t :: r.2)
    | .finish r =>
        -- a step finish that is not the last event must have ended because of tool calls
        if !rest.isEmpty && r != .toolCalls then none else pass sequential first false rest
    | .start => pass sequential first seen rest

/-- After the pass: no markup, and exactly the expected tools. -/
def verdict (expected : List Tool) : Option (Bool × List Tool) → Bool
  | some (markup, tools) => !markup && tools == expected
  | none => false

def algorithm (sequential : Bool) (expected : List Tool) (evs : List Event) : Bool :=
  match evs with
  | [] => false
  | e :: _ =>
    (evs.getLast?.map (·.kind) == some (.finish .stop)) && verdict expected (pass sequential e.session false evs)

/-! ## The pieces of `valid`, as separate checks on a list -/

def kindOk (e : Event) : Bool :=
  e.kind != .error && e.kind != .unknown && e.kind != .missingText && e.kind != .malformed
def completedOk (e : Event) : Bool := match e.kind with | .tool _ c => c | _ => true
def finishOk (e : Event) : Bool := match e.kind with | .finish r => r == .toolCalls | _ => true
def toolCount (g : List Event) : Nat := (g.filter (isTool ·.kind)).length

/-- The step condition with `seen` tool calls already in the current step. -/
def groupsOk (seen : Bool) : List Event → Bool
  | [] => true
  | e :: rest =>
    match e.kind with
    | .tool .. => !seen && groupsOk true rest
    | .finish _ => groupsOk false rest
    | _ => groupsOk seen rest

def anyMarkup (l : List Event) : Bool := l.any fun e => e.kind == .text true
def toolsOf (l : List Event) : List Tool := l.filterMap (toolName ·.kind)

theorem text_beq (m : Bool) : (Kind.text m == Kind.text true) = m := by cases m <;> decide

theorem dropLast_all_cons (p : Event → Bool) (e : Event) (rest : List Event) :
    (e :: rest).dropLast.all p = ((rest.isEmpty || p e) && rest.dropLast.all p) := by
  cases rest <;> simp [List.dropLast]

/-- What the pass computes, stated without the pass. -/
theorem pass_eq (sequential : Bool) (first : Sess) : ∀ (seen : Bool) (l : List Event),
    pass sequential first seen l =
      if l.all (fun e => e.session == first) && l.all kindOk && l.all completedOk &&
          l.dropLast.all finishOk && (!sequential || groupsOk seen l)
      then some (anyMarkup l, toolsOf l) else none := by
  intro seen l
  induction l generalizing seen with
  | nil => simp [pass, groupsOk, anyMarkup, toolsOf]
  | cons e rest ih =>
    rw [dropLast_all_cons]
    by_cases hs : e.session = first
    · cases hk : e.kind <;>
        simp only [pass, hs, hk, bne_self_eq_false, Bool.false_eq_true, ite_false, ih, List.all_cons,
          kindOk, completedOk, finishOk, groupsOk, anyMarkup, toolsOf, List.any_cons, List.filterMap_cons,
          toolName, beq_self_eq_true, Bool.true_and] <;>
        (repeat' split) <;> simp_all [text_beq]
    · simp [pass, hs, bne_iff_ne]

theorem steps_ne_nil (l : List Event) : steps l ≠ [] := by
  cases l with
  | nil => simp [steps]
  | cons e rest =>
    simp only [steps]
    split
    · simp
    · split <;> simp

theorem toolCount_cons_tool {e : Event} {n : Tool} {c : Bool} (hk : e.kind = .tool n c) (g : List Event) :
    toolCount (e :: g) = toolCount g + 1 := by
  simp [toolCount, List.filter_cons, isTool, hk]

theorem toolCount_cons_other {e : Event} (hk : isTool e.kind = false) (g : List Event) :
    toolCount (e :: g) = toolCount g := by
  simp [toolCount, List.filter_cons, hk]

/-- The step flag of the pass says exactly that no step has more than one tool call. -/
theorem groupsOk_eq : ∀ (seen : Bool) (l : List Event),
    groupsOk seen l = (match steps l with
      | g :: gs => Decidable.decide (toolCount g + (if seen then 1 else 0) ≤ 1) && gs.all (fun g => Decidable.decide (toolCount g ≤ 1))
      | [] => true) := by
  intro seen l
  induction l generalizing seen with
  | nil => cases seen <;> simp [groupsOk, steps, toolCount]
  | cons e rest ih =>
    have hne := steps_ne_nil rest
    cases h : steps rest with
    | nil => exact absurd h hne
    | cons g gs =>
      cases hk : e.kind with
      | finish r =>
          have h0 : toolCount [e] = 0 := by simp [toolCount, isTool, hk]
          simp only [groupsOk, steps, hk, ih false, h, h0, List.all_cons]
          cases seen <;> simp
      | tool n c =>
          simp only [groupsOk, steps, hk, ih true, h, toolCount_cons_tool hk]
          cases seen <;> simp <;> omega
      | start =>
          simp only [groupsOk, steps, hk, ih seen, h, toolCount_cons_other (e := e) (by simp [isTool, hk])]
      | text m =>
          simp only [groupsOk, steps, hk, ih seen, h, toolCount_cons_other (e := e) (by simp [isTool, hk])]
      | missingText =>
          simp only [groupsOk, steps, hk, ih seen, h, toolCount_cons_other (e := e) (by simp [isTool, hk])]
      | error =>
          simp only [groupsOk, steps, hk, ih seen, h, toolCount_cons_other (e := e) (by simp [isTool, hk])]
      | unknown =>
          simp only [groupsOk, steps, hk, ih seen, h, toolCount_cons_other (e := e) (by simp [isTool, hk])]
      | malformed =>
          simp only [groupsOk, steps, hk, ih seen, h, toolCount_cons_other (e := e) (by simp [isTool, hk])]

theorem groupsOk_false (l : List Event) :
    groupsOk false l = (steps l).all (fun g => Decidable.decide (toolCount g ≤ 1)) := by
  rw [groupsOk_eq]
  cases h : steps l with
  | nil => exact absurd h (steps_ne_nil l)
  | cons g gs => simp

theorem verdict_ite (c : Prop) [Decidable c] (a : Bool) (b ex : List Tool) :
    verdict ex (if c then some (a, b) else none) = (Decidable.decide c && !a && b == ex) := by
  by_cases h : c <;> simp [h, verdict]

theorem all_some_session (l : List Event) (s : Sess) :
    (l.all fun x => some x.session == some s) = l.all (fun x => x.session == s) := by
  induction l <;> simp_all

theorem not_any_markup (l : List Event) :
    (!(l.any fun e => e.kind == .text true)) = l.all (fun e => e.kind != .text true) := by
  induction l with
  | nil => rfl
  | cons a l ih => simp only [List.any_cons, List.all_cons, Bool.not_or, ih]; rfl

/-- G5, proved: the algorithm accepts exactly the runs the specification allows, for runs of any
length. -/
theorem algorithm_eq_valid (sequential : Bool) (expected : List Tool) (evs : List Event) :
    algorithm sequential expected evs = valid sequential expected evs := by
  cases evs with
  | nil => simp [algorithm, valid]
  | cons e rest =>
    simp only [algorithm, valid, pass_eq, groupsOk_false, verdict_ite, anyMarkup, toolsOf,
      List.head?_cons, Option.map_some, all_some_session, Bool.decide_and, Bool.decide_eq_true]
    delta kindOk completedOk finishOk toolCount
    rw [not_any_markup]
    simp only [Bool.and_comm, Bool.and_left_comm, Bool.and_assoc]
    all_goals rfl

end PCM.Checker

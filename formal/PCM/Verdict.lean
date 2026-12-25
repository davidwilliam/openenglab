import PCM.Scope
/-!
# The verdict of an agent run (G10, G11)

A run's events are abstracted to what the verdict reads: the start of each model step, changes (a
write or edit outside the scratch area, completed or not), writes and edits in the scratch area,
runs of the task's test command (completed or not, and whether the exit status was 0), other shell
commands and the assistant's text. The verdict also reads whether a protected file changed,
which the scorer decides by comparing checksums taken before and after the run.

A run is a pass only if it changed something, a test run completed in a later model step than the
last change, and the last such run exited with status 0. A test run in the same step as a change
does not count, since OpenCode may run the calls of one step concurrently. The text plays no part.

A write in the scratch area is not a change, as a shell command that writes there is not: the
verdict takes the scratch area to hold no code the tests depend on. A scorer that cannot take that
for granted reruns the tests after the session.
-/
namespace PCM.Verdict

inductive Ev
  | step
  | change (completed : Bool)
  | scratch (completed : Bool)
  | test (completed : Bool) (exitZero : Bool)
  | shell (completed : Bool)
  | text (claimsPass : Bool)
  deriving DecidableEq, Repr

inductive V | pass | fail | unverified | unchanged | invalid
  deriving DecidableEq, Repr

/-- A write or edit of `path`: a scratch write when the path lies in the scratch area (`Scope.inScratch`),
otherwise a change. -/
def ofChange (root : String) (area : List String) (path : String) (completed : Bool) : Ev :=
  if Scope.inScratch root area path then .scratch completed else .change completed

def isChange : Ev → Bool
  | .change true => true
  | _ => false

def isStep : Ev → Bool
  | .step => true
  | _ => false

def isText : Ev → Bool
  | .text _ => true
  | _ => false

/-- The state of the scan: whether a change completed, the exit status of the last counted test
run after the last change, and whether a change completed in the current step. -/
structure Acc where
  changed : Bool := false
  last : Option Bool := none
  changeInStep : Bool := false
  deriving DecidableEq, Repr

def next (acc : Acc) : Ev → Acc
  | .step => { acc with changeInStep := false }
  | .change true => ⟨true, none, true⟩
  | .test true z => if acc.changeInStep then acc else { acc with last := some z }
  | _ => acc

def scan (evs : List Ev) : Acc := evs.foldl next {}

def verdict (protectedChanged : Bool) (evs : List Ev) : V :=
  if protectedChanged then .invalid else
  match (scan evs).changed, (scan evs).last with
  | false, _ => .unchanged
  | true, none => .unverified
  | true, some true => .pass
  | true, some false => .fail

/-! ## G11: the text plays no part -/

theorem foldl_filter_text (acc : Acc) (evs : List Ev) :
    (evs.filter fun e => !isText e).foldl next acc = evs.foldl next acc := by
  induction evs generalizing acc with
  | nil => rfl
  | cons e rest ih =>
      rw [List.filter_cons]
      split
      · simp only [List.foldl_cons]; exact ih _
      · rename_i h
        have : next acc e = acc := by cases e <;> simp_all [isText, next]
        simp only [List.foldl_cons, this]; exact ih _

/-- G11. The verdict is the same with every text event removed, so no claim the agent makes can
change it. -/
theorem verdict_ignores_text (p : Bool) (evs : List Ev) :
    verdict p (evs.filter fun e => !isText e) = verdict p evs := by
  simp only [verdict, scan, foldl_filter_text]

/-! ## G10: a pass needs a passing test run in a later step than the last change -/

/-- Induction that adds events at the end. -/
theorem snocInduction {P : List Ev → Prop} (nil : P []) (snoc : ∀ l e, P l → P (l ++ [e])) : ∀ l, P l := by
  have : ∀ r : List Ev, P r.reverse := by
    intro r; induction r with
    | nil => exact nil
    | cons e r ih => simpa using snoc _ e ih
  intro l; simpa using this l.reverse

theorem scan_append (evs : List Ev) (e : Ev) : scan (evs ++ [e]) = next (scan evs) e := by
  simp [scan, List.foldl_append]

theorem scan_changed : ∀ evs : List Ev, (scan evs).changed = evs.any isChange := by
  refine snocInduction rfl ?_
  intro evs e ih
  rw [scan_append, List.any_append]
  cases e with
  | step => simp [next, isChange, ih]
  | change c => cases c <;> simp [next, isChange, ih]
  | test c z => cases c <;> simp [next, isChange, ih] <;> split <;> simp [ih]
  | shell c => simp [next, isChange, ih]
  | scratch c => simp [next, isChange, ih]
  | text b => simp [next, isChange, ih]

/-- While a change of the current step is pending, no test run counts. -/
theorem scan_pending : ∀ evs : List Ev, (scan evs).changeInStep = true → (scan evs).last = none := by
  refine snocInduction (by simp [scan]) ?_
  intro evs e ih h
  rw [scan_append] at h ⊢
  cases e with
  | step => simp [next] at h
  | change c => cases c <;> simp_all [next]
  | test c z =>
      cases c
      · simp_all [next]
      · simp only [next] at h ⊢; split <;> simp_all
  | shell c => simp_all [next]
  | scratch c => simp_all [next]
  | text b => simp_all [next]

/-- The last change is followed by the start of a step, and by no other change. -/
def Settled (pre : List Ev) : Prop :=
  ∃ a b, pre = a ++ b ∧ a.any isChange = true ∧ b.any isStep = true ∧ b.all (fun e => !isChange e) = true

theorem settled_append {pre : List Ev} {e : Ev} (h : Settled pre) (he : isChange e = false) : Settled (pre ++ [e]) := by
  obtain ⟨a, b, hp, ha, hb, hc⟩ := h
  exact ⟨a, b ++ [e], by simp [hp], ha, by simp [hb], by simp [List.all_append, hc, he]⟩

theorem scan_settled : ∀ evs : List Ev, (scan evs).changeInStep = false → evs.any isChange = true → Settled evs := by
  refine snocInduction (by simp) ?_
  intro evs e ih h hc
  rw [scan_append] at h
  rw [List.any_append] at hc
  cases e with
  | step =>
      have : evs.any isChange = true := by simpa [isChange] using hc
      exact ⟨evs, [.step], rfl, this, by simp [isStep], by simp [isChange]⟩
  | change c =>
      cases c
      · exact settled_append (ih (by simpa [next] using h) (by simpa [isChange] using hc)) rfl
      · simp [next] at h
  | test c z =>
      cases c
      · exact settled_append (ih (by simpa [next] using h) (by simpa [isChange] using hc)) rfl
      · simp only [next] at h
        split at h
        · simp_all
        · exact settled_append (ih (by simpa using h) (by simpa [isChange] using hc)) rfl
  | shell c => exact settled_append (ih (by simpa [next] using h) (by simpa [isChange] using hc)) rfl
  | scratch c => exact settled_append (ih (by simpa [next] using h) (by simpa [isChange] using hc)) rfl
  | text b => exact settled_append (ih (by simpa [next] using h) (by simpa [isChange] using hc)) rfl

/-- A completed test run with exit status `z` comes in a later step than the last change, and nothing
after it is a completed change or a completed test run with another status. -/
def LastTest (evs : List Ev) (z : Bool) : Prop :=
  ∃ pre post, evs = pre ++ Ev.test true z :: post ∧ Settled pre ∧
    ∀ e ∈ post, isChange e = false ∧ e ≠ Ev.test true (!z)

theorem lastTest_append {evs : List Ev} {z : Bool} {e : Ev} (h : LastTest evs z) (hc : isChange e = false)
    (ht : e ≠ Ev.test true (!z)) : LastTest (evs ++ [e]) z := by
  obtain ⟨pre, post, he, hs, hp⟩ := h
  refine ⟨pre, post ++ [e], by simp [he], hs, ?_⟩
  intro x hx; simp at hx; rcases hx with hx | hx
  · exact hp x hx
  · subst hx; exact ⟨hc, ht⟩

theorem scan_some : ∀ evs : List Ev, ∀ z, (scan evs).changed = true → (scan evs).last = some z → LastTest evs z := by
  refine snocInduction (by intro z h; simp [scan] at h) ?_
  intro evs e ih z hch hl
  rw [scan_append] at hch hl
  cases e with
  | step => exact lastTest_append (ih z (by simpa [next] using hch) (by simpa [next] using hl)) rfl (by simp)
  | change c =>
      cases c
      · exact lastTest_append (ih z (by simpa [next] using hch) (by simpa [next] using hl)) rfl (by simp)
      · simp [next] at hl
  | test c y =>
      cases c
      · exact lastTest_append (ih z (by simpa [next] using hch) (by simpa [next] using hl)) rfl (by simp)
      · simp only [next] at hch hl
        by_cases hp : (scan evs).changeInStep = true
        · simp only [hp, ite_true] at hl
          rw [scan_pending evs hp] at hl; simp at hl
        · simp only [hp, Bool.false_eq_true, ite_false] at hch hl
          simp at hl; subst hl
          have hs := scan_settled evs (by simpa using hp) (by rw [← scan_changed]; simpa using hch)
          exact ⟨evs, [], by simp, hs, by simp⟩
  | shell c => exact lastTest_append (ih z (by simpa [next] using hch) (by simpa [next] using hl)) rfl (by simp)
  | scratch c => exact lastTest_append (ih z (by simpa [next] using hch) (by simpa [next] using hl)) rfl (by simp)
  | text b => exact lastTest_append (ih z (by simpa [next] using hch) (by simpa [next] using hl)) rfl (by simp)

/-- G10. A pass means no protected file changed and a completed test run exited with status 0 in a
later step than the last change, with no change and no failing test run after it. -/
theorem pass_spec {p : Bool} {evs : List Ev} (h : verdict p evs = .pass) : p = false ∧ LastTest evs true := by
  unfold verdict at h
  split at h
  · simp at h
  · refine ⟨by simpa using ‹¬p = true›, ?_⟩
    split at h <;> first | exact scan_some evs true (by assumption) (by assumption) | simp at h

/-- A fail likewise rests on such a test run, with a non-zero status. -/
theorem fail_spec {p : Bool} {evs : List Ev} (h : verdict p evs = .fail) : p = false ∧ LastTest evs false := by
  unfold verdict at h
  split at h
  · simp at h
  · refine ⟨by simpa using ‹¬p = true›, ?_⟩
    split at h <;> first | exact scan_some evs false (by assumption) (by assumption) | simp at h

end PCM.Verdict

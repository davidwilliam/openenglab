import PyDiff.Guard
/-! Conditions written as Python expressions. -/
namespace PyDiff
variable {I : Interp}

/-- Evaluating `e` as a test gives `b`, raises nothing and leaves the state unchanged. -/
def Clean (I : Interp) (e : E) (r : Env I) (s : I.St) (b : Bool) : Prop := e.test I r s = (.ok b, s)

/-- The condition of site `i` is the Python expression `e i`. An input on which evaluating it raises an
exception or changes the state counts as inside the condition. -/
def Unless (I : Interp) (e : Nat → E) (i : Nat) (r : Env I) (s : I.St) : Prop := ¬ Clean I (e i) r s false

/-- `a or b` with `a` cleanly false is tested as `b`. -/
theorem test_or {a b : E} {r : Env I} {s} (h : Clean I a r s false) : (E.or a b).test I r s = b.test I r s := by
  simp only [E.test]; rw [show a.test I r s = _ from h]
theorem test_and {a b : E} {r : Env I} {s} (h : Clean I a r s false) : (E.and a b).test I r s = (.ok false, s) := by
  simp only [E.test]; rw [show a.test I r s = _ from h]
theorem test_or_assoc (a b c : E) (r : Env I) (s) : (E.or a (E.or b c)).test I r s = (E.or (E.or a b) c).test I r s := by
  simp only [E.test]; rcases a.test I r s with ⟨_ | (_ | _), _⟩ <;> rfl

/-- An `if` whose test is cleanly false runs its `else` part. -/
theorem ite_clean {p n} {c : E} {a b : S} {r : Env I} {s} (h : Clean I c r s false) :
    (S.ite c a b).sem I p n r s = b.sem I p n r s := by
  simp only [S.sem]; rw [show c.test I r s = _ from h]
theorem ite_clean_true {p n} {c : E} {a b : S} {r : Env I} {s} (h : Clean I c r s true) :
    (S.ite c a b).sem I p n r s = a.sem I p n r s := by
  simp only [S.sem]; rw [show c.test I r s = _ from h]
theorem ite_congr {p n} {c d : E} {a b : S} {r : Env I} {s} (h : c.test I r s = d.test I r s) :
    (S.ite c a b).sem I p n r s = (S.ite d a b).sem I p n r s := by
  simp only [S.sem, h]

/-- What is proved about a changed function: outside the condition, for every caller, state and step bound,
and every behaviour of the primitive operations that meets the assumptions `A`. -/
def Contained (A : Interp → Prop) (c : Nat → E) (P : S) : Prop :=
  ∀ I, A I → ∀ n r s, ¬ Meets I (Unless I c) P n r s → ∀ p, (P.new.sem I p n r s).result = (P.old.sem I p n r s).result

theorem contained_of {A c P} (h : ∀ I, A I → P.sites (SiteOk I (Unless I c))) : Contained A c P :=
  fun I a n r s hc p => containment I _ P (h I a) n r s hc p
end PyDiff

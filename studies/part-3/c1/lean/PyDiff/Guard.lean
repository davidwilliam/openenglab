import PyDiff.Core
/-!
# Replacing a statement inside any program

If the old and the new version of each change site agree in every state outside the site's condition,
then the old and the new program end in the same way on every run that never reaches a site inside its
condition, whatever surrounds the sites: loops, exceptions, `with` blocks and calls to unknown code.
-/
namespace PyDiff
variable (I : Interp)

/-- No change site inside. -/
def S.flat : S → Bool
  | .seq a b | .ite _ a b | .loop _ a b | .forIn _ _ a b | .tryFinally a b => a.flat && b.flat
  | .tryExcept a _ b c => a.flat && b.flat && c.flat
  | .withAs _ _ b => b.flat
  | .site _ _ _ => false
  | _ => true

theorem flat_sem (p q : Pick I) (n : Nat) (a : S) (h : a.flat = true) : a.sem I p n = a.sem I q n := by
  induction a <;> simp_all [S.flat, S.sem]

theorem old_sem (p : Pick I) (n : Nat) (a : S) : a.old.sem I p n = a.sem I (pickOld I) n := by
  induction a <;> simp_all [S.old, S.sem, pickOld]

theorem new_sem (p : Pick I) (n : Nat) (a : S) : a.new.sem I p n = a.sem I (pickNew I) n := by
  induction a <;> simp_all [S.new, S.sem, pickNew]

/-- `g` is a guarded outcome; the old and new outcomes equal it unless it is flagged. -/
def Agree {I : Interp} (g o w : Out I) : Prop := g = .flagged ∨ (o = g ∧ w = g)

variable {I}
theorem Agree.refl (g : Out I) : Agree g g g := .inr ⟨rfl, rfl⟩

theorem Agree.bind {g o w : Out I} {f f₁ f₂ : Sem I} (h : Agree g o w) (k : ∀ r s, Agree (f r s) (f₁ r s) (f₂ r s)) :
    Agree (g.bind f) (o.bind f₁) (w.bind f₂) := by
  rcases h with h | ⟨h₁, h₂⟩
  · subst h; exact .inl rfl
  · rw [h₁, h₂]; cases g <;> first | exact k _ _ | exact .refl _

theorem Agree.loop {t} {b b₁ b₂ e e₁ e₂ : Sem I} (hb : ∀ r s, Agree (b r s) (b₁ r s) (b₂ r s))
    (he : ∀ r s, Agree (e r s) (e₁ r s) (e₂ r s)) (n : Nat) (r s) :
    Agree (loopSem I t b e n r s) (loopSem I t b₁ e₁ n r s) (loopSem I t b₂ e₂ n r s) := by
  induction n generalizing r s with
  | zero => exact .refl _
  | succ n ih =>
    simp only [loopSem]
    rcases t r s with ⟨x | x, s'⟩
    · exact .refl _
    · cases x
      · exact he _ _
      · rcases hb r s' with h | ⟨h₁, h₂⟩
        · simp only [h]; exact .inl rfl
        · simp only [h₁, h₂]; cases b r s' <;> first | exact ih _ _ | exact .refl _

theorem Agree.for {it x} {b b₁ b₂ e e₁ e₂ : Sem I} (hb : ∀ r s, Agree (b r s) (b₁ r s) (b₂ r s))
    (he : ∀ r s, Agree (e r s) (e₁ r s) (e₂ r s)) (n : Nat) (r s) :
    Agree (forSem I it x b e n r s) (forSem I it x b₁ e₁ n r s) (forSem I it x b₂ e₂ n r s) := by
  induction n generalizing r s with
  | zero => exact .refl _
  | succ n ih =>
    simp only [forSem]
    rcases I.next it s with ⟨y | (_ | v), s'⟩
    · exact .refl _
    · exact he _ _
    · rcases hb (r.set x v) s' with h | ⟨h₁, h₂⟩
      · simp only [h]; exact .inl rfl
      · simp only [h₁, h₂]; cases b (r.set x v) s' <;> first | exact ih _ _ | exact .refl _

variable (I)
/-- The obligation of one change site. -/
def SiteOk (c : Nat → Env I → I.St → Prop) (i : Nat) (a b : S) : Prop :=
  a.flat = true ∧ b.flat = true ∧
    ∀ n r s, ¬ c i r s → a.sem I (pickOld I) n r s = b.sem I (pickOld I) n r s

theorem guard_agree (c : Nat → Env I → I.St → Prop) (n : Nat) (P : S) (h : P.sites (SiteOk I c)) (r s) :
    Agree (P.sem I (pickGuard I c) n r s) (P.sem I (pickOld I) n r s) (P.sem I (pickNew I) n r s) := by
  induction P generalizing r s with
  | skip | expr | assign | del | ret | raise | brk | cont => exact .refl _
  | seq a b iha ihb => exact (iha h.1 r s).bind (ihb h.2)
  | ite t a b iha ihb =>
    simp only [S.sem]; rcases E.test I t r s with ⟨x | x, s'⟩
    · exact .refl _
    · cases x
      · exact ihb h.2 _ _
      · exact iha h.1 _ _
  | loop t a b iha ihb => exact Agree.loop (iha h.1) (ihb h.2) n r s
  | forIn x i a b iha ihb =>
    simp only [S.sem, ofE]; rcases i.eval I r s with ⟨y | y, s'⟩
    · exact .refl _
    · simp only []; rcases I.prim "iter" _ s' with ⟨z | z, s''⟩
      · exact .refl _
      · exact Agree.for (iha h.1) (ihb h.2) n _ _
  | tryExcept a x b e iha ihb ihe =>
    simp only [S.sem]; rcases iha h.1 r s with g | ⟨g₁, g₂⟩
    · simp only [g]; exact .inl rfl
    · simp only [g₁, g₂]; cases a.sem I (pickGuard I c) n r s <;>
        first | exact ihe h.2.2 _ _ | exact ihb h.2.1 _ _ | exact .refl _
  | tryFinally a b iha ihb =>
    simp only [S.sem]; rcases iha h.1 r s with g | ⟨g₁, g₂⟩
    · simp only [g]; exact .inl rfl
    · simp only [g₁, g₂]; cases a.sem I (pickGuard I c) n r s <;>
        first | exact ihb h.2 _ _ | exact (ihb h.2 _ _).bind fun _ _ => .refl _ | exact .refl _
  | withAs e x b ih =>
    simp only [S.sem, ofE]; rcases e.eval I r s with ⟨y | y, s'⟩
    · exact .refl _
    · simp only []; rcases I.prim "with.enter" _ s' with ⟨z | z, s''⟩
      · exact .refl _
      · simp only []; rcases ih h (r.set x z) s'' with g | ⟨g₁, g₂⟩
        · simp only [g]; exact .inl rfl
        · simp only [g₁, g₂]; exact .refl _
  | site i a b =>
    obtain ⟨fa, fb, h⟩ := h
    simp only [S.sem, pickGuard, pickOld, pickNew]
    split
    · exact .inl rfl
    · rename_i hc
      rw [flat_sem I (pickGuard I c) (pickOld I) n a fa, flat_sem I (pickNew I) (pickOld I) n b fb]
      exact .inr ⟨rfl, (h n r s hc).symm⟩

/-- The run of the old program meets a change site inside its condition within `n` steps. -/
def Meets (c : Nat → Env I → I.St → Prop) (P : S) (n : Nat) (r : Env I) (s : I.St) : Prop :=
  P.sem I (pickGuard I c) n r s = .flagged

/-- **Containment.** Outside the condition, the patched function returns the same value, raises the same
exception and leaves the same state as the original, and is still running after `n` steps exactly when the
original is, whatever the primitive operations do. -/
theorem containment (c : Nat → Env I → I.St → Prop) (P : S) (h : P.sites (SiteOk I c)) (n : Nat) (r s)
    (hc : ¬ Meets I c P n r s) (p : Pick I) :
    (P.new.sem I p n r s).result = (P.old.sem I p n r s).result := by
  rcases guard_agree I c n P h r s with g | ⟨g₁, g₂⟩
  · exact absurd g hc
  · rw [new_sem, old_sem, g₁, g₂]

end PyDiff

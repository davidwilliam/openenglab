import PyDiff.Cond
/-! Lemmas for the proofs. Not part of the claim. -/
namespace PyDiff
/- lemmas -/
/-- Evaluating `e` gives the value `v` and changes nothing. -/
def Gives (I : Interp) (e : E) (r : Env I) (s : I.St) (v : I.V) : Prop := e.eval I r s = (.ok [v], s)
theorem set_self {I : Interp} {r : Env I} {x : String} {v : I.V} (h : r x = some v) : r.set x v = r := by
  funext y; simp only [Env.set]; split
  · rename_i e; rw [e, h]
  · rfl
theorem loc_gives {I : Interp} {r : Env I} {s x v} (h : Gives I (.loc x) r s v) : r x = some v := by
  simp only [Gives, E.eval] at h
  split at h
  · rename_i w hw; simp_all
  · rename_i hw; split at h <;> simp at h
theorem ite_same {I : Interp} {p n} {c d : E} {a b : S} {r : Env I} {s} {t : Bool} (h : Clean I c r s t) (k : Clean I d r s t) :
    (S.ite c a b).sem I p n r s = (S.ite d a b).sem I p n r s := ite_congr (Eq.trans h k.symm)
theorem assign_gives {I : Interp} {p n} {e : E} {x : String} {r : Env I} {s v} (h : Gives I e r s v) :
    (S.assign x e).sem I p n r s = .normal (r.set x v) s := by
  simp only [S.sem]; rw [show e.eval I r s = _ from h]; rfl
theorem ret_gives {I : Interp} {p n} {e : E} {r : Env I} {s v} (h : Gives I e r s v) :
    (S.ret e).sem I p n r s = .ret v r s := by
  simp only [S.sem]; rw [show e.eval I r s = _ from h]; rfl
theorem clean_not {I : Interp} {e : E} {r : Env I} {s} (h : Clean I (.not e) r s false) : Clean I e r s true := by
  simp only [Clean, E.test] at h ⊢
  revert h; rcases e.test I r s with ⟨_ | (_ | _), _⟩ <;> simp
theorem op_congr {I : Interp} {t} {a b : E} {r : Env I} {s} (h : a.eval I r s = b.eval I r s) :
    (E.op t a).eval I r s = (E.op t b).eval I r s := by simp only [E.eval, h]
theorem cons_congr {I : Interp} {a b c d : E} {r : Env I} {s} (h : a.eval I r s = b.eval I r s)
    (k : ∀ s, c.eval I r s = d.eval I r s) : (E.cons a c).eval I r s = (E.cons b d).eval I r s := by
  simp only [E.eval, h, k]
theorem cons_gives {I : Interp} {a c d : E} {r : Env I} {s v} (h : Gives I a r s v)
    (k : c.eval I r s = d.eval I r s) : (E.cons a c).eval I r s = (E.cons a d).eval I r s := by
  simp only [E.eval]; rw [show a.eval I r s = _ from h]; simp only [k]
theorem cons_loc {I : Interp} {x : String} {c d : E} {r : Env I} {s}
    (k : c.eval I r s = d.eval I r s) : (E.cons (.loc x) c).eval I r s = (E.cons (.loc x) d).eval I r s := by
  simp only [E.eval]; rcases r x with _ | v
  · rcases I.prim ("unbound:" ++ x) [] s with ⟨_ | _, _⟩ <;> rfl
  · simp only [k]
theorem assign_congr {I : Interp} {p n} {a b : E} {x : String} {r : Env I} {s} (h : a.eval I r s = b.eval I r s) :
    (S.assign x a).sem I p n r s = (S.assign x b).sem I p n r s := by simp only [S.sem, h]
theorem seq_congr {I : Interp} {p n} {a b c : S} {r : Env I} {s} (h : a.sem I p n r s = b.sem I p n r s) :
    (S.seq a c).sem I p n r s = (S.seq b c).sem I p n r s := by simp only [S.sem, h]
theorem with_congr {I : Interp} {p n} {a b : E} {x : String} {c : S} {r : Env I} {s} (h : a.eval I r s = b.eval I r s) :
    (S.withAs a x c).sem I p n r s = (S.withAs b x c).sem I p n r s := by simp only [S.sem, h]

/-! The new version may set extra local variables `X` that the shared code never reads. -/
def EqOff {I : Interp} (X : List String) (r t : Env I) : Prop := ∀ y, y ∉ X → r y = t y
def EqO {I : Interp} (X : List String) : Out I → Out I → Prop
  | .normal r s, .normal t u => EqOff X r t ∧ s = u
  | .ret v r s, .ret w t u => v = w ∧ EqOff X r t ∧ s = u
  | .exc v r s, .exc w t u => v = w ∧ EqOff X r t ∧ s = u
  | .brk r s, .brk t u => EqOff X r t ∧ s = u
  | .cont r s, .cont t u => EqOff X r t ∧ s = u
  | .timeout, .timeout => True
  | .flagged, .flagged => True
  | _, _ => False
def E.free (X : List String) : E → Bool
  | .nil | .const _ => true
  | .loc x => !X.contains x
  | .op _ a | .not a => a.free X
  | .cons a b | .and a b | .or a b => a.free X && b.free X
  | .ite a b c => a.free X && b.free X && c.free X
def S.free (X : List String) : S → Bool
  | .skip | .brk | .cont | .site _ _ _ => true
  | .seq a b | .tryFinally a b => a.free X && b.free X
  | .expr e | .assign _ e | .ret e | .raise e => E.free X e
  | .del x => !X.contains x
  | .ite c a b | .loop c a b | .forIn _ c a b => E.free X c && a.free X && b.free X
  | .tryExcept a _ b c => a.free X && b.free X && c.free X
  | .withAs e _ b => E.free X e && b.free X
theorem EqOff.set {I : Interp} {X} {r t : Env I} (h : EqOff X r t) (x v) : EqOff X (r.set x v) (t.set x v) := by
  intro y hy; simp only [Env.set]; split
  · rfl
  · exact h y hy
theorem EqOff.unset {I : Interp} {X} {r t : Env I} (h : EqOff X r t) (x) : EqOff X (r.unset x) (t.unset x) := by
  intro y hy; simp only [Env.unset]; split
  · rfl
  · exact h y hy
theorem EqOff.new {I : Interp} {X} {r t : Env I} {x v} (h : EqOff X r t) (hx : x ∈ X) : EqOff X r (t.set x v) := by
  intro y hy; simp only [Env.set]; split
  · rename_i e; exact absurd (e ▸ hx) hy
  · exact h y hy
theorem eval_off {I : Interp} {X} {r t : Env I} (h : EqOff X r t) (e : E) (f : e.free X = true) :
    (∀ s, e.eval I r s = e.eval I t s) ∧ (∀ s, e.test I r s = e.test I t s) := by
  induction e with
  | nil | const => exact ⟨fun _ => rfl, fun _ => rfl⟩
  | loc x =>
    have : r x = t x := h x (by simpa [E.free] using f)
    exact ⟨fun s => by simp only [E.eval, this], fun s => by simp only [E.test, this]⟩
  | op g a ih => have ih := ih f; exact ⟨fun s => by simp only [E.eval, ih.1], fun s => by simp only [E.test, ih.1]⟩
  | not a ih => have ih := ih f; exact ⟨fun s => by simp only [E.eval, ih.2], fun s => by simp only [E.test, ih.2]⟩
  | cons a b iha ihb | and a b iha ihb | or a b iha ihb =>
    simp only [E.free, Bool.and_eq_true] at f
    have iha := iha f.1; have ihb := ihb f.2
    exact ⟨fun s => by simp only [E.eval, iha.1, ihb.1], fun s => by simp only [E.test, iha.1, ihb.1, iha.2, ihb.2]⟩
  | ite a b c iha ihb ihc =>
    simp only [E.free, Bool.and_eq_true] at f
    have iha := iha f.1.1; have ihb := ihb f.1.2; have ihc := ihc f.2
    exact ⟨fun s => by simp only [E.eval, iha.2, ihb.1, ihc.1], fun s => by simp only [E.test, iha.2, ihb.2, ihc.2]⟩
theorem EqO.result {I : Interp} {X} {o w : Out I} (h : EqO X o w) : w.result = o.result := by
  cases o <;> cases w <;> simp_all [EqO, Out.result]
def AgreeO {I : Interp} (X : List String) (g o w : Out I) : Prop := g = .flagged ∨ (o = g ∧ EqO X g w)
theorem AgreeO.bind {I : Interp} {X} {g o w : Out I} {f f₁ f₂ : Sem I} (h : AgreeO X g o w)
    (k : ∀ r t s, EqOff X r t → AgreeO X (f r s) (f₁ r s) (f₂ t s)) : AgreeO X (g.bind f) (o.bind f₁) (w.bind f₂) := by
  rcases h with h | ⟨h₁, h₂⟩
  · subst h; exact .inl rfl
  · subst h₁; cases o <;> cases w <;> simp only [EqO] at h₂ <;>
      first | exact h₂.elim | (obtain ⟨q, rfl⟩ := h₂; exact k _ _ _ q) | exact .inr ⟨rfl, h₂⟩
theorem AgreeO.loop {I : Interp} {X} {t t' : Env I → I.St → Except I.V Bool × I.St} {b b₁ b₂ e e₁ e₂ : Sem I}
    (ht : ∀ r r' s, EqOff X r r' → t r s = t' r' s)
    (hb : ∀ r r' s, EqOff X r r' → AgreeO X (b r s) (b₁ r s) (b₂ r' s))
    (he : ∀ r r' s, EqOff X r r' → AgreeO X (e r s) (e₁ r s) (e₂ r' s)) (n : Nat) (r r' s) (h : EqOff X r r') :
    AgreeO X (loopSem I t b e n r s) (loopSem I t b₁ e₁ n r s) (loopSem I t' b₂ e₂ n r' s) := by
  induction n generalizing r r' s with
  | zero => exact .inr ⟨rfl, trivial⟩
  | succ n ih =>
    simp only [loopSem, ← ht r r' s h]
    rcases t r s with ⟨x | x, s'⟩
    · exact .inr ⟨rfl, rfl, h, rfl⟩
    · cases x
      · exact he _ _ _ h
      · rcases hb r r' s' h with g | ⟨g₁, g₂⟩
        · simp only [g]; exact .inl rfl
        · simp only [g₁]; revert g₂; cases b r s' <;> cases b₂ r' s' <;> simp only [EqO] <;> intro g₂ <;>
            first | exact g₂.elim | (obtain ⟨q, rfl⟩ := g₂; first | exact ih _ _ _ q | exact .inr ⟨rfl, q, rfl⟩) | exact .inr ⟨rfl, g₂⟩
theorem AgreeO.for {I : Interp} {X} {it : I.V} {x} {b b₁ b₂ e e₁ e₂ : Sem I}
    (hb : ∀ r r' s, EqOff X r r' → AgreeO X (b r s) (b₁ r s) (b₂ r' s))
    (he : ∀ r r' s, EqOff X r r' → AgreeO X (e r s) (e₁ r s) (e₂ r' s)) (n : Nat) (r r' s) (h : EqOff X r r') :
    AgreeO X (forSem I it x b e n r s) (forSem I it x b₁ e₁ n r s) (forSem I it x b₂ e₂ n r' s) := by
  induction n generalizing r r' s with
  | zero => exact .inr ⟨rfl, trivial⟩
  | succ n ih =>
    simp only [forSem]
    rcases I.next it s with ⟨y | (_ | v), s'⟩
    · exact .inr ⟨rfl, rfl, h, rfl⟩
    · exact he _ _ _ h
    · rcases hb (r.set x v) (r'.set x v) s' (h.set x v) with g | ⟨g₁, g₂⟩
      · simp only [g]; exact .inl rfl
      · simp only [g₁]; revert g₂; cases b (r.set x v) s' <;> cases b₂ (r'.set x v) s' <;> simp only [EqO] <;> intro g₂ <;>
          first | exact g₂.elim | (obtain ⟨q, rfl⟩ := g₂; first | exact ih _ _ _ q | exact .inr ⟨rfl, q, rfl⟩) | exact .inr ⟨rfl, g₂⟩
/-- The obligation of one change site when the new version may set the locals `X`. -/
def SiteOff (I : Interp) (X : List String) (c : Nat → Env I → I.St → Prop) (i : Nat) (a b : S) : Prop :=
  a.flat = true ∧ b.flat = true ∧ ∀ n r t s, EqOff X r t → ¬ c i r s →
    EqO X (a.sem I (pickOld I) n r s) (b.sem I (pickOld I) n t s)
theorem guard_off {I : Interp} {X} (c : Nat → Env I → I.St → Prop) (n : Nat) (P : S) (f : P.free X = true)
    (h : P.sites (SiteOff I X c)) (r t s) (q : EqOff X r t) :
    AgreeO X (P.sem I (pickGuard I c) n r s) (P.sem I (pickOld I) n r s) (P.sem I (pickNew I) n t s) := by
  induction P generalizing r t s with
  | skip | brk | cont => exact .inr ⟨rfl, q, rfl⟩
  | expr e | assign x e | ret e | raise e =>
    simp only [S.sem, ← (eval_off q e f).1 s]; rcases e.eval I r s with ⟨y | y, s'⟩
    · exact .inr ⟨rfl, rfl, q, rfl⟩
    · first | exact .inr ⟨rfl, q, rfl⟩ | exact .inr ⟨rfl, q.set _ _, rfl⟩ | exact .inr ⟨rfl, rfl, q, rfl⟩
  | del x =>
    have e : r x = t x := q x (by simpa [S.free] using f)
    simp only [S.sem, ← e]; rcases r x with _ | v
    · rcases I.prim ("unbound:" ++ x) [] s with ⟨y | y, s'⟩ <;> exact .inr ⟨rfl, rfl, q, rfl⟩
    · exact .inr ⟨rfl, q.unset x, rfl⟩
  | seq a b iha ihb =>
    simp only [S.free, Bool.and_eq_true] at f
    exact (iha f.1 h.1 r t s q).bind fun r t s q => ihb f.2 h.2 r t s q
  | ite e a b iha ihb =>
    simp only [S.free, Bool.and_eq_true] at f
    simp only [S.sem, ← (eval_off q e f.1.1).2 s]; rcases E.test I e r s with ⟨x | x, s'⟩
    · exact .inr ⟨rfl, rfl, q, rfl⟩
    · cases x
      · exact ihb f.2 h.2 _ _ _ q
      · exact iha f.1.2 h.1 _ _ _ q
  | loop e a b iha ihb =>
    simp only [S.free, Bool.and_eq_true] at f
    exact AgreeO.loop (fun r t s q => (eval_off q e f.1.1).2 s) (fun r t s q => iha f.1.2 h.1 r t s q)
      (fun r t s q => ihb f.2 h.2 r t s q) n r t s q
  | forIn x e a b iha ihb =>
    simp only [S.free, Bool.and_eq_true] at f
    simp only [S.sem, ofE, ← (eval_off q e f.1.1).1 s]; rcases e.eval I r s with ⟨y | y, s'⟩
    · exact .inr ⟨rfl, rfl, q, rfl⟩
    · simp only []; rcases I.prim "iter" _ s' with ⟨z | z, s''⟩
      · exact .inr ⟨rfl, rfl, q, rfl⟩
      · exact AgreeO.for (fun r t s q => iha f.1.2 h.1 r t s q) (fun r t s q => ihb f.2 h.2 r t s q) n _ _ _ q
  | tryExcept a x b e iha ihb ihe =>
    simp only [S.free, Bool.and_eq_true] at f
    simp only [S.sem]; rcases iha f.1.1 h.1 r t s q with g | ⟨g₁, g₂⟩
    · simp only [g]; exact .inl rfl
    · simp only [g₁]; revert g₂
      cases a.sem I (pickGuard I c) n r s <;> cases a.sem I (pickNew I) n t s <;> simp only [EqO] <;> intro g₂ <;>
        first
        | exact g₂.elim
        | (obtain ⟨q, rfl⟩ := g₂; first | exact ihe f.2 h.2.2 _ _ _ q | exact .inr ⟨rfl, q, rfl⟩)
        | (obtain ⟨rfl, q, rfl⟩ := g₂; first | exact ihb f.1.2 h.2.1 _ _ _ (q.set _ _) | exact .inr ⟨rfl, rfl, q, rfl⟩)
        | exact .inr ⟨rfl, g₂⟩
  | tryFinally a b iha ihb =>
    simp only [S.free, Bool.and_eq_true] at f
    simp only [S.sem]; rcases iha f.1 h.1 r t s q with g | ⟨g₁, g₂⟩
    · simp only [g]; exact .inl rfl
    · simp only [g₁]; revert g₂
      cases a.sem I (pickGuard I c) n r s <;> cases a.sem I (pickNew I) n t s <;> simp only [EqO] <;> intro g₂ <;>
        first
        | exact g₂.elim
        | (obtain ⟨q, rfl⟩ := g₂; first
            | exact ihb f.2 h.2 _ _ _ q
            | exact (ihb f.2 h.2 _ _ _ q).bind fun _ _ _ q => .inr ⟨rfl, q, rfl⟩)
        | (obtain ⟨rfl, q, rfl⟩ := g₂; exact (ihb f.2 h.2 _ _ _ q).bind fun _ _ _ q => .inr ⟨rfl, rfl, q, rfl⟩)
        | exact .inr ⟨rfl, g₂⟩
  | withAs e x b ih =>
    simp only [S.free, Bool.and_eq_true] at f
    simp only [S.sem, ofE, ← (eval_off q e f.1).1 s]; rcases e.eval I r s with ⟨y | y, s'⟩
    · exact .inr ⟨rfl, rfl, q, rfl⟩
    · simp only []; rcases I.prim "with.enter" _ s' with ⟨z | z, s''⟩
      · exact .inr ⟨rfl, rfl, q, rfl⟩
      · simp only []; rcases ih f.2 h (r.set x z) (t.set x z) s'' (q.set x z) with g | ⟨g₁, g₂⟩
        · simp only [g]; exact .inl rfl
        · simp only [g₁]; revert g₂
          cases b.sem I (pickGuard I c) n (r.set x z) s'' <;> cases b.sem I (pickNew I) n (t.set x z) s'' <;>
            simp only [EqO] <;> intro g₂ <;>
            first
            | exact g₂.elim
            | (obtain ⟨q, rfl⟩ := g₂; simp only [exitWith]; rcases I.prim "with.exit" _ _ with ⟨_ | _, _⟩ <;>
                first | exact .inr ⟨rfl, q, rfl⟩ | exact .inr ⟨rfl, rfl, q, rfl⟩)
            | (obtain ⟨rfl, q, rfl⟩ := g₂; simp only [exitWith]; rcases I.prim "with.exit" _ _ with ⟨_ | w, u⟩
               · exact .inr ⟨rfl, rfl, q, rfl⟩
               · first
                 | exact .inr ⟨rfl, rfl, q, rfl⟩
                 | (simp only []; rcases I.truth w u with ⟨_ | (_ | _), _⟩ <;>
                     first | exact .inr ⟨rfl, rfl, q, rfl⟩ | exact .inr ⟨rfl, q, rfl⟩))
            | exact .inr ⟨rfl, g₂⟩
  | site i a b =>
    obtain ⟨fa, fb, h⟩ := h
    simp only [S.sem, pickGuard, pickOld, pickNew]
    split
    · exact .inl rfl
    · rename_i hc
      rw [flat_sem I (pickGuard I c) (pickOld I) n a fa, flat_sem I (pickNew I) (pickOld I) n b fb]
      exact .inr ⟨rfl, h n r t s q hc⟩
/-- Containment when the new version sets extra locals that the shared code never reads. -/
theorem contained_off {A c P} (X : List String) (f : P.free X = true)
    (h : ∀ I, A I → P.sites (SiteOff I X (Unless I c))) : Contained A c P := by
  intro I a n r s hc p
  rcases guard_off (Unless I c) n P f (h I a) r r s (fun _ _ => rfl) with g | ⟨g₁, g₂⟩
  · exact absurd g hc
  · rw [new_sem, old_sem, g₁]; exact g₂.result
theorem op_test {I : Interp} {t} {a : E} {r : Env I} {s v} (h : Gives I (.op t a) r s v) : (E.op t a).test I r s = I.truth v s := by
  simp only [Gives, E.eval] at h; simp only [E.test]
  revert h; rcases a.eval I r s with ⟨_ | u, s₁⟩
  · intro h; simp at h
  · simp only []; rcases I.prim t u s₁ with ⟨_ | w, s₂⟩ <;> intro h <;> simp at h ⊢
    obtain ⟨rfl, rfl⟩ := h; rfl
theorem loc_test {I : Interp} {x : String} {r : Env I} {s v} (h : r x = some v) : (E.loc x).test I r s = I.truth v s := by
  simp only [E.test, h]
theorem gives_off {I : Interp} {X} {r t : Env I} {e : E} {s v} (h : EqOff X r t) (f : e.free X = true) (g : Gives I e r s v) :
    Gives I e t s v := by rw [Gives, ← (eval_off h e f).1 s]; exact g
theorem seq_normal {I : Interp} {p n} {a b : S} {r t : Env I} {s u} (h : a.sem I p n r s = .normal t u) :
    (S.seq a b).sem I p n r s = b.sem I p n t u := by simp only [S.sem, h, Out.bind]
theorem cons_ok {I : Interp} {a b : E} {r : Env I} {s u v} (h : a.eval I r s = (.ok u, s)) (k : b.eval I r s = (.ok v, s)) :
    (E.cons a b).eval I r s = (.ok (u ++ v), s) := by simp only [E.eval, h, k]
/-- The same operation on the same argument values. -/
theorem op_same {I : Interp} {t} {a b : E} {r q : Env I} {s} (h : a.eval I r s = b.eval I q s) :
    (E.op t a).eval I r s = (E.op t b).eval I q s := by simp only [E.eval, h]
theorem ret_same {I : Interp} {X} {p n} {a b : E} {r t : Env I} {s} (q : EqOff X r t) (h : a.eval I r s = b.eval I t s) :
    EqO X ((S.ret a).sem I p n r s) ((S.ret b).sem I p n t s) := by
  simp only [S.sem, ← h]; rcases a.eval I r s with ⟨_ | _, _⟩ <;> exact ⟨rfl, q, rfl⟩
theorem or_false {I : Interp} {a b : E} {r : Env I} {s v} (h : Gives I a r s v) (k : I.truth v s = (.ok false, s)) :
    (E.or a b).eval I r s = b.eval I r s := by
  simp only [E.eval]; rw [show a.eval I r s = _ from h]; simp only [List.headD, k]

end PyDiff

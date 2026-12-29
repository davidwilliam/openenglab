def first : E := .op "item" (.cons (.op "attr:select" (.cons (.loc "self") .nil)) (.cons (.const (.int 0)) .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false →
  (∃ v, Gives I first r s v) ∧ (∃ g, Gives I (.op "global:getattr" .nil) r s g) ∧ ∃ w, Gives I (cond 0) r s w
def X : List String := ["select"]
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOff I X (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r t s q h => ?_⟩
  have h := Classical.not_not.mp h
  obtain ⟨⟨v, h₁⟩, ⟨g, h₂⟩, ⟨w, h₃⟩⟩ := a r s h
  have t₃ : I.truth w s = (.ok false, s) := (op_test h₃).symm.trans h
  have q₁ : EqOff X r (t.set "select" v) := q.new (by decide)
  have e₁ := assign_gives (p := pickOld I) (n := n) (x := "select") (gives_off q (by decide) h₁)
  have g₂ := gives_off q₁ (by decide) h₂
  have l : (E.loc "select").eval I (t.set "select" v) s = (.ok [v], s) := by simp [E.eval]
  have m : (E.cons (.const (.str "target")) (.cons (.const .none) .nil)).eval I r s = (.ok [I.const (.str "target"), I.const .none], s) := rfl
  have m' : (E.cons (.const (.str "target")) (.cons (.const .none) .nil)).eval I (t.set "select" v) s = (.ok [I.const (.str "target"), I.const .none], s) := rfl
  have k : Gives I (.op "call(_,_,_)" (.cons (.op "global:getattr" .nil) (.cons (.loc "select") (.cons (.const (.str "target")) (.cons (.const .none) .nil))))) (t.set "select" v) s w :=
    (op_same ((cons_ok g₂ (cons_ok l m')).trans (cons_ok h₂ (cons_ok h₁ m)).symm)).trans h₃
  have e : new0.sem I (pickOld I) n t s = _ := seq_normal e₁
  rw [e]
  exact ret_same q₁ ((op_same ((cons_ok h₁ rfl).trans (cons_ok l rfl).symm)).trans (or_false k t₃).symm)
theorem main : Contained A cond prog := contained_off X (by decide) fun I a => sites I a

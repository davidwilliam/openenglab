def dash : E := .op "attr:_dash_pattern" (.cons (.loc "self") .nil)
def zeroed : E := .op "tuple:__" (.cons (.const (.int 0)) (.cons (.op "item" (.cons dash (.cons (.const (.int 1)) .nil))) .nil))
def cm : E := .op "attr:_setattr_cm" (.cons (.op "global:cbook" .nil) .nil)
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false →
  (∃ v, Gives I zeroed r s v ∧ Gives I dash r s v) ∧ ∃ w, Gives I cm r s w
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  obtain ⟨⟨v, h₁, h₂⟩, w, h₃⟩ := a r s (Classical.not_not.mp h)
  exact with_congr (op_congr (cons_gives h₃ (cons_loc (cons_congr (Eq.trans h₁ h₂.symm) fun _ => rfl))))

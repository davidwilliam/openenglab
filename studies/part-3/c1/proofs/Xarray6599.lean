/-- `x.dtype.kind in "mM"` and `x.dtype.kind == "M"`. -/
def inMM : E := .op "cmp:In" (.cons (.op "attr:kind" (.cons (.op "attr:dtype" (.cons (.loc "x") .nil)) .nil)) (.cons (.const (.str "mM")) .nil))
def eqM : E := .op "cmp:Eq" (.cons (.op "attr:kind" (.cons (.op "attr:dtype" (.cons (.loc "x") .nil)) .nil)) (.cons (.const (.str "M")) .nil))
/-- Assumption: when `x.dtype.kind == "m"` is cleanly false, both tests give the same answer and change nothing. -/
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → ∃ b, Clean I inMM r s b ∧ Clean I eqM r s b
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨⟨rfl, rfl, fun n r s h => ?_⟩, by simp [S.sites]⟩
  have h := Classical.not_not.mp h
  obtain ⟨b, h₁, h₂⟩ := a r s h
  refine (ite_congr (d := eqM) (Eq.trans h₁ h₂.symm)).trans ?_
  cases b
  · exact (ite_clean h₂).trans ((ite_clean h₂).trans (ite_clean h)).symm
  · exact (ite_clean_true h₂).trans (ite_clean_true h₂).symm

def native : E := .op "call(_)" (.cons (.op "global:to_native_string" .nil) (.cons (.loc "data") .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → ∃ v, Gives I native r s v ∧ Gives I (.loc "data") r s v
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  obtain ⟨v, h₁, h₂⟩ := a r s (Classical.not_not.mp h)
  exact (ret_gives h₁).trans (ret_gives h₂).symm

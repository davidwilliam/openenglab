def norm : E := .op "call(_)" (.cons (.op "attr:normpath" (.cons (.op "attr:path" (.cons (.op "global:os" .nil) .nil)) .nil)) (.cons (.loc "element") .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → ∃ v, Gives I (.loc "element") r s v ∧ Gives I norm r s v
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨⟨rfl, rfl, fun n r s h => ?_⟩, by simp [S.sites]⟩
  obtain ⟨v, h₁, h₂⟩ := a r s (Classical.not_not.mp h)
  exact ((assign_gives h₂).trans (by rw [set_self (loc_gives h₁)]; rfl)).symm

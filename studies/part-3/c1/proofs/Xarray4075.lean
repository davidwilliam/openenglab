theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨trivial, ⟨rfl, rfl, fun n r s h => ?_⟩, by simp [S.sites]⟩
  exact (ite_clean (Classical.not_not.mp h)).symm

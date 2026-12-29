theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨⟨rfl, rfl, fun n r s h => ?_⟩, ?_⟩
  · exact (ite_clean (Classical.not_not.mp h)).symm
  · simp [S.sites]

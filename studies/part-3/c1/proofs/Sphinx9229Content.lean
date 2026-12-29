theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨⟨rfl, rfl, fun n r s h => ?_⟩, by simp [S.sites]⟩
  have h := Classical.not_not.mp h
  exact (ite_clean h).trans (ite_clean (test_and h)).symm

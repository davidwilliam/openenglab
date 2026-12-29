theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have h := Classical.not_not.mp h
  exact (ite_congr ((test_or_assoc _ _ _ r s).trans (test_or h))).symm

theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  exact ite_clean (Classical.not_not.mp h)

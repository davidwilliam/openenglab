def native : E := .op "call(_)" (.cons (.op "global:to_native_string" .nil) (.cons (.loc "params") .nil))
def isText : E := .op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "params") (.cons (.op "tuple:__" (.cons (.op "global:str" .nil) (.cons (.op "global:bytes" .nil) .nil))) .nil)))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → Clean I isText r s false ∨
  (Clean I isText r s true ∧ ∃ v, Gives I native r s v ∧ Gives I (.loc "params") r s v)
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  rcases a r s (Classical.not_not.mp h) with h₁ | ⟨h₁, v, h₂, h₃⟩
  · exact (ite_clean h₁).symm
  · refine Eq.trans ?_ (ite_clean_true h₁).symm
    exact ((assign_gives h₂).trans (by rw [set_self (loc_gives h₃)]; rfl)).symm

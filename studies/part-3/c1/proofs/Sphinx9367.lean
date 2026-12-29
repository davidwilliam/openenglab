/-- `node.elts` and `len(node.elts) == 0`. -/
def elts : E := .op "attr:elts" (.cons (.loc "node") .nil)
def isEmpty : E := .op "cmp:Eq" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons elts .nil))) (.cons (.const (.int 0)) .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → ∃ b, Clean I elts r s b ∧ Clean I isEmpty r s (!b)
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have h := Classical.not_not.mp h
  obtain ⟨b, h₁, h₂⟩ := a r s h
  cases b
  · exact (ite_clean h₁).trans (ite_clean_true h₂).symm
  · exact (ite_clean_true h₁).trans ((ite_clean h₂).trans (ite_clean h)).symm

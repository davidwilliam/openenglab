def isIn (x y : String) : E := .op "cmp:In" (.cons (.loc "align") (.cons (.op "list:__" (.cons (.const (.str x)) (.cons (.const (.str y)) .nil))) .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false →
  (∃ b, Clean I (isIn "left" "top") r s b ∧ Clean I (isIn "left" "bottom") r s b) ∧
  (∃ b, Clean I (isIn "right" "bottom") r s b ∧ Clean I (isIn "right" "top") r s b)
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  obtain ⟨⟨b, h₁, h₂⟩, ⟨c, h₃, h₄⟩⟩ := a r s (Classical.not_not.mp h)
  cases b
  · exact (ite_clean h₁).trans ((ite_same h₃ h₄).trans (ite_clean h₂).symm)
  · exact (ite_clean_true h₁).trans (ite_clean_true h₂).symm

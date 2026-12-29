/-- The call before and after the patch. The called function is not changed by the patch. -/
def callBefore : E := (.op "call(_,_,_,_,_,_)" (.cons (.op "attr:_add_q" (.cons (.loc "self") .nil)) (.cons (.loc "child") (.cons (.loc "used_aliases") (.cons (.loc "branch_negated") (.cons (.loc "current_negated") (.cons (.loc "allow_joins") (.cons (.loc "split_subq") .nil))))))))
def callAfter : E := (.op "call(_,_,_,_,_,_,_)" (.cons (.op "attr:_add_q" (.cons (.loc "self") .nil)) (.cons (.loc "child") (.cons (.loc "used_aliases") (.cons (.loc "branch_negated") (.cons (.loc "current_negated") (.cons (.loc "allow_joins") (.cons (.loc "split_subq") (.cons (.loc "simple_col") .nil)))))))))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → callBefore.eval I r s = callAfter.eval I r s
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have e := a r s (Classical.not_not.mp h)
  exact seq_congr (assign_congr (op_congr (cons_congr e fun _ => rfl)))

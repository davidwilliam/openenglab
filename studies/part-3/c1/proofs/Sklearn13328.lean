/-- The call before and after the patch. The called function is not changed by the patch. -/
def callBefore : E := (.op "call(_,_,copy=,accept_sparse=,y_numeric=)" (.cons (.op "global:check_X_y" .nil) (.cons (.loc "X") (.cons (.loc "y") (.cons (.const (.bool false)) (.cons (.op "list:_" (.cons (.const (.str "csr")) .nil)) (.cons (.const (.bool true)) .nil)))))))
def callAfter : E := (.op "call(_,_,copy=,accept_sparse=,y_numeric=,dtype=)" (.cons (.op "global:check_X_y" .nil) (.cons (.loc "X") (.cons (.loc "y") (.cons (.const (.bool false)) (.cons (.op "list:_" (.cons (.const (.str "csr")) .nil)) (.cons (.const (.bool true)) (.cons (.op "list:__" (.cons (.op "attr:float64" (.cons (.op "global:np" .nil) .nil)) (.cons (.op "attr:float32" (.cons (.op "global:np" .nil) .nil)) .nil))) .nil))))))))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → callBefore.eval I r s = callAfter.eval I r s
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have e := a r s (Classical.not_not.mp h)
  exact seq_congr (assign_congr (op_congr (cons_congr e fun _ => rfl)))

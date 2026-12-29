/-- The call before and after the patch. The called function is not changed by the patch. -/
def callBefore : E := (.op "call(_,args=)" (.cons (.op "global:reverse" .nil) (.cons (.loc "url_name") (.cons (.op "list:_" (.cons (.op "call(_)" (.cons (.op "global:quote" .nil) (.cons (.op "attr:pk" (.cons (.loc "remote_obj") .nil)) .nil))) .nil)) .nil))))
def callAfter : E := (.op "call(_,args=,current_app=)" (.cons (.op "global:reverse" .nil) (.cons (.loc "url_name") (.cons (.op "list:_" (.cons (.op "call(_)" (.cons (.op "global:quote" .nil) (.cons (.op "attr:pk" (.cons (.loc "remote_obj") .nil)) .nil))) .nil)) (.cons (.op "attr:name" (.cons (.op "attr:admin_site" (.cons (.op "attr:model_admin" (.cons (.loc "self") .nil)) .nil)) .nil)) .nil)))))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → callBefore.eval I r s = callAfter.eval I r s
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have e := a r s (Classical.not_not.mp h)
  exact assign_congr e

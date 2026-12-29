def fn : E := .op "attr:reduce" (.cons (.op "global:functools" .nil) .nil)
def mul : E := .op "closure:lambda x, y: x * y|" .nil
def plain : E := .op "call(_,_)" (.cons fn (.cons mul (.cons (.loc "shape") .nil)))
def withOne : E := .op "call(_,_,_)" (.cons fn (.cons mul (.cons (.loc "shape") (.cons (.const (.int 1)) .nil))))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → plain.eval I r s = withOne.eval I r s
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have h := Classical.not_not.mp h
  have e : E.eval I (.ite (.loc "shape") plain (.const (.int 0))) r s = withOne.eval I r s := by
    simp only [E.eval]; rw [show E.test I _ r s = _ from clean_not h]; exact a r s h
  simp only [old0, new0, S.sem, E.eval]
  simp only [plain, withOne, fn, mul, E.eval] at e
  rw [e]

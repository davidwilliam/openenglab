import PyDiff
open PyDiff
namespace Sklearn13328

/-! scikit-learn__scikit-learn-13328, `sklearn/linear_model/huber.py:HuberRegressor.fit`

Condition: `getattr(X, 'dtype', None) not in (np.float64, np.float32)` -/

/- site 0
old:
X, y = check_X_y(X, y, copy=False, accept_sparse=['csr'], y_numeric=True)
new:
X, y = check_X_y(X, y, copy=False, accept_sparse=['csr'], y_numeric=True, dtype=[np.float64, np.float32])
-/
def old0 : S :=
 (.seq (.assign "%1" (.op "unpack:2" (.cons (.op "call(_,_,copy=,accept_sparse=,y_numeric=)" (.cons (.op "global:check_X_y" .nil) (.cons (.loc "X") (.cons (.loc "y") (.cons (.const (.bool false)) (.cons (.op "list:_" (.cons (.const (.str "csr")) .nil)) (.cons (.const (.bool true)) .nil))))))) .nil)))
 (.seq (.assign "X" (.op "proj:0" (.cons (.loc "%1") .nil)))
 (.assign "y" (.op "proj:1" (.cons (.loc "%1") .nil)))))
def new0 : S :=
 (.seq (.assign "%1" (.op "unpack:2" (.cons (.op "call(_,_,copy=,accept_sparse=,y_numeric=,dtype=)" (.cons (.op "global:check_X_y" .nil) (.cons (.loc "X") (.cons (.loc "y") (.cons (.const (.bool false)) (.cons (.op "list:_" (.cons (.const (.str "csr")) .nil)) (.cons (.const (.bool true)) (.cons (.op "list:__" (.cons (.op "attr:float64" (.cons (.op "global:np" .nil) .nil)) (.cons (.op "attr:float32" (.cons (.op "global:np" .nil) .nil)) .nil))) .nil)))))))) .nil)))
 (.seq (.assign "X" (.op "proj:0" (.cons (.loc "%1") .nil)))
 (.assign "y" (.op "proj:1" (.cons (.loc "%1") .nil)))))

def prog : S :=
 (.seq (.site 0 old0 new0)
 (.seq (.ite (.op "cmp:IsNot" (.cons (.loc "sample_weight") (.cons (.const .none) .nil)))
 (.seq (.assign "sample_weight" (.op "call(_)" (.cons (.op "attr:array" (.cons (.op "global:np" .nil) .nil)) (.cons (.loc "sample_weight") .nil))))
 (.expr (.op "call(_,_)" (.cons (.op "global:check_consistent_length" .nil) (.cons (.loc "y") (.cons (.loc "sample_weight") .nil))))))
 (.assign "sample_weight" (.op "call(_)" (.cons (.op "attr:ones_like" (.cons (.op "global:np" .nil) .nil)) (.cons (.loc "y") .nil)))))
 (.seq (.ite (.op "cmp:Lt" (.cons (.op "attr:epsilon" (.cons (.loc "self") .nil)) (.cons (.const (.other "1.0")) .nil)))
 (.raise (.op "raise" (.cons (.op "call(_)" (.cons (.op "global:ValueError" .nil) (.cons (.op "bin:Mod" (.cons (.const (.str "epsilon should be greater than or equal to 1.0, got %f")) (.cons (.op "attr:epsilon" (.cons (.loc "self") .nil)) .nil))) .nil))) .nil)))
 .skip)
 (.seq (.ite (.and (.op "attr:warm_start" (.cons (.loc "self") .nil)) (.op "call(_,_)" (.cons (.op "global:hasattr" .nil) (.cons (.loc "self") (.cons (.const (.str "coef_")) .nil)))))
 (.assign "parameters" (.op "call(_)" (.cons (.op "attr:concatenate" (.cons (.op "global:np" .nil) .nil)) (.cons (.op "tuple:__" (.cons (.op "attr:coef_" (.cons (.loc "self") .nil)) (.cons (.op "list:__" (.cons (.op "attr:intercept_" (.cons (.loc "self") .nil)) (.cons (.op "attr:scale_" (.cons (.loc "self") .nil)) .nil))) .nil))) .nil))))
 (.seq (.ite (.op "attr:fit_intercept" (.cons (.loc "self") .nil))
 (.assign "parameters" (.op "call(_)" (.cons (.op "attr:zeros" (.cons (.op "global:np" .nil) .nil)) (.cons (.op "bin:Add" (.cons (.op "item" (.cons (.op "attr:shape" (.cons (.loc "X") .nil)) (.cons (.const (.int (1))) .nil))) (.cons (.const (.int (2))) .nil))) .nil))))
 (.assign "parameters" (.op "call(_)" (.cons (.op "attr:zeros" (.cons (.op "global:np" .nil) .nil)) (.cons (.op "bin:Add" (.cons (.op "item" (.cons (.op "attr:shape" (.cons (.loc "X") .nil)) (.cons (.const (.int (1))) .nil))) (.cons (.const (.int (1))) .nil))) .nil)))))
 (.expr (.op "setitem" (.cons (.const (.int (1))) (.cons (.loc "parameters") (.cons (.op "un:USub" (.cons (.const (.int (1))) .nil)) .nil)))))))
 (.seq (.assign "bounds" (.op "call(_,_)" (.cons (.op "attr:tile" (.cons (.op "global:np" .nil) .nil)) (.cons (.op "list:__" (.cons (.op "un:USub" (.cons (.op "attr:inf" (.cons (.op "global:np" .nil) .nil)) .nil)) (.cons (.op "attr:inf" (.cons (.op "global:np" .nil) .nil)) .nil))) (.cons (.op "tuple:__" (.cons (.op "item" (.cons (.op "attr:shape" (.cons (.loc "parameters") .nil)) (.cons (.const (.int (0))) .nil))) (.cons (.const (.int (1))) .nil))) .nil)))))
 (.seq (.expr (.op "setitem" (.cons (.op "bin:Mult" (.cons (.op "attr:eps" (.cons (.op "call(_)" (.cons (.op "attr:finfo" (.cons (.op "global:np" .nil) .nil)) (.cons (.op "attr:float64" (.cons (.op "global:np" .nil) .nil)) .nil))) .nil)) (.cons (.const (.int (10))) .nil))) (.cons (.op "item" (.cons (.loc "bounds") (.cons (.op "un:USub" (.cons (.const (.int (1))) .nil)) .nil))) (.cons (.const (.int (0))) .nil)))))
 (.seq (.assign "%2" (.op "unpack:3" (.cons (.op "call(_,_,args=,maxiter=,pgtol=,bounds=,iprint=)" (.cons (.op "attr:fmin_l_bfgs_b" (.cons (.op "global:optimize" .nil) .nil)) (.cons (.op "global:_huber_loss_and_gradient" .nil) (.cons (.loc "parameters") (.cons (.op "tuple:_____" (.cons (.loc "X") (.cons (.loc "y") (.cons (.op "attr:epsilon" (.cons (.loc "self") .nil)) (.cons (.op "attr:alpha" (.cons (.loc "self") .nil)) (.cons (.loc "sample_weight") .nil)))))) (.cons (.op "attr:max_iter" (.cons (.loc "self") .nil)) (.cons (.op "attr:tol" (.cons (.loc "self") .nil)) (.cons (.loc "bounds") (.cons (.const (.int (0))) .nil))))))))) .nil)))
 (.seq (.assign "parameters" (.op "proj:0" (.cons (.loc "%2") .nil)))
 (.seq (.assign "f" (.op "proj:1" (.cons (.loc "%2") .nil)))
 (.seq (.assign "dict_" (.op "proj:2" (.cons (.loc "%2") .nil)))
 (.seq (.ite (.op "cmp:Eq" (.cons (.op "item" (.cons (.loc "dict_") (.cons (.const (.str "warnflag")) .nil))) (.cons (.const (.int (2))) .nil)))
 (.raise (.op "raise" (.cons (.op "call(_)" (.cons (.op "global:ValueError" .nil) (.cons (.op "bin:Mod" (.cons (.const (.str "HuberRegressor convergence failed: l-BFGS-b solver terminated with %s")) (.cons (.op "call(_)" (.cons (.op "attr:decode" (.cons (.op "item" (.cons (.loc "dict_") (.cons (.const (.str "task")) .nil))) .nil)) (.cons (.const (.str "ascii")) .nil))) .nil))) .nil))) .nil)))
 .skip)
 (.seq (.expr (.op "setattr:n_iter_" (.cons (.op "call(_,_)" (.cons (.op "global:min" .nil) (.cons (.op "item" (.cons (.loc "dict_") (.cons (.const (.str "nit")) .nil))) (.cons (.op "attr:max_iter" (.cons (.loc "self") .nil)) .nil)))) (.cons (.loc "self") .nil))))
 (.seq (.expr (.op "setattr:scale_" (.cons (.op "item" (.cons (.loc "parameters") (.cons (.op "un:USub" (.cons (.const (.int (1))) .nil)) .nil))) (.cons (.loc "self") .nil))))
 (.seq (.ite (.op "attr:fit_intercept" (.cons (.loc "self") .nil))
 (.expr (.op "setattr:intercept_" (.cons (.op "item" (.cons (.loc "parameters") (.cons (.op "un:USub" (.cons (.const (.int (2))) .nil)) .nil))) (.cons (.loc "self") .nil))))
 (.expr (.op "setattr:intercept_" (.cons (.const (.other "0.0")) (.cons (.loc "self") .nil)))))
 (.seq (.expr (.op "setattr:coef_" (.cons (.op "item" (.cons (.loc "parameters") (.cons (.op "slice" (.cons (.const .none) (.cons (.op "item" (.cons (.op "attr:shape" (.cons (.loc "X") .nil)) (.cons (.const (.int (1))) .nil))) (.cons (.const .none) .nil)))) .nil))) (.cons (.loc "self") .nil))))
 (.seq (.assign "residual" (.op "call(_)" (.cons (.op "attr:abs" (.cons (.op "global:np" .nil) .nil)) (.cons (.op "bin:Sub" (.cons (.op "bin:Sub" (.cons (.loc "y") (.cons (.op "call(_,_)" (.cons (.op "global:safe_sparse_dot" .nil) (.cons (.loc "X") (.cons (.op "attr:coef_" (.cons (.loc "self") .nil)) .nil)))) .nil))) (.cons (.op "attr:intercept_" (.cons (.loc "self") .nil)) .nil))) .nil))))
 (.seq (.expr (.op "setattr:outliers_" (.cons (.op "cmp:Gt" (.cons (.loc "residual") (.cons (.op "bin:Mult" (.cons (.op "attr:scale_" (.cons (.loc "self") .nil)) (.cons (.op "attr:epsilon" (.cons (.loc "self") .nil)) .nil))) .nil))) (.cons (.loc "self") .nil))))
 (.ret (.loc "self")))))))))))))))))))

def cond : Nat → E
  | 0 => (.op "cmp:NotIn" (.cons (.op "call(_,_,_)" (.cons (.op "global:getattr" .nil) (.cons (.loc "X") (.cons (.const (.str "dtype")) (.cons (.const .none) .nil))))) (.cons (.op "tuple:__" (.cons (.op "attr:float64" (.cons (.op "global:np" .nil) .nil)) (.cons (.op "attr:float32" (.cons (.op "global:np" .nil) .nil)) .nil))) .nil)))
  | _ => .const .none

/-- The call before and after the patch. The called function is not changed by the patch. -/
def callBefore : E := (.op "call(_,_,copy=,accept_sparse=,y_numeric=)" (.cons (.op "global:check_X_y" .nil) (.cons (.loc "X") (.cons (.loc "y") (.cons (.const (.bool false)) (.cons (.op "list:_" (.cons (.const (.str "csr")) .nil)) (.cons (.const (.bool true)) .nil)))))))
def callAfter : E := (.op "call(_,_,copy=,accept_sparse=,y_numeric=,dtype=)" (.cons (.op "global:check_X_y" .nil) (.cons (.loc "X") (.cons (.loc "y") (.cons (.const (.bool false)) (.cons (.op "list:_" (.cons (.const (.str "csr")) .nil)) (.cons (.const (.bool true)) (.cons (.op "list:__" (.cons (.op "attr:float64" (.cons (.op "global:np" .nil) .nil)) (.cons (.op "attr:float32" (.cons (.op "global:np" .nil) .nil)) .nil))) .nil))))))))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → callBefore.eval I r s = callAfter.eval I r s
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have e := a r s (Classical.not_not.mp h)
  exact seq_congr (assign_congr (op_congr (cons_congr e fun _ => rfl)))

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Sklearn13328.cond _root_.Sklearn13328.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Sklearn13328
#print axioms Sklearn13328.claim

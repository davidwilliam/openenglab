import PyDiff
open PyDiff
namespace Xarray4075

/-! pydata__xarray-4075, `xarray/core/weighted.py:Weighted._sum_of_weights`

Condition: `self.weights.dtype == bool` -/

/- site 0
old:
sum_of_weights = self._reduce(mask, self.weights, dim=dim, skipna=False)
new:
if self.weights.dtype == bool:
    sum_of_weights = self._reduce(mask, self.weights.astype(int), dim=dim, skipna=False)
else:
    sum_of_weights = self._reduce(mask, self.weights, dim=dim, skipna=False)
-/
def old0 : S :=
 (.assign "sum_of_weights" (.op "call(_,_,dim=,skipna=)" (.cons (.op "attr:_reduce" (.cons (.loc "self") .nil)) (.cons (.loc "mask") (.cons (.op "attr:weights" (.cons (.loc "self") .nil)) (.cons (.loc "dim") (.cons (.const (.bool false)) .nil)))))))
def new0 : S :=
 (.ite (.op "cmp:Eq" (.cons (.op "attr:dtype" (.cons (.op "attr:weights" (.cons (.loc "self") .nil)) .nil)) (.cons (.op "global:bool" .nil) .nil)))
 (.assign "sum_of_weights" (.op "call(_,_,dim=,skipna=)" (.cons (.op "attr:_reduce" (.cons (.loc "self") .nil)) (.cons (.loc "mask") (.cons (.op "call(_)" (.cons (.op "attr:astype" (.cons (.op "attr:weights" (.cons (.loc "self") .nil)) .nil)) (.cons (.op "global:int" .nil) .nil))) (.cons (.loc "dim") (.cons (.const (.bool false)) .nil)))))))
 (.assign "sum_of_weights" (.op "call(_,_,dim=,skipna=)" (.cons (.op "attr:_reduce" (.cons (.loc "self") .nil)) (.cons (.loc "mask") (.cons (.op "attr:weights" (.cons (.loc "self") .nil)) (.cons (.loc "dim") (.cons (.const (.bool false)) .nil))))))))

def prog : S :=
 (.seq (.assign "mask" (.op "call()" (.cons (.op "attr:notnull" (.cons (.loc "da") .nil)) .nil)))
 (.seq (.site 0 old0 new0)
 (.seq (.assign "valid_weights" (.op "cmp:NotEq" (.cons (.loc "sum_of_weights") (.cons (.const (.other "0.0")) .nil))))
 (.ret (.op "call(_)" (.cons (.op "attr:where" (.cons (.loc "sum_of_weights") .nil)) (.cons (.loc "valid_weights") .nil)))))))

def cond : Nat → E
  | 0 => (.op "cmp:Eq" (.cons (.op "attr:dtype" (.cons (.op "attr:weights" (.cons (.loc "self") .nil)) .nil)) (.cons (.op "global:bool" .nil) .nil)))
  | _ => .const .none

theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨trivial, ⟨rfl, rfl, fun n r s h => ?_⟩, by simp [S.sites]⟩
  exact (ite_clean (Classical.not_not.mp h)).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained (fun _ => True) _root_.Xarray4075.cond _root_.Xarray4075.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Xarray4075
#print axioms Xarray4075.claim

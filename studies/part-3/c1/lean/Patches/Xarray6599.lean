import PyDiff
open PyDiff
namespace Xarray6599

/-! pydata__xarray-6599, `xarray/core/computation.py:_ensure_numeric`

Condition: `x.dtype.kind == 'm'` -/

/- site 0
old:
if x.dtype.kind in 'mM':
    return x.copy(data=datetime_to_numeric(x.data, offset=np.datetime64('1970-01-01'), datetime_unit='ns'))
new:
if x.dtype.kind == 'M':
    return x.copy(data=datetime_to_numeric(x.data, offset=np.datetime64('1970-01-01'), datetime_unit='ns'))
elif x.dtype.kind == 'm':
    return x.astype(float)
-/
def old0 : S :=
 (.ite (.op "cmp:In" (.cons (.op "attr:kind" (.cons (.op "attr:dtype" (.cons (.loc "x") .nil)) .nil)) (.cons (.const (.str "mM")) .nil)))
 (.ret (.op "call(data=)" (.cons (.op "attr:copy" (.cons (.loc "x") .nil)) (.cons (.op "call(_,offset=,datetime_unit=)" (.cons (.op "global:datetime_to_numeric" .nil) (.cons (.op "attr:data" (.cons (.loc "x") .nil)) (.cons (.op "call(_)" (.cons (.op "attr:datetime64" (.cons (.op "global:np" .nil) .nil)) (.cons (.const (.str "1970-01-01")) .nil))) (.cons (.const (.str "ns")) .nil))))) .nil))))
 .skip)
def new0 : S :=
 (.ite (.op "cmp:Eq" (.cons (.op "attr:kind" (.cons (.op "attr:dtype" (.cons (.loc "x") .nil)) .nil)) (.cons (.const (.str "M")) .nil)))
 (.ret (.op "call(data=)" (.cons (.op "attr:copy" (.cons (.loc "x") .nil)) (.cons (.op "call(_,offset=,datetime_unit=)" (.cons (.op "global:datetime_to_numeric" .nil) (.cons (.op "attr:data" (.cons (.loc "x") .nil)) (.cons (.op "call(_)" (.cons (.op "attr:datetime64" (.cons (.op "global:np" .nil) .nil)) (.cons (.const (.str "1970-01-01")) .nil))) (.cons (.const (.str "ns")) .nil))))) .nil))))
 (.ite (.op "cmp:Eq" (.cons (.op "attr:kind" (.cons (.op "attr:dtype" (.cons (.loc "x") .nil)) .nil)) (.cons (.const (.str "m")) .nil)))
 (.ret (.op "call(_)" (.cons (.op "attr:astype" (.cons (.loc "x") .nil)) (.cons (.op "global:float" .nil) .nil))))
 .skip))

def prog : S :=
 (.seq (.site 0 old0 new0)
 (.ret (.loc "x")))

def cond : Nat → E
  | 0 => (.op "cmp:Eq" (.cons (.op "attr:kind" (.cons (.op "attr:dtype" (.cons (.loc "x") .nil)) .nil)) (.cons (.const (.str "m")) .nil)))
  | _ => .const .none

/-- `x.dtype.kind in "mM"` and `x.dtype.kind == "M"`. -/
def inMM : E := .op "cmp:In" (.cons (.op "attr:kind" (.cons (.op "attr:dtype" (.cons (.loc "x") .nil)) .nil)) (.cons (.const (.str "mM")) .nil))
def eqM : E := .op "cmp:Eq" (.cons (.op "attr:kind" (.cons (.op "attr:dtype" (.cons (.loc "x") .nil)) .nil)) (.cons (.const (.str "M")) .nil))
/-- Assumption: when `x.dtype.kind == "m"` is cleanly false, both tests give the same answer and change nothing. -/
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → ∃ b, Clean I inMM r s b ∧ Clean I eqM r s b
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨⟨rfl, rfl, fun n r s h => ?_⟩, by simp [S.sites]⟩
  have h := Classical.not_not.mp h
  obtain ⟨b, h₁, h₂⟩ := a r s h
  refine (ite_congr (d := eqM) (Eq.trans h₁ h₂.symm)).trans ?_
  cases b
  · exact (ite_clean h₂).trans ((ite_clean h₂).trans (ite_clean h)).symm
  · exact (ite_clean_true h₂).trans (ite_clean_true h₂).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Xarray6599.cond _root_.Xarray6599.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Xarray6599
#print axioms Xarray6599.claim

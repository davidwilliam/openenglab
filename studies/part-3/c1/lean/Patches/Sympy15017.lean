import PyDiff
open PyDiff
namespace Sympy15017

/-! sympy__sympy-15017, `sympy/tensor/array/dense_ndim_array.py:ImmutableDenseNDimArray._new`

Condition: `not shape` -/

/- site 0
old:
self._loop_size = functools.reduce(lambda x, y: x * y, shape) if shape else 0
new:
self._loop_size = functools.reduce(lambda x, y: x * y, shape, 1)
-/
def old0 : S :=
 (.expr (.op "setattr:_loop_size" (.cons (.ite (.loc "shape") (.op "call(_,_)" (.cons (.op "attr:reduce" (.cons (.op "global:functools" .nil) .nil)) (.cons (.op "closure:lambda x, y: x * y|" .nil) (.cons (.loc "shape") .nil)))) (.const (.int (0)))) (.cons (.loc "self") .nil))))
def new0 : S :=
 (.expr (.op "setattr:_loop_size" (.cons (.op "call(_,_,_)" (.cons (.op "attr:reduce" (.cons (.op "global:functools" .nil) .nil)) (.cons (.op "closure:lambda x, y: x * y|" .nil) (.cons (.loc "shape") (.cons (.const (.int (1))) .nil))))) (.cons (.loc "self") .nil))))

def prog : S :=
 (.seq (.seq (.assign "flatten" (.op "from:sympy.utilities.iterables:flatten" .nil))
 (.seq (.assign "%1" (.op "unpack:2" (.cons (.op "call(_,_,**)" (.cons (.op "attr:_handle_ndarray_creation_inputs" (.cons (.loc "cls") .nil)) (.cons (.loc "iterable") (.cons (.loc "shape") (.cons (.loc "kwargs") .nil))))) .nil)))
 (.seq (.assign "shape" (.op "proj:0" (.cons (.loc "%1") .nil)))
 (.seq (.assign "flat_list" (.op "proj:1" (.cons (.loc "%1") .nil)))
 (.seq (.assign "shape" (.op "call(*)" (.cons (.op "global:Tuple" .nil) (.cons (.op "call(_,_)" (.cons (.op "global:map" .nil) (.cons (.op "global:_sympify" .nil) (.cons (.loc "shape") .nil)))) .nil))))
 (.seq (.assign "flat_list" (.op "call(_)" (.cons (.loc "flatten") (.cons (.loc "flat_list") .nil))))
 (.seq (.assign "flat_list" (.op "call(*)" (.cons (.op "global:Tuple" .nil) (.cons (.loc "flat_list") .nil))))
 (.seq (.assign "self" (.op "call(_,_,_,**)" (.cons (.op "attr:__new__" (.cons (.op "global:Basic" .nil) .nil)) (.cons (.loc "cls") (.cons (.loc "flat_list") (.cons (.loc "shape") (.cons (.loc "kwargs") .nil)))))))
 (.seq (.expr (.op "setattr:_shape" (.cons (.loc "shape") (.cons (.loc "self") .nil))))
 (.seq (.expr (.op "setattr:_array" (.cons (.op "call(_)" (.cons (.op "global:list" .nil) (.cons (.loc "flat_list") .nil))) (.cons (.loc "self") .nil))))
 (.expr (.op "setattr:_rank" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.loc "shape") .nil))) (.cons (.loc "self") .nil))))))))))))))
 (.seq (.site 0 old0 new0)
 (.ret (.loc "self"))))

def cond : Nat → E
  | 0 => (.not (.loc "shape"))
  | _ => .const .none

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

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Sympy15017.cond _root_.Sympy15017.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Sympy15017
#print axioms Sympy15017.claim

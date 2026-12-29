import PyDiff
open PyDiff
namespace Astropy13236

/-! astropy__astropy-13236, `astropy/table/table.py:Table._convert_data_to_col`

Condition: `not isinstance(data, Column) and not data_is_mixin and isinstance(data, np.ndarray) and len(data.dtype) > 1` -/

/- site 0
old:
if not isinstance(data, Column) and (not data_is_mixin) and isinstance(data, np.ndarray) and (len(data.dtype) > 1):
    data = data.view(NdarrayMixin)
    data_is_mixin = True
new:

-/
def old0 : S :=
 (.ite (.and (.not (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "data") (.cons (.op "global:Column" .nil) .nil))))) (.and (.not (.loc "data_is_mixin")) (.and (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "data") (.cons (.op "attr:ndarray" (.cons (.op "global:np" .nil) .nil)) .nil)))) (.op "cmp:Gt" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.op "attr:dtype" (.cons (.loc "data") .nil)) .nil))) (.cons (.const (.int (1))) .nil))))))
 (.seq (.assign "data" (.op "call(_)" (.cons (.op "attr:view" (.cons (.loc "data") .nil)) (.cons (.op "global:NdarrayMixin" .nil) .nil))))
 (.assign "data_is_mixin" (.const (.bool true))))
 .skip)
def new0 : S :=
 .skip

def prog : S :=
 (.seq (.seq (.assign "data_is_mixin" (.op "call(_)" (.cons (.op "attr:_is_mixin_for_table" (.cons (.loc "self") .nil)) (.cons (.loc "data") .nil))))
 (.seq (.assign "masked_col_cls" (.ite (.op "call(_,_)" (.cons (.op "global:issubclass" .nil) (.cons (.op "attr:ColumnClass" (.cons (.loc "self") .nil)) (.cons (.op "attr:MaskedColumn" (.cons (.loc "self") .nil)) .nil)))) (.op "attr:ColumnClass" (.cons (.loc "self") .nil)) (.op "attr:MaskedColumn" (.cons (.loc "self") .nil))))
 (.seq (.tryExcept (.assign "data0_is_mixin" (.op "call(_)" (.cons (.op "attr:_is_mixin_for_table" (.cons (.loc "self") .nil)) (.cons (.op "item" (.cons (.loc "data") (.cons (.const (.int (0))) .nil))) .nil)))) "%1"
 (.ite (.op "excmatch" (.cons (.loc "%1") (.cons (.op "global:Exception" .nil) .nil)))
 (.assign "data0_is_mixin" (.const (.bool false)))
 (.raise (.loc "%1")))
 .skip)
 (.seq (.assign "handler" (.op "call(_)" (.cons (.op "global:get_mixin_handler" .nil) (.cons (.loc "data") .nil))))
 (.ite (.op "cmp:IsNot" (.cons (.loc "handler") (.cons (.const .none) .nil)))
 (.seq (.assign "original_data" (.loc "data"))
 (.seq (.assign "data" (.op "call(_)" (.cons (.loc "handler") (.cons (.loc "data") .nil))))
 (.seq (.assign "data_is_mixin" (.op "call(_)" (.cons (.op "attr:_is_mixin_for_table" (.cons (.loc "self") .nil)) (.cons (.loc "data") .nil))))
 (.ite (.not (.loc "data_is_mixin"))
 (.seq (.assign "fully_qualified_name" (.op "bin:Add" (.cons (.op "bin:Add" (.cons (.op "attr:__module__" (.cons (.op "attr:__class__" (.cons (.loc "original_data") .nil)) .nil)) (.cons (.const (.str ".")) .nil))) (.cons (.op "attr:__name__" (.cons (.op "attr:__class__" (.cons (.loc "original_data") .nil)) .nil)) .nil))))
 (.raise (.op "raise" (.cons (.op "call(_)" (.cons (.op "global:TypeError" .nil) (.cons (.op "fstring:Mixin handler for object of type {} did not return a valid mixin column" (.cons (.loc "fully_qualified_name") .nil)) .nil))) .nil))))
 .skip))))
 .skip)))))
 (.seq (.site 0 old0 new0)
 (.seq (.ite (.not (.loc "name"))
 (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "data") (.cons (.op "global:Column" .nil) .nil))))
 (.assign "name" (.or (.op "attr:name" (.cons (.loc "data") .nil)) (.loc "default_name")))
 (.ite (.op "cmp:In" (.cons (.const (.str "info")) (.cons (.op "call(_,_,_)" (.cons (.op "global:getattr" .nil) (.cons (.loc "data") (.cons (.const (.str "__dict__")) (.cons (.op "tuple:" .nil) .nil))))) .nil)))
 (.assign "name" (.or (.op "attr:name" (.cons (.op "attr:info" (.cons (.loc "data") .nil)) .nil)) (.loc "default_name")))
 (.assign "name" (.loc "default_name"))))
 .skip)
 (.seq (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "data") (.cons (.op "global:Column" .nil) .nil))))
 (.assign "col_cls" (.op "call(_)" (.cons (.op "attr:_get_col_cls_for_table" (.cons (.loc "self") .nil)) (.cons (.loc "data") .nil))))
 (.ite (.loc "data_is_mixin")
 (.seq (.assign "col" (.ite (.loc "copy") (.op "call(_,copy_indices=)" (.cons (.op "global:col_copy" .nil) (.cons (.loc "data") (.cons (.op "attr:_init_indices" (.cons (.loc "self") .nil)) .nil)))) (.loc "data")))
 (.seq (.expr (.op "setattr:name" (.cons (.loc "name") (.cons (.op "attr:info" (.cons (.loc "col") .nil)) .nil))))
 (.ret (.loc "col"))))
 (.ite (.loc "data0_is_mixin")
 (.tryExcept (.seq (.assign "col" (.op "call(_)" (.cons (.op "attr:__class__" (.cons (.op "item" (.cons (.loc "data") (.cons (.const (.int (0))) .nil))) .nil)) (.cons (.loc "data") .nil))))
 (.seq (.expr (.op "setattr:name" (.cons (.loc "name") (.cons (.op "attr:info" (.cons (.loc "col") .nil)) .nil))))
 (.ret (.loc "col")))) "%2"
 (.ite (.op "excmatch" (.cons (.loc "%2") (.cons (.op "global:Exception" .nil) .nil)))
 (.seq (.assign "data" (.op "call(_,dtype=)" (.cons (.op "attr:array" (.cons (.op "global:np" .nil) .nil)) (.cons (.loc "data") (.cons (.op "global:object" .nil) .nil)))))
 (.assign "col_cls" (.op "attr:ColumnClass" (.cons (.loc "self") .nil))))
 (.raise (.loc "%2")))
 .skip)
 (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "data") (.cons (.op "tuple:__" (.cons (.op "attr:MaskedArray" (.cons (.op "attr:ma" (.cons (.op "global:np" .nil) .nil)) .nil)) (.cons (.op "global:Masked" .nil) .nil))) .nil))))
 (.assign "col_cls" (.loc "masked_col_cls"))
 (.ite (.op "cmp:Is" (.cons (.loc "data") (.cons (.const .none) .nil)))
 (.seq (.assign "data" (.op "call(_)" (.cons (.op "attr:array" (.cons (.op "global:np" .nil) .nil)) (.cons (.const .none) .nil))))
 (.assign "col_cls" (.op "attr:ColumnClass" (.cons (.loc "self") .nil))))
 (.ite (.not (.op "call(_,_)" (.cons (.op "global:hasattr" .nil) (.cons (.loc "data") (.cons (.const (.str "dtype")) .nil)))))
 (.seq (.assign "data" (.op "call(_,_)" (.cons (.op "global:_convert_sequence_data_to_array" .nil) (.cons (.loc "data") (.cons (.loc "dtype") .nil)))))
 (.seq (.assign "copy" (.const (.bool false)))
 (.assign "col_cls" (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "data") (.cons (.op "attr:MaskedArray" (.cons (.op "attr:ma" (.cons (.op "global:np" .nil) .nil)) .nil)) .nil)))) (.loc "masked_col_cls") (.op "attr:ColumnClass" (.cons (.loc "self") .nil))))))
 (.assign "col_cls" (.op "attr:ColumnClass" (.cons (.loc "self") .nil)))))))))
 (.seq (.tryExcept (.assign "col" (.op "call(name=,data=,dtype=,copy=,copy_indices=)" (.cons (.loc "col_cls") (.cons (.loc "name") (.cons (.loc "data") (.cons (.loc "dtype") (.cons (.loc "copy") (.cons (.op "attr:_init_indices" (.cons (.loc "self") .nil)) .nil)))))))) "%3"
 (.ite (.op "excmatch" (.cons (.loc "%3") (.cons (.op "global:Exception" .nil) .nil)))
 (.raise (.op "raise" (.cons (.op "call(_)" (.cons (.op "global:ValueError" .nil) (.cons (.const (.str "unable to convert data to Column for Table")) .nil))) .nil)))
 (.raise (.loc "%3")))
 .skip)
 (.seq (.assign "col" (.op "call(_)" (.cons (.op "attr:_convert_col_for_table" (.cons (.loc "self") .nil)) (.cons (.loc "col") .nil))))
 (.ret (.loc "col"))))))))

def cond : Nat → E
  | 0 => (.and (.not (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "data") (.cons (.op "global:Column" .nil) .nil))))) (.and (.not (.loc "data_is_mixin")) (.and (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "data") (.cons (.op "attr:ndarray" (.cons (.op "global:np" .nil) .nil)) .nil)))) (.op "cmp:Gt" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.op "attr:dtype" (.cons (.loc "data") .nil)) .nil))) (.cons (.const (.int (1))) .nil))))))
  | _ => .const .none

theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  exact ite_clean (Classical.not_not.mp h)

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained (fun _ => True) _root_.Astropy13236.cond _root_.Astropy13236.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Astropy13236
#print axioms Astropy13236.claim

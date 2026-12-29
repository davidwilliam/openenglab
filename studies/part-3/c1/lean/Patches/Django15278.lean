import PyDiff
open PyDiff
namespace Django15278

/-! django__django-15278, `django/db/backends/sqlite3/schema.py:DatabaseSchemaEditor.add_field`

Condition: `field.primary_key or field.unique` -/

/- site 0
old:
if not field.null or self.effective_default(field) is not None:
    self._remake_table(model, create_field=field)
else:
    super().add_field(model, field)
new:
if field.primary_key or field.unique or (not field.null) or (self.effective_default(field) is not None):
    self._remake_table(model, create_field=field)
else:
    super().add_field(model, field)
-/
def old0 : S :=
 (.ite (.or (.not (.op "attr:null" (.cons (.loc "field") .nil))) (.op "cmp:IsNot" (.cons (.op "call(_)" (.cons (.op "attr:effective_default" (.cons (.loc "self") .nil)) (.cons (.loc "field") .nil))) (.cons (.const .none) .nil))))
 (.expr (.op "call(_,create_field=)" (.cons (.op "attr:_remake_table" (.cons (.loc "self") .nil)) (.cons (.loc "model") (.cons (.loc "field") .nil)))))
 (.expr (.op "call(_,_)" (.cons (.op "attr:add_field" (.cons (.op "super" (.cons (.loc "self") .nil)) .nil)) (.cons (.loc "model") (.cons (.loc "field") .nil))))))
def new0 : S :=
 (.ite (.or (.op "attr:primary_key" (.cons (.loc "field") .nil)) (.or (.op "attr:unique" (.cons (.loc "field") .nil)) (.or (.not (.op "attr:null" (.cons (.loc "field") .nil))) (.op "cmp:IsNot" (.cons (.op "call(_)" (.cons (.op "attr:effective_default" (.cons (.loc "self") .nil)) (.cons (.loc "field") .nil))) (.cons (.const .none) .nil))))))
 (.expr (.op "call(_,create_field=)" (.cons (.op "attr:_remake_table" (.cons (.loc "self") .nil)) (.cons (.loc "model") (.cons (.loc "field") .nil)))))
 (.expr (.op "call(_,_)" (.cons (.op "attr:add_field" (.cons (.op "super" (.cons (.loc "self") .nil)) .nil)) (.cons (.loc "model") (.cons (.loc "field") .nil))))))

def prog : S :=
 (.site 0 old0 new0)

def cond : Nat → E
  | 0 => (.or (.op "attr:primary_key" (.cons (.loc "field") .nil)) (.op "attr:unique" (.cons (.loc "field") .nil)))
  | _ => .const .none

theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have h := Classical.not_not.mp h
  exact (ite_congr ((test_or_assoc _ _ _ r s).trans (test_or h))).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained (fun _ => True) _root_.Django15278.cond _root_.Django15278.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Django15278
#print axioms Django15278.claim

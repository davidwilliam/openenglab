import PyDiff
open PyDiff
namespace Django12754

/-! django__django-12754, `django/db/migrations/autodetector.py:MigrationAutodetector.generate_created_models`

Condition: `self.from_state.models.get((base_app_label, base_name)) and self.to_state.models.get((base_app_label, base_name))` -/

/- site 0
old:

new:
old_base_model_state = self.from_state.models.get((base_app_label, base_name))
new_base_model_state = self.to_state.models.get((base_app_label, base_name))
if old_base_model_state and new_base_model_state:
    removed_base_fields = set(old_base_model_state.fields).difference(new_base_model_state.fields).intersection(model_state.fields)
    for removed_base_field in removed_base_fields:
        dependencies.append((base_app_label, base_name, removed_base_field, False))
-/
def old0 : S :=
 .skip
def new0 : S :=
 (.seq (.assign "old_base_model_state" (.op "call(_)" (.cons (.op "attr:get" (.cons (.op "attr:models" (.cons (.op "attr:from_state" (.cons (.loc "self") .nil)) .nil)) .nil)) (.cons (.op "tuple:__" (.cons (.loc "base_app_label") (.cons (.loc "base_name") .nil))) .nil))))
 (.seq (.assign "new_base_model_state" (.op "call(_)" (.cons (.op "attr:get" (.cons (.op "attr:models" (.cons (.op "attr:to_state" (.cons (.loc "self") .nil)) .nil)) .nil)) (.cons (.op "tuple:__" (.cons (.loc "base_app_label") (.cons (.loc "base_name") .nil))) .nil))))
 (.ite (.and (.loc "old_base_model_state") (.loc "new_base_model_state"))
 (.seq (.assign "removed_base_fields" (.op "call(_)" (.cons (.op "attr:intersection" (.cons (.op "call(_)" (.cons (.op "attr:difference" (.cons (.op "call(_)" (.cons (.op "global:set" .nil) (.cons (.op "attr:fields" (.cons (.loc "old_base_model_state") .nil)) .nil))) .nil)) (.cons (.op "attr:fields" (.cons (.loc "new_base_model_state") .nil)) .nil))) .nil)) (.cons (.op "attr:fields" (.cons (.loc "model_state") .nil)) .nil))))
 (.forIn "removed_base_field" (.loc "removed_base_fields")
 (.expr (.op "call(_)" (.cons (.op "attr:append" (.cons (.loc "dependencies") .nil)) (.cons (.op "tuple:____" (.cons (.loc "base_app_label") (.cons (.loc "base_name") (.cons (.loc "removed_base_field") (.cons (.const (.bool false)) .nil))))) .nil))))
 .skip))
 .skip)))

def prog : S :=
 (.seq (.seq (.assign "old_keys" (.op "bin:BitOr" (.cons (.op "attr:old_model_keys" (.cons (.loc "self") .nil)) (.cons (.op "attr:old_unmanaged_keys" (.cons (.loc "self") .nil)) .nil))))
 (.seq (.assign "added_models" (.op "bin:Sub" (.cons (.op "attr:new_model_keys" (.cons (.loc "self") .nil)) (.cons (.loc "old_keys") .nil))))
 (.seq (.assign "added_unmanaged_models" (.op "bin:Sub" (.cons (.op "attr:new_unmanaged_keys" (.cons (.loc "self") .nil)) (.cons (.loc "old_keys") .nil))))
 (.assign "all_added_models" (.op "call(_,_)" (.cons (.op "global:chain" .nil) (.cons (.op "call(_,key=,reverse=)" (.cons (.op "global:sorted" .nil) (.cons (.loc "added_models") (.cons (.op "attr:swappable_first_key" (.cons (.loc "self") .nil)) (.cons (.const (.bool true)) .nil))))) (.cons (.op "call(_,key=,reverse=)" (.cons (.op "global:sorted" .nil) (.cons (.loc "added_unmanaged_models") (.cons (.op "attr:swappable_first_key" (.cons (.loc "self") .nil)) (.cons (.const (.bool true)) .nil))))) .nil))))))))
 (.forIn "%1" (.loc "all_added_models")
 (.seq (.seq (.assign "%2" (.op "unpack:2" (.cons (.loc "%1") .nil)))
 (.seq (.assign "app_label" (.op "proj:0" (.cons (.loc "%2") .nil)))
 (.assign "model_name" (.op "proj:1" (.cons (.loc "%2") .nil)))))
 (.seq (.seq (.assign "model_state" (.op "item" (.cons (.op "attr:models" (.cons (.op "attr:to_state" (.cons (.loc "self") .nil)) .nil)) (.cons (.op "tuple:__" (.cons (.loc "app_label") (.cons (.loc "model_name") .nil))) .nil))))
 (.seq (.assign "model_opts" (.op "attr:_meta" (.cons (.op "call(_,_)" (.cons (.op "attr:get_model" (.cons (.op "attr:new_apps" (.cons (.loc "self") .nil)) .nil)) (.cons (.loc "app_label") (.cons (.loc "model_name") .nil)))) .nil)))
 (.seq (.assign "related_fields" (.op "dict:" .nil))
 (.seq (.assign "primary_key_rel" (.const .none))
 (.seq (.forIn "field" (.op "attr:local_fields" (.cons (.loc "model_opts") .nil))
 (.ite (.op "attr:remote_field" (.cons (.loc "field") .nil))
 (.seq (.ite (.op "attr:model" (.cons (.op "attr:remote_field" (.cons (.loc "field") .nil)) .nil))
 (.ite (.op "attr:primary_key" (.cons (.loc "field") .nil))
 (.assign "primary_key_rel" (.op "attr:model" (.cons (.op "attr:remote_field" (.cons (.loc "field") .nil)) .nil)))
 (.ite (.not (.op "attr:parent_link" (.cons (.op "attr:remote_field" (.cons (.loc "field") .nil)) .nil)))
 (.expr (.op "setitem" (.cons (.loc "field") (.cons (.loc "related_fields") (.cons (.op "attr:name" (.cons (.loc "field") .nil)) .nil)))))
 .skip))
 .skip)
 (.ite (.and (.op "call(_,_,_)" (.cons (.op "global:getattr" .nil) (.cons (.op "attr:remote_field" (.cons (.loc "field") .nil)) (.cons (.const (.str "through")) (.cons (.const .none) .nil))))) (.not (.op "attr:auto_created" (.cons (.op "attr:_meta" (.cons (.op "attr:through" (.cons (.op "attr:remote_field" (.cons (.loc "field") .nil)) .nil)) .nil)) .nil))))
 (.expr (.op "setitem" (.cons (.loc "field") (.cons (.loc "related_fields") (.cons (.op "attr:name" (.cons (.loc "field") .nil)) .nil)))))
 .skip))
 .skip)
 .skip)
 (.seq (.forIn "field" (.op "attr:local_many_to_many" (.cons (.loc "model_opts") .nil))
 (.seq (.ite (.op "attr:model" (.cons (.op "attr:remote_field" (.cons (.loc "field") .nil)) .nil))
 (.expr (.op "setitem" (.cons (.loc "field") (.cons (.loc "related_fields") (.cons (.op "attr:name" (.cons (.loc "field") .nil)) .nil)))))
 .skip)
 (.ite (.and (.op "call(_,_,_)" (.cons (.op "global:getattr" .nil) (.cons (.op "attr:remote_field" (.cons (.loc "field") .nil)) (.cons (.const (.str "through")) (.cons (.const .none) .nil))))) (.not (.op "attr:auto_created" (.cons (.op "attr:_meta" (.cons (.op "attr:through" (.cons (.op "attr:remote_field" (.cons (.loc "field") .nil)) .nil)) .nil)) .nil))))
 (.expr (.op "setitem" (.cons (.loc "field") (.cons (.loc "related_fields") (.cons (.op "attr:name" (.cons (.loc "field") .nil)) .nil)))))
 .skip))
 .skip)
 (.seq (.assign "indexes" (.op "call(_)" (.cons (.op "attr:pop" (.cons (.op "attr:options" (.cons (.loc "model_state") .nil)) .nil)) (.cons (.const (.str "indexes")) .nil))))
 (.seq (.assign "constraints" (.op "call(_)" (.cons (.op "attr:pop" (.cons (.op "attr:options" (.cons (.loc "model_state") .nil)) .nil)) (.cons (.const (.str "constraints")) .nil))))
 (.seq (.assign "unique_together" (.op "call(_,_)" (.cons (.op "attr:pop" (.cons (.op "attr:options" (.cons (.loc "model_state") .nil)) .nil)) (.cons (.const (.str "unique_together")) (.cons (.const .none) .nil)))))
 (.seq (.assign "index_together" (.op "call(_,_)" (.cons (.op "attr:pop" (.cons (.op "attr:options" (.cons (.loc "model_state") .nil)) .nil)) (.cons (.const (.str "index_together")) (.cons (.const .none) .nil)))))
 (.seq (.assign "order_with_respect_to" (.op "call(_,_)" (.cons (.op "attr:pop" (.cons (.op "attr:options" (.cons (.loc "model_state") .nil)) .nil)) (.cons (.const (.str "order_with_respect_to")) (.cons (.const .none) .nil)))))
 (.assign "dependencies" (.op "list:_" (.cons (.op "tuple:____" (.cons (.loc "app_label") (.cons (.loc "model_name") (.cons (.const .none) (.cons (.const (.bool false)) .nil))))) .nil))))))))))))))
 (.seq (.forIn "base" (.op "attr:bases" (.cons (.loc "model_state") .nil))
 (.ite (.and (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "base") (.cons (.op "global:str" .nil) .nil)))) (.op "cmp:In" (.cons (.const (.str ".")) (.cons (.loc "base") .nil))))
 (.seq (.seq (.assign "%3" (.op "unpack:2" (.cons (.op "call(_,_)" (.cons (.op "attr:split" (.cons (.loc "base") .nil)) (.cons (.const (.str ".")) (.cons (.const (.int (1))) .nil)))) .nil)))
 (.seq (.assign "base_app_label" (.op "proj:0" (.cons (.loc "%3") .nil)))
 (.seq (.assign "base_name" (.op "proj:1" (.cons (.loc "%3") .nil)))
 (.expr (.op "call(_)" (.cons (.op "attr:append" (.cons (.loc "dependencies") .nil)) (.cons (.op "tuple:____" (.cons (.loc "base_app_label") (.cons (.loc "base_name") (.cons (.const .none) (.cons (.const (.bool true)) .nil))))) .nil)))))))
 (.site 0 old0 new0))
 .skip)
 .skip)
 (.seq (.ite (.loc "primary_key_rel")
 (.expr (.op "call(_)" (.cons (.op "attr:append" (.cons (.loc "dependencies") .nil)) (.cons (.op "tuple:____" (.cons (.op "attr:app_label" (.cons (.op "attr:_meta" (.cons (.loc "primary_key_rel") .nil)) .nil)) (.cons (.op "attr:object_name" (.cons (.op "attr:_meta" (.cons (.loc "primary_key_rel") .nil)) .nil)) (.cons (.const .none) (.cons (.const (.bool true)) .nil))))) .nil))))
 .skip)
 (.seq (.expr (.op "call(_,_,dependencies=,beginning=)" (.cons (.op "attr:add_operation" (.cons (.loc "self") .nil)) (.cons (.loc "app_label") (.cons (.op "call(name=,fields=,options=,bases=,managers=)" (.cons (.op "attr:CreateModel" (.cons (.op "global:operations" .nil) .nil)) (.cons (.op "attr:name" (.cons (.loc "model_state") .nil)) (.cons (.op "comp:[d for d in model_state.fields.items() if d[0] not in related_fields]|model_state,related_fields" (.cons (.loc "model_state") (.cons (.loc "related_fields") .nil))) (.cons (.op "attr:options" (.cons (.loc "model_state") .nil)) (.cons (.op "attr:bases" (.cons (.loc "model_state") .nil)) (.cons (.op "attr:managers" (.cons (.loc "model_state") .nil)) .nil))))))) (.cons (.loc "dependencies") (.cons (.const (.bool true)) .nil)))))))
 (.seq (.ite (.not (.op "attr:managed" (.cons (.loc "model_opts") .nil)))
 .cont
 .skip)
 (.seq (.forIn "%4" (.op "call(_)" (.cons (.op "global:sorted" .nil) (.cons (.op "call()" (.cons (.op "attr:items" (.cons (.loc "related_fields") .nil)) .nil)) .nil)))
 (.seq (.assign "%5" (.op "unpack:2" (.cons (.loc "%4") .nil)))
 (.seq (.assign "name" (.op "proj:0" (.cons (.loc "%5") .nil)))
 (.seq (.assign "field" (.op "proj:1" (.cons (.loc "%5") .nil)))
 (.seq (.assign "dependencies" (.op "call(_)" (.cons (.op "attr:_get_dependencies_for_foreign_key" (.cons (.loc "self") .nil)) (.cons (.loc "field") .nil))))
 (.seq (.expr (.op "call(_)" (.cons (.op "attr:append" (.cons (.loc "dependencies") .nil)) (.cons (.op "tuple:____" (.cons (.loc "app_label") (.cons (.loc "model_name") (.cons (.const .none) (.cons (.const (.bool true)) .nil))))) .nil))))
 (.expr (.op "call(_,_,dependencies=)" (.cons (.op "attr:add_operation" (.cons (.loc "self") .nil)) (.cons (.loc "app_label") (.cons (.op "call(model_name=,name=,field=)" (.cons (.op "attr:AddField" (.cons (.op "global:operations" .nil) .nil)) (.cons (.loc "model_name") (.cons (.loc "name") (.cons (.loc "field") .nil))))) (.cons (.op "call(_)" (.cons (.op "global:list" .nil) (.cons (.op "call(_)" (.cons (.op "global:set" .nil) (.cons (.loc "dependencies") .nil))) .nil))) .nil)))))))))))
 .skip)
 (.seq (.assign "related_dependencies" (.op "comp:[(app_label, model_name, name, True) for name in sorted(related_fields)]|app_label,model_name,related_fields" (.cons (.loc "app_label") (.cons (.loc "model_name") (.cons (.loc "related_fields") .nil)))))
 (.seq (.expr (.op "call(_)" (.cons (.op "attr:append" (.cons (.loc "related_dependencies") .nil)) (.cons (.op "tuple:____" (.cons (.loc "app_label") (.cons (.loc "model_name") (.cons (.const .none) (.cons (.const (.bool true)) .nil))))) .nil))))
 (.seq (.forIn "index" (.loc "indexes")
 (.expr (.op "call(_,_,dependencies=)" (.cons (.op "attr:add_operation" (.cons (.loc "self") .nil)) (.cons (.loc "app_label") (.cons (.op "call(model_name=,index=)" (.cons (.op "attr:AddIndex" (.cons (.op "global:operations" .nil) .nil)) (.cons (.loc "model_name") (.cons (.loc "index") .nil)))) (.cons (.loc "related_dependencies") .nil))))))
 .skip)
 (.seq (.forIn "constraint" (.loc "constraints")
 (.expr (.op "call(_,_,dependencies=)" (.cons (.op "attr:add_operation" (.cons (.loc "self") .nil)) (.cons (.loc "app_label") (.cons (.op "call(model_name=,constraint=)" (.cons (.op "attr:AddConstraint" (.cons (.op "global:operations" .nil) .nil)) (.cons (.loc "model_name") (.cons (.loc "constraint") .nil)))) (.cons (.loc "related_dependencies") .nil))))))
 .skip)
 (.seq (.ite (.loc "unique_together")
 (.expr (.op "call(_,_,dependencies=)" (.cons (.op "attr:add_operation" (.cons (.loc "self") .nil)) (.cons (.loc "app_label") (.cons (.op "call(name=,unique_together=)" (.cons (.op "attr:AlterUniqueTogether" (.cons (.op "global:operations" .nil) .nil)) (.cons (.loc "model_name") (.cons (.loc "unique_together") .nil)))) (.cons (.loc "related_dependencies") .nil))))))
 .skip)
 (.seq (.ite (.loc "index_together")
 (.expr (.op "call(_,_,dependencies=)" (.cons (.op "attr:add_operation" (.cons (.loc "self") .nil)) (.cons (.loc "app_label") (.cons (.op "call(name=,index_together=)" (.cons (.op "attr:AlterIndexTogether" (.cons (.op "global:operations" .nil) .nil)) (.cons (.loc "model_name") (.cons (.loc "index_together") .nil)))) (.cons (.loc "related_dependencies") .nil))))))
 .skip)
 (.seq (.ite (.loc "order_with_respect_to")
 (.expr (.op "call(_,_,dependencies=)" (.cons (.op "attr:add_operation" (.cons (.loc "self") .nil)) (.cons (.loc "app_label") (.cons (.op "call(name=,order_with_respect_to=)" (.cons (.op "attr:AlterOrderWithRespectTo" (.cons (.op "global:operations" .nil) .nil)) (.cons (.loc "model_name") (.cons (.loc "order_with_respect_to") .nil)))) (.cons (.op "list:__" (.cons (.op "tuple:____" (.cons (.loc "app_label") (.cons (.loc "model_name") (.cons (.loc "order_with_respect_to") (.cons (.const (.bool true)) .nil))))) (.cons (.op "tuple:____" (.cons (.loc "app_label") (.cons (.loc "model_name") (.cons (.const .none) (.cons (.const (.bool true)) .nil))))) .nil))) .nil))))))
 .skip)
 (.ite (.op "cmp:In" (.cons (.op "tuple:__" (.cons (.loc "app_label") (.cons (.loc "model_name") .nil))) (.cons (.op "attr:old_proxy_keys" (.cons (.loc "self") .nil)) .nil)))
 (.forIn "related_object" (.op "attr:related_objects" (.cons (.loc "model_opts") .nil))
 (.expr (.op "call(_,_,dependencies=)" (.cons (.op "attr:add_operation" (.cons (.loc "self") .nil)) (.cons (.op "attr:app_label" (.cons (.op "attr:_meta" (.cons (.op "attr:related_model" (.cons (.loc "related_object") .nil)) .nil)) .nil)) (.cons (.op "call(model_name=,name=,field=)" (.cons (.op "attr:AlterField" (.cons (.op "global:operations" .nil) .nil)) (.cons (.op "attr:object_name" (.cons (.op "attr:_meta" (.cons (.op "attr:related_model" (.cons (.loc "related_object") .nil)) .nil)) .nil)) (.cons (.op "attr:name" (.cons (.op "attr:field" (.cons (.loc "related_object") .nil)) .nil)) (.cons (.op "attr:field" (.cons (.loc "related_object") .nil)) .nil))))) (.cons (.op "list:_" (.cons (.op "tuple:____" (.cons (.loc "app_label") (.cons (.loc "model_name") (.cons (.const .none) (.cons (.const (.bool true)) .nil))))) .nil)) .nil))))))
 .skip)
 .skip)))))))))))))))
 .skip))

def cond : Nat → E
  | 0 => (.and (.op "call(_)" (.cons (.op "attr:get" (.cons (.op "attr:models" (.cons (.op "attr:from_state" (.cons (.loc "self") .nil)) .nil)) .nil)) (.cons (.op "tuple:__" (.cons (.loc "base_app_label") (.cons (.loc "base_name") .nil))) .nil))) (.op "call(_)" (.cons (.op "attr:get" (.cons (.op "attr:models" (.cons (.op "attr:to_state" (.cons (.loc "self") .nil)) .nil)) .nil)) (.cons (.op "tuple:__" (.cons (.loc "base_app_label") (.cons (.loc "base_name") .nil))) .nil))))
  | _ => .const .none

def key : E := .op "tuple:__" (.cons (.loc "base_app_label") (.cons (.loc "base_name") .nil))
def look (x : String) : E := .op "call(_)" (.cons (.op "attr:get" (.cons (.op "attr:models" (.cons (.op x (.cons (.loc "self") .nil)) .nil)) .nil)) (.cons key .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false →
  (∃ v b, Gives I (look "attr:from_state") r s v ∧ I.truth v s = (.ok b, s)) ∧
  (∃ v b, Gives I (look "attr:to_state") r s v ∧ I.truth v s = (.ok b, s))
def X : List String := ["old_base_model_state", "new_base_model_state", "removed_base_fields", "removed_base_field"]
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOff I X (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r t s q h => ?_⟩
  have h := Classical.not_not.mp h
  obtain ⟨⟨u, b, h₁, t₁⟩, ⟨v, c, h₂, t₂⟩⟩ := a r s h
  have hbc : (b && c) = false := by
    have k : (E.and (look "attr:from_state") (look "attr:to_state")).test I r s = (.ok false, s) := h
    simp only [E.test.eq_1] at k
    rw [show (look "attr:from_state").test I r s = _ from (op_test h₁).trans t₁] at k
    cases b
    · rfl
    · simp only [] at k; rw [show (look "attr:to_state").test I r s = _ from (op_test h₂).trans t₂] at k; simpa using k
  have q₁ : EqOff X r (t.set "old_base_model_state" u) := q.new (by decide)
  have q₂ : EqOff X r ((t.set "old_base_model_state" u).set "new_base_model_state" v) := q₁.new (by decide)
  have e₁ := assign_gives (p := pickOld I) (n := n) (x := "old_base_model_state") (gives_off q (by decide) h₁)
  have e₂ := assign_gives (p := pickOld I) (n := n) (x := "new_base_model_state") (gives_off q₁ (by decide) h₂)
  have e : new0.sem I (pickOld I) n t s = _ := (seq_normal e₁).trans (seq_normal e₂)
  rw [e]
  simp only [old0, S.sem, E.test, Env.set]
  cases b <;> cases c <;> simp_all [EqO]
theorem main : Contained A cond prog := contained_off X (by decide) fun I a => sites I a

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Django12754.cond _root_.Django12754.prog := main
end Django12754
#print axioms Django12754.claim

import PyDiff
open PyDiff
namespace Django15252

/-! django__django-15252, `django/db/migrations/executor.py:MigrationExecutor.migrate`

Condition: `plan == []` -/

/- site 0
old:
self.recorder.ensure_schema()
new:
if plan == []:
    if not self.recorder.has_table():
        return self._create_project_state(with_applied_migrations=False)
else:
    self.recorder.ensure_schema()
-/
def old0 : S :=
 (.expr (.op "call()" (.cons (.op "attr:ensure_schema" (.cons (.op "attr:recorder" (.cons (.loc "self") .nil)) .nil)) .nil)))
def new0 : S :=
 (.ite (.op "cmp:Eq" (.cons (.loc "plan") (.cons (.op "list:" .nil) .nil)))
 (.ite (.not (.op "call()" (.cons (.op "attr:has_table" (.cons (.op "attr:recorder" (.cons (.loc "self") .nil)) .nil)) .nil)))
 (.ret (.op "call(with_applied_migrations=)" (.cons (.op "attr:_create_project_state" (.cons (.loc "self") .nil)) (.cons (.const (.bool false)) .nil))))
 .skip)
 (.expr (.op "call()" (.cons (.op "attr:ensure_schema" (.cons (.op "attr:recorder" (.cons (.loc "self") .nil)) .nil)) .nil))))

def prog : S :=
 (.seq (.site 0 old0 new0)
 (.seq (.ite (.op "cmp:Is" (.cons (.loc "plan") (.cons (.const .none) .nil)))
 (.assign "plan" (.op "call(_)" (.cons (.op "attr:migration_plan" (.cons (.loc "self") .nil)) (.cons (.loc "targets") .nil))))
 .skip)
 (.seq (.assign "full_plan" (.op "call(_,clean_start=)" (.cons (.op "attr:migration_plan" (.cons (.loc "self") .nil)) (.cons (.op "call()" (.cons (.op "attr:leaf_nodes" (.cons (.op "attr:graph" (.cons (.op "attr:loader" (.cons (.loc "self") .nil)) .nil)) .nil)) .nil)) (.cons (.const (.bool true)) .nil)))))
 (.seq (.assign "all_forwards" (.op "call(_)" (.cons (.op "global:all" .nil) (.cons (.op "closure:(not backwards for mig, backwards in plan)|plan" (.cons (.loc "plan") .nil)) .nil))))
 (.seq (.assign "all_backwards" (.op "call(_)" (.cons (.op "global:all" .nil) (.cons (.op "closure:(backwards for mig, backwards in plan)|plan" (.cons (.loc "plan") .nil)) .nil))))
 (.seq (.ite (.not (.loc "plan"))
 (.ite (.op "cmp:Is" (.cons (.loc "state") (.cons (.const .none) .nil)))
 (.assign "state" (.op "call(with_applied_migrations=)" (.cons (.op "attr:_create_project_state" (.cons (.loc "self") .nil)) (.cons (.const (.bool true)) .nil))))
 .skip)
 (.ite (.op "cmp:Eq" (.cons (.loc "all_forwards") (.cons (.loc "all_backwards") .nil)))
 (.raise (.op "raise" (.cons (.op "call(_,_)" (.cons (.op "global:InvalidMigrationPlan" .nil) (.cons (.const (.str "Migration plans with both forwards and backwards migrations are not supported. Please split your migration process into separate plans of only forwards OR backwards migrations.")) (.cons (.loc "plan") .nil)))) .nil)))
 (.ite (.loc "all_forwards")
 (.seq (.ite (.op "cmp:Is" (.cons (.loc "state") (.cons (.const .none) .nil)))
 (.assign "state" (.op "call(with_applied_migrations=)" (.cons (.op "attr:_create_project_state" (.cons (.loc "self") .nil)) (.cons (.const (.bool true)) .nil))))
 .skip)
 (.assign "state" (.op "call(_,_,_,fake=,fake_initial=)" (.cons (.op "attr:_migrate_all_forwards" (.cons (.loc "self") .nil)) (.cons (.loc "state") (.cons (.loc "plan") (.cons (.loc "full_plan") (.cons (.loc "fake") (.cons (.loc "fake_initial") .nil)))))))))
 (.assign "state" (.op "call(_,_,fake=)" (.cons (.op "attr:_migrate_all_backwards" (.cons (.loc "self") .nil)) (.cons (.loc "plan") (.cons (.loc "full_plan") (.cons (.loc "fake") .nil)))))))))
 (.seq (.expr (.op "call()" (.cons (.op "attr:check_replacements" (.cons (.loc "self") .nil)) .nil)))
 (.ret (.loc "state")))))))))

def cond : Nat → E
  | 0 => (.op "cmp:Eq" (.cons (.loc "plan") (.cons (.op "list:" .nil) .nil)))
  | _ => .const .none

theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨⟨rfl, rfl, fun n r s h => ?_⟩, ?_⟩
  · exact (ite_clean (Classical.not_not.mp h)).symm
  · simp [S.sites]

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained (fun _ => True) _root_.Django15252.cond _root_.Django15252.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Django15252
#print axioms Django15252.claim

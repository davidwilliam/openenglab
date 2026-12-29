import PyDiff
open PyDiff
namespace Django11299

/-! django__django-11299, `django/db/models/sql/query.py:Query._add_q`

Condition: `simple_col` -/

/- site 0
old:
child_clause, needed_inner = self._add_q(child, used_aliases, branch_negated, current_negated, allow_joins, split_subq)
new:
child_clause, needed_inner = self._add_q(child, used_aliases, branch_negated, current_negated, allow_joins, split_subq, simple_col)
-/
def old0 : S :=
 (.seq (.assign "%1" (.op "unpack:2" (.cons (.op "call(_,_,_,_,_,_)" (.cons (.op "attr:_add_q" (.cons (.loc "self") .nil)) (.cons (.loc "child") (.cons (.loc "used_aliases") (.cons (.loc "branch_negated") (.cons (.loc "current_negated") (.cons (.loc "allow_joins") (.cons (.loc "split_subq") .nil)))))))) .nil)))
 (.seq (.assign "child_clause" (.op "proj:0" (.cons (.loc "%1") .nil)))
 (.assign "needed_inner" (.op "proj:1" (.cons (.loc "%1") .nil)))))
def new0 : S :=
 (.seq (.assign "%1" (.op "unpack:2" (.cons (.op "call(_,_,_,_,_,_,_)" (.cons (.op "attr:_add_q" (.cons (.loc "self") .nil)) (.cons (.loc "child") (.cons (.loc "used_aliases") (.cons (.loc "branch_negated") (.cons (.loc "current_negated") (.cons (.loc "allow_joins") (.cons (.loc "split_subq") (.cons (.loc "simple_col") .nil))))))))) .nil)))
 (.seq (.assign "child_clause" (.op "proj:0" (.cons (.loc "%1") .nil)))
 (.assign "needed_inner" (.op "proj:1" (.cons (.loc "%1") .nil)))))

def prog : S :=
 (.seq (.seq (.assign "connector" (.op "attr:connector" (.cons (.loc "q_object") .nil)))
 (.seq (.assign "current_negated" (.op "bin:BitXor" (.cons (.loc "current_negated") (.cons (.op "attr:negated" (.cons (.loc "q_object") .nil)) .nil))))
 (.seq (.assign "branch_negated" (.or (.loc "branch_negated") (.op "attr:negated" (.cons (.loc "q_object") .nil))))
 (.seq (.assign "target_clause" (.op "call(connector=,negated=)" (.cons (.op "attr:where_class" (.cons (.loc "self") .nil)) (.cons (.loc "connector") (.cons (.op "attr:negated" (.cons (.loc "q_object") .nil)) .nil)))))
 (.assign "joinpromoter" (.op "call(_,_,_)" (.cons (.op "global:JoinPromoter" .nil) (.cons (.op "attr:connector" (.cons (.loc "q_object") .nil)) (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.op "attr:children" (.cons (.loc "q_object") .nil)) .nil))) (.cons (.loc "current_negated") .nil))))))))))
 (.seq (.forIn "child" (.op "attr:children" (.cons (.loc "q_object") .nil))
 (.seq (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "child") (.cons (.op "global:Node" .nil) .nil))))
 (.seq (.site 0 old0 new0)
 (.expr (.op "call(_)" (.cons (.op "attr:add_votes" (.cons (.loc "joinpromoter") .nil)) (.cons (.loc "needed_inner") .nil)))))
 (.seq (.assign "%2" (.op "unpack:2" (.cons (.op "call(_,can_reuse=,branch_negated=,current_negated=,allow_joins=,split_subq=,simple_col=)" (.cons (.op "attr:build_filter" (.cons (.loc "self") .nil)) (.cons (.loc "child") (.cons (.loc "used_aliases") (.cons (.loc "branch_negated") (.cons (.loc "current_negated") (.cons (.loc "allow_joins") (.cons (.loc "split_subq") (.cons (.loc "simple_col") .nil))))))))) .nil)))
 (.seq (.assign "child_clause" (.op "proj:0" (.cons (.loc "%2") .nil)))
 (.seq (.assign "needed_inner" (.op "proj:1" (.cons (.loc "%2") .nil)))
 (.expr (.op "call(_)" (.cons (.op "attr:add_votes" (.cons (.loc "joinpromoter") .nil)) (.cons (.loc "needed_inner") .nil))))))))
 (.ite (.loc "child_clause")
 (.expr (.op "call(_,_)" (.cons (.op "attr:add" (.cons (.loc "target_clause") .nil)) (.cons (.loc "child_clause") (.cons (.loc "connector") .nil)))))
 .skip))
 .skip)
 (.seq (.assign "needed_inner" (.op "call(_)" (.cons (.op "attr:update_join_types" (.cons (.loc "joinpromoter") .nil)) (.cons (.loc "self") .nil))))
 (.ret (.op "tuple:__" (.cons (.loc "target_clause") (.cons (.loc "needed_inner") .nil)))))))

def cond : Nat → E
  | 0 => (.loc "simple_col")
  | _ => .const .none

/-- The call before and after the patch. The called function is not changed by the patch. -/
def callBefore : E := (.op "call(_,_,_,_,_,_)" (.cons (.op "attr:_add_q" (.cons (.loc "self") .nil)) (.cons (.loc "child") (.cons (.loc "used_aliases") (.cons (.loc "branch_negated") (.cons (.loc "current_negated") (.cons (.loc "allow_joins") (.cons (.loc "split_subq") .nil))))))))
def callAfter : E := (.op "call(_,_,_,_,_,_,_)" (.cons (.op "attr:_add_q" (.cons (.loc "self") .nil)) (.cons (.loc "child") (.cons (.loc "used_aliases") (.cons (.loc "branch_negated") (.cons (.loc "current_negated") (.cons (.loc "allow_joins") (.cons (.loc "split_subq") (.cons (.loc "simple_col") .nil)))))))))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → callBefore.eval I r s = callAfter.eval I r s
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have e := a r s (Classical.not_not.mp h)
  exact seq_congr (assign_congr (op_congr (cons_congr e fun _ => rfl)))

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Django11299.cond _root_.Django11299.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Django11299
#print axioms Django11299.claim

import PyDiff
open PyDiff
namespace Django12663

/-! django__django-12663, `django/db/models/sql/query.py:Query.output_field`

Condition: `getattr(self.select[0], 'target', None)` -/

/- site 0
old:
return self.select[0].field
new:
select = self.select[0]
return getattr(select, 'target', None) or select.field
-/
def old0 : S :=
 (.ret (.op "attr:field" (.cons (.op "item" (.cons (.op "attr:select" (.cons (.loc "self") .nil)) (.cons (.const (.int (0))) .nil))) .nil)))
def new0 : S :=
 (.seq (.assign "select" (.op "item" (.cons (.op "attr:select" (.cons (.loc "self") .nil)) (.cons (.const (.int (0))) .nil))))
 (.ret (.or (.op "call(_,_,_)" (.cons (.op "global:getattr" .nil) (.cons (.loc "select") (.cons (.const (.str "target")) (.cons (.const .none) .nil))))) (.op "attr:field" (.cons (.loc "select") .nil)))))

def prog : S :=
 (.ite (.op "cmp:Eq" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.op "attr:select" (.cons (.loc "self") .nil)) .nil))) (.cons (.const (.int (1))) .nil)))
 (.site 0 old0 new0)
 (.ite (.op "cmp:Eq" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.op "attr:annotation_select" (.cons (.loc "self") .nil)) .nil))) (.cons (.const (.int (1))) .nil)))
 (.ret (.op "attr:output_field" (.cons (.op "call(_)" (.cons (.op "global:next" .nil) (.cons (.op "call(_)" (.cons (.op "global:iter" .nil) (.cons (.op "call()" (.cons (.op "attr:values" (.cons (.op "attr:annotation_select" (.cons (.loc "self") .nil)) .nil)) .nil)) .nil))) .nil))) .nil)))
 .skip))

def cond : Nat → E
  | 0 => (.op "call(_,_,_)" (.cons (.op "global:getattr" .nil) (.cons (.op "item" (.cons (.op "attr:select" (.cons (.loc "self") .nil)) (.cons (.const (.int (0))) .nil))) (.cons (.const (.str "target")) (.cons (.const .none) .nil)))))
  | _ => .const .none

def first : E := .op "item" (.cons (.op "attr:select" (.cons (.loc "self") .nil)) (.cons (.const (.int 0)) .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false →
  (∃ v, Gives I first r s v) ∧ (∃ g, Gives I (.op "global:getattr" .nil) r s g) ∧ ∃ w, Gives I (cond 0) r s w
def X : List String := ["select"]
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOff I X (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r t s q h => ?_⟩
  have h := Classical.not_not.mp h
  obtain ⟨⟨v, h₁⟩, ⟨g, h₂⟩, ⟨w, h₃⟩⟩ := a r s h
  have t₃ : I.truth w s = (.ok false, s) := (op_test h₃).symm.trans h
  have q₁ : EqOff X r (t.set "select" v) := q.new (by decide)
  have e₁ := assign_gives (p := pickOld I) (n := n) (x := "select") (gives_off q (by decide) h₁)
  have g₂ := gives_off q₁ (by decide) h₂
  have l : (E.loc "select").eval I (t.set "select" v) s = (.ok [v], s) := by simp [E.eval]
  have m : (E.cons (.const (.str "target")) (.cons (.const .none) .nil)).eval I r s = (.ok [I.const (.str "target"), I.const .none], s) := rfl
  have m' : (E.cons (.const (.str "target")) (.cons (.const .none) .nil)).eval I (t.set "select" v) s = (.ok [I.const (.str "target"), I.const .none], s) := rfl
  have k : Gives I (.op "call(_,_,_)" (.cons (.op "global:getattr" .nil) (.cons (.loc "select") (.cons (.const (.str "target")) (.cons (.const .none) .nil))))) (t.set "select" v) s w :=
    (op_same ((cons_ok g₂ (cons_ok l m')).trans (cons_ok h₂ (cons_ok h₁ m)).symm)).trans h₃
  have e : new0.sem I (pickOld I) n t s = _ := seq_normal e₁
  rw [e]
  exact ret_same q₁ ((op_same ((cons_ok h₁ rfl).trans (cons_ok l rfl).symm)).trans (or_false k t₃).symm)
theorem main : Contained A cond prog := contained_off X (by decide) fun I a => sites I a

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Django12663.cond _root_.Django12663.prog := main
end Django12663
#print axioms Django12663.claim

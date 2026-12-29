import PyDiff
open PyDiff
namespace Sphinx9367

/-! sphinx-doc__sphinx-9367, `sphinx/pycode/ast.py:_UnparseVisitor.visit_Tuple`

Condition: `len(node.elts) == 1` -/

/- site 0
old:
if node.elts:
    return '(' + ', '.join((self.visit(e) for e in node.elts)) + ')'
else:
    return '()'
new:
if len(node.elts) == 0:
    return '()'
elif len(node.elts) == 1:
    return '(%s,)' % self.visit(node.elts[0])
else:
    return '(' + ', '.join((self.visit(e) for e in node.elts)) + ')'
-/
def old0 : S :=
 (.ite (.op "attr:elts" (.cons (.loc "node") .nil))
 (.ret (.op "bin:Add" (.cons (.op "bin:Add" (.cons (.const (.str "(")) (.cons (.op "call(_)" (.cons (.op "attr:join" (.cons (.const (.str ", ")) .nil)) (.cons (.op "closure:(self.visit(e) for e in node.elts)|node,self" (.cons (.loc "node") (.cons (.loc "self") .nil))) .nil))) .nil))) (.cons (.const (.str ")")) .nil))))
 (.ret (.const (.str "()"))))
def new0 : S :=
 (.ite (.op "cmp:Eq" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.op "attr:elts" (.cons (.loc "node") .nil)) .nil))) (.cons (.const (.int (0))) .nil)))
 (.ret (.const (.str "()")))
 (.ite (.op "cmp:Eq" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.op "attr:elts" (.cons (.loc "node") .nil)) .nil))) (.cons (.const (.int (1))) .nil)))
 (.ret (.op "bin:Mod" (.cons (.const (.str "(%s,)")) (.cons (.op "call(_)" (.cons (.op "attr:visit" (.cons (.loc "self") .nil)) (.cons (.op "item" (.cons (.op "attr:elts" (.cons (.loc "node") .nil)) (.cons (.const (.int (0))) .nil))) .nil))) .nil))))
 (.ret (.op "bin:Add" (.cons (.op "bin:Add" (.cons (.const (.str "(")) (.cons (.op "call(_)" (.cons (.op "attr:join" (.cons (.const (.str ", ")) .nil)) (.cons (.op "closure:(self.visit(e) for e in node.elts)|node,self" (.cons (.loc "node") (.cons (.loc "self") .nil))) .nil))) .nil))) (.cons (.const (.str ")")) .nil))))))

def prog : S :=
 (.site 0 old0 new0)

def cond : Nat → E
  | 0 => (.op "cmp:Eq" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.op "attr:elts" (.cons (.loc "node") .nil)) .nil))) (.cons (.const (.int (1))) .nil)))
  | _ => .const .none

/-- `node.elts` and `len(node.elts) == 0`. -/
def elts : E := .op "attr:elts" (.cons (.loc "node") .nil)
def isEmpty : E := .op "cmp:Eq" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons elts .nil))) (.cons (.const (.int 0)) .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → ∃ b, Clean I elts r s b ∧ Clean I isEmpty r s (!b)
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have h := Classical.not_not.mp h
  obtain ⟨b, h₁, h₂⟩ := a r s h
  cases b
  · exact (ite_clean h₁).trans (ite_clean_true h₂).symm
  · exact (ite_clean_true h₁).trans ((ite_clean h₂).trans (ite_clean h)).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Sphinx9367.cond _root_.Sphinx9367.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Sphinx9367
#print axioms Sphinx9367.claim

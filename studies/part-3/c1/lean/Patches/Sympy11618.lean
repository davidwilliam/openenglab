import PyDiff
open PyDiff
namespace Sympy11618

/-! sympy__sympy-11618, `sympy/geometry/point.py:Point.distance`

Condition: `type(p) is not type(self)` -/

/- site 0
old:

new:
if type(p) is not type(self):
    if len(p) == len(self):
        return sqrt(sum([(a - b) ** 2 for a, b in zip(self.args, p.args if isinstance(p, Point) else p)]))
    else:
        p1 = [0] * max(len(p), len(self))
        p2 = p.args if len(p.args) > len(self.args) else self.args
        for i in range(min(len(p), len(self))):
            p1[i] = p.args[i] if len(p) < len(self) else self.args[i]
        return sqrt(sum([(a - b) ** 2 for a, b in zip(p1, p2)]))
-/
def old0 : S :=
 .skip
def new0 : S :=
 (.ite (.op "cmp:IsNot" (.cons (.op "call(_)" (.cons (.op "global:type" .nil) (.cons (.loc "p") .nil))) (.cons (.op "call(_)" (.cons (.op "global:type" .nil) (.cons (.loc "self") .nil))) .nil)))
 (.ite (.op "cmp:Eq" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.loc "p") .nil))) (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.loc "self") .nil))) .nil)))
 (.ret (.op "call(_)" (.cons (.op "global:sqrt" .nil) (.cons (.op "call(_)" (.cons (.op "global:sum" .nil) (.cons (.op "comp:[(a - b) ** 2 for a, b in zip(self.args, p.args if isinstance(p, Point) else p)]|p,self" (.cons (.loc "p") (.cons (.loc "self") .nil))) .nil))) .nil))))
 (.seq (.assign "p1" (.op "bin:Mult" (.cons (.op "list:_" (.cons (.const (.int (0))) .nil)) (.cons (.op "call(_,_)" (.cons (.op "global:max" .nil) (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.loc "p") .nil))) (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.loc "self") .nil))) .nil)))) .nil))))
 (.seq (.assign "p2" (.ite (.op "cmp:Gt" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.op "attr:args" (.cons (.loc "p") .nil)) .nil))) (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.op "attr:args" (.cons (.loc "self") .nil)) .nil))) .nil))) (.op "attr:args" (.cons (.loc "p") .nil)) (.op "attr:args" (.cons (.loc "self") .nil))))
 (.seq (.forIn "i" (.op "call(_)" (.cons (.op "global:range" .nil) (.cons (.op "call(_,_)" (.cons (.op "global:min" .nil) (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.loc "p") .nil))) (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.loc "self") .nil))) .nil)))) .nil)))
 (.expr (.op "setitem" (.cons (.ite (.op "cmp:Lt" (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.loc "p") .nil))) (.cons (.op "call(_)" (.cons (.op "global:len" .nil) (.cons (.loc "self") .nil))) .nil))) (.op "item" (.cons (.op "attr:args" (.cons (.loc "p") .nil)) (.cons (.loc "i") .nil))) (.op "item" (.cons (.op "attr:args" (.cons (.loc "self") .nil)) (.cons (.loc "i") .nil)))) (.cons (.loc "p1") (.cons (.loc "i") .nil)))))
 .skip)
 (.ret (.op "call(_)" (.cons (.op "global:sqrt" .nil) (.cons (.op "call(_)" (.cons (.op "global:sum" .nil) (.cons (.op "comp:[(a - b) ** 2 for a, b in zip(p1, p2)]|p1,p2" (.cons (.loc "p1") (.cons (.loc "p2") .nil))) .nil))) .nil))))))))
 .skip)

def prog : S :=
 (.seq (.site 0 old0 new0)
 (.ret (.op "call(_)" (.cons (.op "global:sqrt" .nil) (.cons (.op "call(_)" (.cons (.op "global:sum" .nil) (.cons (.op "comp:[(a - b) ** 2 for a, b in zip(self.args, p.args if isinstance(p, Point) else p)]|p,self" (.cons (.loc "p") (.cons (.loc "self") .nil))) .nil))) .nil)))))

def cond : Nat → E
  | 0 => (.op "cmp:IsNot" (.cons (.op "call(_)" (.cons (.op "global:type" .nil) (.cons (.loc "p") .nil))) (.cons (.op "call(_)" (.cons (.op "global:type" .nil) (.cons (.loc "self") .nil))) .nil)))
  | _ => .const .none

theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨⟨rfl, rfl, fun n r s h => ?_⟩, by simp [S.sites]⟩
  exact (ite_clean (Classical.not_not.mp h)).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained (fun _ => True) _root_.Sympy11618.cond _root_.Sympy11618.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Sympy11618
#print axioms Sympy11618.claim

import PyDiff
open PyDiff
namespace Mpl23412

/-! matplotlib__matplotlib-23412, `lib/matplotlib/patches.py:Patch.draw`

Condition: `type(self._dash_pattern[0]) is not int or self._dash_pattern[0] != 0` -/

/- site 0
old:
with cbook._setattr_cm(self, _dash_pattern=(0, self._dash_pattern[1])), self._bind_draw_path_function(renderer) as draw_path:
    path = self.get_path()
    transform = self.get_transform()
    tpath = transform.transform_path_non_affine(path)
    affine = transform.get_affine()
    draw_path(tpath, affine, self._facecolor if self._facecolor[3] else None)
new:
with cbook._setattr_cm(self, _dash_pattern=self._dash_pattern), self._bind_draw_path_function(renderer) as draw_path:
    path = self.get_path()
    transform = self.get_transform()
    tpath = transform.transform_path_non_affine(path)
    affine = transform.get_affine()
    draw_path(tpath, affine, self._facecolor if self._facecolor[3] else None)
-/
def old0 : S :=
 (.withAs (.op "call(_,_dash_pattern=)" (.cons (.op "attr:_setattr_cm" (.cons (.op "global:cbook" .nil) .nil)) (.cons (.loc "self") (.cons (.op "tuple:__" (.cons (.const (.int (0))) (.cons (.op "item" (.cons (.op "attr:_dash_pattern" (.cons (.loc "self") .nil)) (.cons (.const (.int (1))) .nil))) .nil))) .nil)))) "%1"
 (.withAs (.op "call(_)" (.cons (.op "attr:_bind_draw_path_function" (.cons (.loc "self") .nil)) (.cons (.loc "renderer") .nil))) "draw_path"
 (.seq (.assign "path" (.op "call()" (.cons (.op "attr:get_path" (.cons (.loc "self") .nil)) .nil)))
 (.seq (.assign "transform" (.op "call()" (.cons (.op "attr:get_transform" (.cons (.loc "self") .nil)) .nil)))
 (.seq (.assign "tpath" (.op "call(_)" (.cons (.op "attr:transform_path_non_affine" (.cons (.loc "transform") .nil)) (.cons (.loc "path") .nil))))
 (.seq (.assign "affine" (.op "call()" (.cons (.op "attr:get_affine" (.cons (.loc "transform") .nil)) .nil)))
 (.expr (.op "call(_,_,_)" (.cons (.loc "draw_path") (.cons (.loc "tpath") (.cons (.loc "affine") (.cons (.ite (.op "item" (.cons (.op "attr:_facecolor" (.cons (.loc "self") .nil)) (.cons (.const (.int (3))) .nil))) (.op "attr:_facecolor" (.cons (.loc "self") .nil)) (.const .none)) .nil))))))))))))
def new0 : S :=
 (.withAs (.op "call(_,_dash_pattern=)" (.cons (.op "attr:_setattr_cm" (.cons (.op "global:cbook" .nil) .nil)) (.cons (.loc "self") (.cons (.op "attr:_dash_pattern" (.cons (.loc "self") .nil)) .nil)))) "%1"
 (.withAs (.op "call(_)" (.cons (.op "attr:_bind_draw_path_function" (.cons (.loc "self") .nil)) (.cons (.loc "renderer") .nil))) "draw_path"
 (.seq (.assign "path" (.op "call()" (.cons (.op "attr:get_path" (.cons (.loc "self") .nil)) .nil)))
 (.seq (.assign "transform" (.op "call()" (.cons (.op "attr:get_transform" (.cons (.loc "self") .nil)) .nil)))
 (.seq (.assign "tpath" (.op "call(_)" (.cons (.op "attr:transform_path_non_affine" (.cons (.loc "transform") .nil)) (.cons (.loc "path") .nil))))
 (.seq (.assign "affine" (.op "call()" (.cons (.op "attr:get_affine" (.cons (.loc "transform") .nil)) .nil)))
 (.expr (.op "call(_,_,_)" (.cons (.loc "draw_path") (.cons (.loc "tpath") (.cons (.loc "affine") (.cons (.ite (.op "item" (.cons (.op "attr:_facecolor" (.cons (.loc "self") .nil)) (.cons (.const (.int (3))) .nil))) (.op "attr:_facecolor" (.cons (.loc "self") .nil)) (.const .none)) .nil))))))))))))

def prog : S :=
 (.seq (.ite (.not (.op "call()" (.cons (.op "attr:get_visible" (.cons (.loc "self") .nil)) .nil)))
 (.ret (.const .none))
 .skip)
 (.site 0 old0 new0))

def cond : Nat → E
  | 0 => (.or (.op "cmp:IsNot" (.cons (.op "call(_)" (.cons (.op "global:type" .nil) (.cons (.op "item" (.cons (.op "attr:_dash_pattern" (.cons (.loc "self") .nil)) (.cons (.const (.int (0))) .nil))) .nil))) (.cons (.op "global:int" .nil) .nil))) (.op "cmp:NotEq" (.cons (.op "item" (.cons (.op "attr:_dash_pattern" (.cons (.loc "self") .nil)) (.cons (.const (.int (0))) .nil))) (.cons (.const (.int (0))) .nil))))
  | _ => .const .none

def dash : E := .op "attr:_dash_pattern" (.cons (.loc "self") .nil)
def zeroed : E := .op "tuple:__" (.cons (.const (.int 0)) (.cons (.op "item" (.cons dash (.cons (.const (.int 1)) .nil))) .nil))
def cm : E := .op "attr:_setattr_cm" (.cons (.op "global:cbook" .nil) .nil)
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false →
  (∃ v, Gives I zeroed r s v ∧ Gives I dash r s v) ∧ ∃ w, Gives I cm r s w
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  obtain ⟨⟨v, h₁, h₂⟩, w, h₃⟩ := a r s (Classical.not_not.mp h)
  exact with_congr (op_congr (cons_gives h₃ (cons_loc (cons_congr (Eq.trans h₁ h₂.symm) fun _ => rfl))))

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Mpl23412.cond _root_.Mpl23412.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Mpl23412
#print axioms Mpl23412.claim

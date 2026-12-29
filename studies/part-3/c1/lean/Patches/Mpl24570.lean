import PyDiff
open PyDiff
namespace Mpl24570

/-! matplotlib__matplotlib-24570, `lib/matplotlib/offsetbox.py:_get_aligned_offsets`

Condition: `align in ['top', 'bottom']` -/

/- site 0
old:
if align in ['left', 'top']:
    descent = 0.0
    offsets = [d for h, d in hd_list]
elif align in ['right', 'bottom']:
    descent = 0.0
    offsets = [height - h + d for h, d in hd_list]
elif align == 'center':
    descent = 0.0
    offsets = [(height - h) * 0.5 + d for h, d in hd_list]
new:
if align in ['left', 'bottom']:
    descent = 0.0
    offsets = [d for h, d in hd_list]
elif align in ['right', 'top']:
    descent = 0.0
    offsets = [height - h + d for h, d in hd_list]
elif align == 'center':
    descent = 0.0
    offsets = [(height - h) * 0.5 + d for h, d in hd_list]
-/
def old0 : S :=
 (.ite (.op "cmp:In" (.cons (.loc "align") (.cons (.op "list:__" (.cons (.const (.str "left")) (.cons (.const (.str "top")) .nil))) .nil)))
 (.seq (.assign "descent" (.const (.other "0.0")))
 (.assign "offsets" (.op "comp:[d for h, d in hd_list]|hd_list" (.cons (.loc "hd_list") .nil))))
 (.ite (.op "cmp:In" (.cons (.loc "align") (.cons (.op "list:__" (.cons (.const (.str "right")) (.cons (.const (.str "bottom")) .nil))) .nil)))
 (.seq (.assign "descent" (.const (.other "0.0")))
 (.assign "offsets" (.op "comp:[height - h + d for h, d in hd_list]|hd_list,height" (.cons (.loc "hd_list") (.cons (.loc "height") .nil)))))
 (.ite (.op "cmp:Eq" (.cons (.loc "align") (.cons (.const (.str "center")) .nil)))
 (.seq (.assign "descent" (.const (.other "0.0")))
 (.assign "offsets" (.op "comp:[(height - h) * 0.5 + d for h, d in hd_list]|hd_list,height" (.cons (.loc "hd_list") (.cons (.loc "height") .nil)))))
 .skip)))
def new0 : S :=
 (.ite (.op "cmp:In" (.cons (.loc "align") (.cons (.op "list:__" (.cons (.const (.str "left")) (.cons (.const (.str "bottom")) .nil))) .nil)))
 (.seq (.assign "descent" (.const (.other "0.0")))
 (.assign "offsets" (.op "comp:[d for h, d in hd_list]|hd_list" (.cons (.loc "hd_list") .nil))))
 (.ite (.op "cmp:In" (.cons (.loc "align") (.cons (.op "list:__" (.cons (.const (.str "right")) (.cons (.const (.str "top")) .nil))) .nil)))
 (.seq (.assign "descent" (.const (.other "0.0")))
 (.assign "offsets" (.op "comp:[height - h + d for h, d in hd_list]|hd_list,height" (.cons (.loc "hd_list") (.cons (.loc "height") .nil)))))
 (.ite (.op "cmp:Eq" (.cons (.loc "align") (.cons (.const (.str "center")) .nil)))
 (.seq (.assign "descent" (.const (.other "0.0")))
 (.assign "offsets" (.op "comp:[(height - h) * 0.5 + d for h, d in hd_list]|hd_list,height" (.cons (.loc "hd_list") (.cons (.loc "height") .nil)))))
 .skip)))

def prog : S :=
 (.seq (.seq (.ite (.op "cmp:Is" (.cons (.loc "height") (.cons (.const .none) .nil)))
 (.assign "height" (.op "call(_)" (.cons (.op "global:max" .nil) (.cons (.op "closure:(h for h, d in hd_list)|hd_list" (.cons (.loc "hd_list") .nil)) .nil))))
 .skip)
 (.expr (.op "call(_,align=)" (.cons (.op "attr:check_in_list" (.cons (.op "global:_api" .nil) .nil)) (.cons (.op "list:______" (.cons (.const (.str "baseline")) (.cons (.const (.str "left")) (.cons (.const (.str "top")) (.cons (.const (.str "right")) (.cons (.const (.str "bottom")) (.cons (.const (.str "center")) .nil))))))) (.cons (.loc "align") .nil))))))
 (.seq (.ite (.op "cmp:Eq" (.cons (.loc "align") (.cons (.const (.str "baseline")) .nil)))
 (.seq (.assign "height_descent" (.op "call(_)" (.cons (.op "global:max" .nil) (.cons (.op "closure:(h - d for h, d in hd_list)|hd_list" (.cons (.loc "hd_list") .nil)) .nil))))
 (.seq (.assign "descent" (.op "call(_)" (.cons (.op "global:max" .nil) (.cons (.op "closure:(d for h, d in hd_list)|hd_list" (.cons (.loc "hd_list") .nil)) .nil))))
 (.seq (.assign "height" (.op "bin:Add" (.cons (.loc "height_descent") (.cons (.loc "descent") .nil))))
 (.assign "offsets" (.op "comp:[0.0 for h, d in hd_list]|hd_list" (.cons (.loc "hd_list") .nil))))))
 (.site 0 old0 new0))
 (.ret (.op "tuple:___" (.cons (.loc "height") (.cons (.loc "descent") (.cons (.loc "offsets") .nil)))))))

def cond : Nat → E
  | 0 => (.op "cmp:In" (.cons (.loc "align") (.cons (.op "list:__" (.cons (.const (.str "top")) (.cons (.const (.str "bottom")) .nil))) .nil)))
  | _ => .const .none

def isIn (x y : String) : E := .op "cmp:In" (.cons (.loc "align") (.cons (.op "list:__" (.cons (.const (.str x)) (.cons (.const (.str y)) .nil))) .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false →
  (∃ b, Clean I (isIn "left" "top") r s b ∧ Clean I (isIn "left" "bottom") r s b) ∧
  (∃ b, Clean I (isIn "right" "bottom") r s b ∧ Clean I (isIn "right" "top") r s b)
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  obtain ⟨⟨b, h₁, h₂⟩, ⟨c, h₃, h₄⟩⟩ := a r s (Classical.not_not.mp h)
  cases b
  · exact (ite_clean h₁).trans ((ite_same h₃ h₄).trans (ite_clean h₂).symm)
  · exact (ite_clean_true h₁).trans (ite_clean_true h₂).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Mpl24570.cond _root_.Mpl24570.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Mpl24570
#print axioms Mpl24570.claim

import PyDiff
open PyDiff
namespace Pylint7080

/-! pylint-dev__pylint-7080, `pylint/lint/expand_modules.py:_is_ignored_file`

Condition: `os.path.normpath(element) != element` -/

/- site 0
old:

new:
element = os.path.normpath(element)
-/
def old0 : S :=
 .skip
def new0 : S :=
 (.assign "element" (.op "call(_)" (.cons (.op "attr:normpath" (.cons (.op "attr:path" (.cons (.op "global:os" .nil) .nil)) .nil)) (.cons (.loc "element") .nil))))

def prog : S :=
 (.seq (.site 0 old0 new0)
 (.seq (.assign "basename" (.op "call(_)" (.cons (.op "attr:basename" (.cons (.op "attr:path" (.cons (.op "global:os" .nil) .nil)) .nil)) (.cons (.loc "element") .nil))))
 (.ret (.or (.op "cmp:In" (.cons (.loc "basename") (.cons (.loc "ignore_list") .nil))) (.or (.op "call(_,_)" (.cons (.op "global:_is_in_ignore_list_re" .nil) (.cons (.loc "basename") (.cons (.loc "ignore_list_re") .nil)))) (.op "call(_,_)" (.cons (.op "global:_is_in_ignore_list_re" .nil) (.cons (.loc "element") (.cons (.loc "ignore_list_paths_re") .nil)))))))))

def cond : Nat → E
  | 0 => (.op "cmp:NotEq" (.cons (.op "call(_)" (.cons (.op "attr:normpath" (.cons (.op "attr:path" (.cons (.op "global:os" .nil) .nil)) .nil)) (.cons (.loc "element") .nil))) (.cons (.loc "element") .nil)))
  | _ => .const .none

def norm : E := .op "call(_)" (.cons (.op "attr:normpath" (.cons (.op "attr:path" (.cons (.op "global:os" .nil) .nil)) .nil)) (.cons (.loc "element") .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → ∃ v, Gives I (.loc "element") r s v ∧ Gives I norm r s v
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨⟨rfl, rfl, fun n r s h => ?_⟩, by simp [S.sites]⟩
  obtain ⟨v, h₁, h₂⟩ := a r s (Classical.not_not.mp h)
  exact ((assign_gives h₂).trans (by rw [set_self (loc_gives h₁)]; rfl)).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Pylint7080.cond _root_.Pylint7080.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Pylint7080
#print axioms Pylint7080.claim
